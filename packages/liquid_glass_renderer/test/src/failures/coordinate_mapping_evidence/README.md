# Coordinate mapping golden evidence

These images preserve the reviewed macOS Impeller output before updating the
two coordinate-mapping baselines with Flutter 3.44.1.

- `composed_filter_coordinates_*`: the fixed background grid is the alignment
  oracle. The translated, blurred matte remains centered on its declared
  bounds, and its distortion follows the grid without clipping or displacement.
- `transform_dpr2_*`: the red child border is the alignment oracle. In the
  corrected output, the scaled matte follows that border on all four sides;
  the previous baseline visibly displaced the matte vertically.

For each fixture, `before` is the previous baseline, `after` is the reviewed
candidate, and `diff` is Alchemist's masked pixel difference.
