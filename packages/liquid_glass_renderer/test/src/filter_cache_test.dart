import 'package:flutter/cupertino.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';

import 'shared.dart';

void main() {
  RenderLiquidGlassLayer findLayer(WidgetTester tester) {
    return tester.allRenderObjects.whereType<RenderLiquidGlassLayer>().last;
  }

  Widget glass({LiquidGlassSettings settings = const LiquidGlassSettings()}) {
    return CupertinoApp(
      home: LiquidGlassLayer(
        settings: settings,
        child: const LiquidGlass(
          shape: LiquidOval(),
          child: SizedBox.square(dimension: 80),
        ),
      ),
    );
  }

  testWidgets(
    'reuses the composed filter while shader inputs are unchanged',
    (tester) async {
      await tester.pumpWidget(glass());
      await tester.pumpAndSettle();

      final renderObject = findLayer(tester);
      final firstFilter = renderObject.debugBackdropFilterLayer?.filter;
      expect(firstFilter, isNotNull);

      // A repaint with identical geometry, transform, and settings must not
      // allocate new filters: the native filter snapshots the shader uniforms
      // at creation, so reuse is only valid while all inputs are unchanged.
      renderObject.markNeedsPaint();
      await tester.pump();

      expect(
        renderObject.debugBackdropFilterLayer?.filter,
        same(firstFilter),
      );
    },
    skip: skipProperGlassTests,
  );

  testWidgets(
    'rebuilds the filter when settings change the shader uniforms',
    (tester) async {
      await tester.pumpWidget(glass());
      await tester.pumpAndSettle();

      final renderObject = findLayer(tester);
      final firstFilter = renderObject.debugBackdropFilterLayer?.filter;
      expect(firstFilter, isNotNull);

      await tester.pumpWidget(
        glass(settings: const LiquidGlassSettings(blur: 8)),
      );
      await tester.pumpAndSettle();

      final rebuilt = renderObject.debugBackdropFilterLayer?.filter;
      expect(rebuilt, isNotNull);
      expect(rebuilt, isNot(same(firstFilter)));
    },
    skip: skipProperGlassTests,
  );

  testWidgets(
    'reuses filter and matte across ancestor affine transforms',
    (tester) async {
      Widget transformedGlass(Matrix4 transform) => CupertinoApp(
        home: Transform(
          transform: transform,
          alignment: Alignment.topLeft,
          child: glass(),
        ),
      );

      await tester.pumpWidget(transformedGlass(Matrix4.identity()));
      await tester.pumpAndSettle();

      final renderObject = findLayer(tester);
      final firstFilter = renderObject.debugBackdropFilterLayer?.filter;
      expect(firstFilter, isNotNull);
      final renderer = renderObject.gpuGeometryRenderer!;
      final initialUploads = renderer.debugCoordinateUploadCount;
      final initialRenders = renderer.debugRenderCount;
      final matteBounds = renderObject.debugGeometryMatteBounds;
      expect(initialUploads, greaterThan(0));

      for (final transform in [
        Matrix4.translationValues(12, 8, 0),
        Matrix4.identity()
          ..translateByDouble(30, -10, 0, 1)
          ..rotateZ(.35)
          ..scaleByDouble(1.4, .7, 1, 1),
      ]) {
        await tester.pumpWidget(transformedGlass(transform));
        // Ancestor affine motion is compositor-only. The tracking layer
        // updates the live mapping without rebuilding geometry or the filter.
        tester.binding.scheduleFrame();
        await tester.pump();

        expect(
          renderObject.debugBackdropFilterLayer?.filter,
          same(firstFilter),
        );
        expect(renderer.debugRenderCount, initialRenders);
        expect(renderObject.debugGeometryMatteBounds, matteBounds);
      }
      expect(renderer.debugCoordinateUploadCount, greaterThan(initialUploads));
    },
    skip: skipProperGlassTests,
  );

  testWidgets(
    'drops the backdrop filter while the sample is idle',
    (tester) async {
      await tester.pumpWidget(glass());
      await tester.pumpAndSettle();

      final renderObject = findLayer(tester);
      expect(renderObject.debugBackdropFilterLayer, isNotNull);
      final initialRenders = renderObject.gpuGeometryRenderer!.debugRenderCount;

      await tester.pumpWidget(
        glass(settings: const LiquidGlassSettings(visibility: 0)),
      );
      await tester.pumpAndSettle();

      expect(renderObject.debugBackdropFilterLayer, isNull);
      expect(
        renderObject.gpuGeometryRenderer!.debugRenderCount,
        initialRenders,
      );

      await tester.pumpWidget(glass());
      await tester.pumpAndSettle();

      expect(renderObject.debugBackdropFilterLayer, isNotNull);
    },
    skip: skipProperGlassTests,
  );

  testWidgets(
    'keeps geometry matte bounds in layer space across ancestor motion',
    (tester) async {
      Widget movedGlass(Offset offset) => CupertinoApp(
        home: Transform.translate(
          offset: offset,
          child: glass(),
        ),
      );

      await tester.pumpWidget(movedGlass(Offset.zero));
      await tester.pumpAndSettle();

      final renderObject = findLayer(tester);
      final matteBounds = renderObject.debugGeometryMatteBounds;
      expect(matteBounds, isNot(Rect.zero));
      expect(
        MatrixUtils.matrixEquals(
          renderObject.matteTransform,
          Matrix4.identity(),
        ),
        isTrue,
      );

      await tester.pumpWidget(movedGlass(const Offset(40, -18)));
      tester.binding.scheduleFrame();
      await tester.pump();

      expect(renderObject.debugGeometryMatteBounds, matteBounds);
      expect(
        MatrixUtils.matrixEquals(
          renderObject.matteTransform,
          Matrix4.identity(),
        ),
        isTrue,
      );
    },
    skip: skipProperGlassTests,
  );
}
