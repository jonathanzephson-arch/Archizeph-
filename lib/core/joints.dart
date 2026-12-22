// Contour de chaque mur avec des angles nets aux jonctions.
import 'dart:math' as math;

import 'geometry.dart';
import 'model.dart';

class _End {
  _End(this.wall, this.atStart)
      : direction = ((atStart ? wall.end - wall.start : wall.start - wall.end)).normalized;
  final Wall wall;
  final bool atStart;
  final Vec2 direction;
  late Vec2 left;
  late Vec2 right;
  Vec2 get node => atStart ? wall.start : wall.end;
  double get half => wall.thickness / 2;
  double get angle => math.atan2(direction.y, direction.x);
}

/// Polygone (au sol) de chaque mur, indexé par identifiant.
Map<int, List<Vec2>> wallOutlines(Level level) {
  final starts = <int, _End>{};
  final ends = <int, _End>{};
  final nodes = <String, List<_End>>{};
  String key(Vec2 p) => '${(p.x * 1000).round()}:${(p.y * 1000).round()}';

  for (final w in level.walls) {
    for (final atStart in [true, false]) {
      final e = _End(w, atStart);
      e.left = e.node + e.direction.normal * e.half;
      e.right = e.node - e.direction.normal * e.half;
      (atStart ? starts : ends)[w.id] = e;
      nodes.putIfAbsent(key(e.node), () => <_End>[]).add(e);
    }
  }

  for (final list in nodes.values) {
    if (list.length < 2) continue;
    list.sort((a, b) => a.angle.compareTo(b.angle));
    for (var i = 0; i < list.length; i++) {
      final a = list[i];
      final b = list[(i + 1) % list.length];
      final corner = lineIntersection(a.left, a.direction, b.right, b.direction);
      // Limite les pointes très longues des angles aigus.
      if (corner != null && corner.distanceTo(a.node) <= 4 * math.max(a.half, b.half)) {
        a.left = corner;
        b.right = corner;
      }
    }
  }

  return {
    for (final w in level.walls)
      w.id: [
        starts[w.id]!.right,
        ends[w.id]!.left,
        w.end,
        ends[w.id]!.right,
        starts[w.id]!.left,
        w.start,
      ]
  };
}
