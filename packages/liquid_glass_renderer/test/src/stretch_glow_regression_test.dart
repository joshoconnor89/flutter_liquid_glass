import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:liquid_glass_renderer/liquid_glass_renderer.dart';
import 'package:liquid_glass_renderer/src/rendering/liquid_glass_layer.dart';

import 'shared.dart';

void main() {
  const targetKey = Key('stretch-glow-target');

  Widget buildSubject() {
    return const MaterialApp(
      home: Scaffold(
        body: Center(
          child: SizedBox.square(
            dimension: 240,
            child: LiquidGlassLayer(
              child: LiquidGlassBlendGroup(
                child: Center(
                  child: LiquidStretch(
                    child: LiquidGlass.grouped(
                      shape: LiquidRoundedRectangle(borderRadius: 24),
                      child: GlassGlow(
                        glowColor: Colors.white,
                        child: SizedBox.square(
                          key: targetKey,
                          dimension: 120,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  RenderLiquidGlassLayer findLayer(WidgetTester tester) {
    return tester.allRenderObjects
        .whereType<RenderLiquidGlassLayer>()
        .where((renderObject) => renderObject.gpuGeometryRenderer != null)
        .last;
  }

  RenderObject findGlow(WidgetTester tester) {
    RenderObject? result;
    void visit(RenderObject renderObject) {
      if (renderObject.runtimeType.toString() == '_RenderGlassGlowLayer') {
        result = renderObject;
        return;
      }
      renderObject.visitChildren(visit);
    }

    visit(tester.renderObject(find.byType(GlassGlowLayer)));
    return result!;
  }

  double glowAlpha(WidgetTester tester) {
    return ((findGlow(tester) as dynamic).glowColor as Color).a;
  }

  double stretchScale(WidgetTester tester) {
    return tester
        .widgetList<Transform>(
          find.descendant(
            of: find.byType(LiquidStretch),
            matching: find.byType(Transform),
          ),
        )
        .map((widget) => widget.transform.getMaxScaleOnAxis())
        .reduce((a, b) => a > b ? a : b);
  }

  testWidgets(
    'first drag release settles stretch, glow, and layer repaint',
    (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.pump();
      await tester.pump();

      final layer = findLayer(tester);
      final initialPaintCount = layer.debugPaintCount;
      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(targetKey)),
      );
      await gesture.moveBy(const Offset(48, 20));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));

      expect(stretchScale(tester), greaterThan(1));
      expect(glowAlpha(tester), greaterThan(0));

      await gesture.up();
      final paintCountAtRelease = layer.debugPaintCount;
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(layer.debugPaintCount, greaterThan(paintCountAtRelease));

      await tester.pumpAndSettle();
      expect(stretchScale(tester), moreOrLessEquals(1));
      expect(glowAlpha(tester), moreOrLessEquals(0));
      expect(layer.debugPaintCount, greaterThan(initialPaintCount));
    },
    skip: expectFlutterGpuFallback,
  );

  testWidgets(
    'pointer cancel settles stretch and glow',
    (tester) async {
      await tester.pumpWidget(buildSubject());
      await tester.pump();
      await tester.pump();

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(targetKey)),
      );
      await gesture.moveBy(const Offset(48, 20));
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 16));
      expect(stretchScale(tester), greaterThan(1));
      expect(glowAlpha(tester), greaterThan(0));

      await gesture.cancel();
      await tester.pumpAndSettle();

      expect(stretchScale(tester), moreOrLessEquals(1));
      expect(glowAlpha(tester), moreOrLessEquals(0));
    },
    skip: expectFlutterGpuFallback,
  );
}
