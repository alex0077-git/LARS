import 'package:flutter/material.dart';

/// Turns a page by lifting its bottom-right corner, the way a sheet is turned.
class PageCurl extends StatelessWidget {
  const PageCurl({
    required this.progress,
    required this.child,
    super.key,
  });

  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0) return child;
    if (progress >= 1) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final curl = PageCurlGeometry.fromProgress(progress, size);
        final page = ColoredBox(
          color: const Color(0xF20B1411),
          child: child,
        );

        return IgnorePointer(
          child: Stack(
            fit: StackFit.expand,
            children: [
              ClipPath(
                clipper: _PolygonClipper(curl.flatPolygon),
                child: page,
              ),
              ClipPath(
                clipper: _PolygonClipper(curl.flapPolygon),
                child: Transform(
                  transform: curl.reflection,
                  child: page,
                ),
              ),
              CustomPaint(painter: _FoldShadowPainter(curl.foldSegment)),
            ],
          ),
        );
      },
    );
  }
}

/// Corner-turn geometry. The grabbed corner starts at the bottom right.
class PageCurlGeometry {
  const PageCurlGeometry({
    required this.corner,
    required this.flatPolygon,
    required this.flapPolygon,
    required this.reflection,
    required this.foldSegment,
  });

  final Offset corner;
  final List<Offset> flatPolygon;
  final List<Offset> flapPolygon;
  final Matrix4 reflection;
  final List<Offset> foldSegment;

  factory PageCurlGeometry.fromProgress(double progress, Size size) {
    final origin = Offset(size.width, size.height);
    final corner = cornerAt(progress, size);
    final mid = Offset(
      (origin.dx + corner.dx) / 2,
      (origin.dy + corner.dy) / 2,
    );
    final normal = _normal(corner - origin);
    final page = Rect.fromLTWH(0, 0, size.width, size.height);

    // The lifted flap is the side that still holds the original corner.
    final flapSide = _clipRect(page, mid, origin - mid);
    final flatSide = _clipRect(page, mid, corner - mid);
    final reflectedFlap = [
      for (final point in flapSide) reflectPoint(point, mid, normal),
    ];

    return PageCurlGeometry(
      corner: corner,
      flatPolygon: flatSide,
      flapPolygon: reflectedFlap,
      reflection: reflectionMatrix(mid, normal),
      foldSegment: _foldSegment(page, mid, normal),
    );
  }
}

/// Bottom-right corner path. It travels left and up until the page has left.
Offset cornerAt(double progress, Size size) {
  final t = progress.clamp(0.0, 1.0);
  return Offset(
    size.width * (1 - 1.45 * t),
    size.height * (1 - 0.78 * t),
  );
}

Offset reflectPoint(Offset point, Offset mid, Offset normal) {
  final delta = point - mid;
  final distance = delta.dx * normal.dx + delta.dy * normal.dy;
  return point - normal * (2 * distance);
}

Matrix4 reflectionMatrix(Offset mid, Offset normal) {
  final xx = 1 - 2 * normal.dx * normal.dx;
  final xy = -2 * normal.dx * normal.dy;
  final yy = 1 - 2 * normal.dy * normal.dy;
  final shift = normal.dx * mid.dx + normal.dy * mid.dy;
  final tx = 2 * shift * normal.dx;
  final ty = 2 * shift * normal.dy;
  return Matrix4(
    xx, xy, 0, 0,
    xy, yy, 0, 0,
    0, 0, 1, 0,
    tx, ty, 0, 1,
  );
}

Offset _normal(Offset direction) {
  final length = direction.distance;
  if (length == 0) return const Offset(-1, 0);
  return Offset(direction.dx / length, direction.dy / length);
}

List<Offset> _clipRect(Rect rect, Offset linePoint, Offset inward) {
  final corners = <Offset>[
    rect.topLeft,
    rect.topRight,
    rect.bottomRight,
    rect.bottomLeft,
  ];
  final clipped = <Offset>[];
  for (var i = 0; i < corners.length; i++) {
    final current = corners[i];
    final next = corners[(i + 1) % corners.length];
    final currentIn = _inside(current, linePoint, inward);
    final nextIn = _inside(next, linePoint, inward);
    if (currentIn) clipped.add(current);
    if (currentIn != nextIn) {
      clipped.add(_intersection(current, next, linePoint, inward));
    }
  }
  return clipped;
}

bool _inside(Offset point, Offset linePoint, Offset inward) {
  final delta = point - linePoint;
  return delta.dx * inward.dx + delta.dy * inward.dy >= -0.01;
}

Offset _intersection(
  Offset start,
  Offset end,
  Offset linePoint,
  Offset inward,
) {
  final direction = end - start;
  final denom = direction.dx * inward.dx + direction.dy * inward.dy;
  if (denom.abs() < 0.0001) return start;
  final toLine = linePoint - start;
  final t = (toLine.dx * inward.dx + toLine.dy * inward.dy) / denom;
  return start + direction * t.clamp(0.0, 1.0);
}

List<Offset> _foldSegment(Rect rect, Offset mid, Offset normal) {
  final along = Offset(-normal.dy, normal.dx);
  final hits = <Offset>[];
  void consider(Offset a, Offset b) {
    final edge = b - a;
    final denom = along.dx * edge.dy - along.dy * edge.dx;
    if (denom.abs() < 0.0001) return;
    final delta = a - mid;
    final t = (delta.dx * edge.dy - delta.dy * edge.dx) / denom;
    final u = (delta.dx * along.dy - delta.dy * along.dx) / denom;
    if (u < -0.01 || u > 1.01) return;
    hits.add(mid + along * t);
  }

  consider(rect.topLeft, rect.topRight);
  consider(rect.topRight, rect.bottomRight);
  consider(rect.bottomRight, rect.bottomLeft);
  consider(rect.bottomLeft, rect.topLeft);
  if (hits.length < 2) return const [];
  hits.sort((a, b) => a.dx == b.dx ? a.dy.compareTo(b.dy) : a.dx.compareTo(b.dx));
  return [hits.first, hits.last];
}

class _PolygonClipper extends CustomClipper<Path> {
  const _PolygonClipper(this.points);

  final List<Offset> points;

  @override
  Path getClip(Size size) {
    if (points.length < 3) return Path();
    return Path()..addPolygon(points, true);
  }

  @override
  bool shouldReclip(covariant _PolygonClipper oldClipper) {
    return oldClipper.points != points;
  }
}

class _FoldShadowPainter extends CustomPainter {
  const _FoldShadowPainter(this.segment);

  final List<Offset> segment;

  @override
  void paint(Canvas canvas, Size size) {
    if (segment.length < 2) return;
    final paint = Paint()
      ..color = const Color(0x66000000)
      ..strokeWidth = 10
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(segment.first, segment.last, paint);

    final edge = Paint()
      ..color = const Color(0xCCF4F1EA)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(segment.first, segment.last, edge);
  }

  @override
  bool shouldRepaint(covariant _FoldShadowPainter oldDelegate) {
    return oldDelegate.segment != segment;
  }
}