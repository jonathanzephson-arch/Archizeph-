// Géométrie pure, en mètres. Aucune dépendance à Flutter.
import 'dart:math' as math;

const double kEps = 1e-4;

class Vec2 {
  const Vec2(this.x, this.y);
  final double x;
  final double y;

  Vec2 operator +(Vec2 o) => Vec2(x + o.x, y + o.y);
  Vec2 operator -(Vec2 o) => Vec2(x - o.x, y - o.y);
  Vec2 operator *(double k) => Vec2(x * k, y * k);
  double get length => math.sqrt(x * x + y * y);
  double distanceTo(Vec2 o) => (this - o).length;
  double dot(Vec2 o) => x * o.x + y * o.y;
  double cross(Vec2 o) => x * o.y - y * o.x;
  Vec2 get normalized => length < kEps ? const Vec2(0, 0) : this * (1 / length);
  Vec2 get normal => Vec2(-y, x);
  bool closeTo(Vec2 o, [double eps = kEps]) => distanceTo(o) <= eps;

  @override
  String toString() => '($x, $y)';
}

/// Paramètre t (0..1) du point du segment [a,b] le plus proche de p.
double projectOnSegment(Vec2 p, Vec2 a, Vec2 b) {
  final ab = b - a;
  final len2 = ab.dot(ab);
  if (len2 < kEps * kEps) return 0;
  return ((p - a).dot(ab) / len2).clamp(0.0, 1.0).toDouble();
}

Vec2 closestOnSegment(Vec2 p, Vec2 a, Vec2 b) =>
    a + (b - a) * projectOnSegment(p, a, b);

/// Intersection de deux segments, ou null s'ils sont parallèles ou disjoints.
Vec2? segmentIntersection(Vec2 a, Vec2 b, Vec2 c, Vec2 d) {
  final r = b - a;
  final s = d - c;
  final den = r.cross(s);
  if (den.abs() < 1e-9) return null;
  final t = (c - a).cross(s) / den;
  final u = (c - a).cross(r) / den;
  const m = 1e-6;
  if (t < -m || t > 1 + m || u < -m || u > 1 + m) return null;
  return a + r * t;
}

/// Intersection de deux droites données par un point et une direction.
Vec2? lineIntersection(Vec2 p, Vec2 dp, Vec2 q, Vec2 dq) {
  final den = dp.cross(dq);
  if (den.abs() < 1e-6) return null;
  return p + dp * ((q - p).cross(dq) / den);
}
