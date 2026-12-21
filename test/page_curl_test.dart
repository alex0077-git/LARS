import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lars_frontend/features/connect/page_curl.dart';

void main() {
  const size = Size(1280, 640);

  test('Page turn starts at the bottom-right corner', () {
    expect(cornerAt(0, size), const Offset(1280, 640));
  });

  test('Page turn pulls the bottom-right corner left and up', () {
    final corner = cornerAt(0.4, size);
    expect(corner.dx, lessThan(size.width));
    expect(corner.dy, lessThan(size.height));
  });

  test('The lifted corner reflects onto the moving corner', () {
    final curl = PageCurlGeometry.fromProgress(0.35, size);
    final origin = Offset(size.width, size.height);
    final mid = Offset(
      (origin.dx + curl.corner.dx) / 2,
      (origin.dy + curl.corner.dy) / 2,
    );
    final direction = curl.corner - origin;
    final normal = direction / direction.distance;
    final reflected = reflectPoint(origin, mid, normal);
    expect(reflected.dx, closeTo(curl.corner.dx, 0.01));
    expect(reflected.dy, closeTo(curl.corner.dy, 0.01));
  });
}
