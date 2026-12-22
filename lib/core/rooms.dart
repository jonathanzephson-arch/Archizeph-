// Détection des pièces : faces fermées du graphe des murs.
import 'dart:math' as math;

import 'geometry.dart';
import 'model.dart';

class Room {
  Room(this.axis, this.outline, this.area, this.label);

  /// Contour sur l'axe des murs.
  final List<Vec2> axis;

  /// Contour intérieur (nu des murs).
  final List<Vec2> outline;

  /// Surface intérieure en m².
  final double area;
  final RoomLabel? label;

  bool contains(Vec2 p) => pointInPolygon(p, axis);

  Vec2 get center {
    var x = 0.0;
    var y = 0.0;
    for (final p in outline) {
      x += p.x;
      y += p.y;
    }
    return Vec2(x / outline.length, y / outline.length);
  }
}

double signedArea(List<Vec2> poly) {
  var sum = 0.0;
  for (var i = 0; i < poly.length; i++) {
    sum += poly[i].cross(poly[(i + 1) % poly.length]);
  }
  return sum / 2;
}

bool pointInPolygon(Vec2 p, List<Vec2> poly) {
  var inside = false;
  for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    final a = poly[i];
    final b = poly[j];
    if ((a.y > p.y) != (b.y > p.y) &&
        p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x) {
      inside = !inside;
    }
  }
  return inside;
}

class _Edge {
  _Edge(this.from, this.to, this.half);
  final int from;
  final int to;
  final double half;
}

/// Les murs doivent déjà être découpés aux jonctions (voir normalize).
List<Room> findRooms(Level level) {
  final points = <Vec2>[];
  final ids = <String, int>{};
  int node(Vec2 p) => ids.putIfAbsent('${(p.x * 1000).round()}:${(p.y * 1000).round()}', () {
        points.add(p);
        return points.length - 1;
      });

  var walls = [for (final w in level.walls) (node(w.start), node(w.end), w.thickness / 2)];

  // Retire les murs libres, qui ne ferment aucune pièce.
  while (true) {
    final degree = <int, int>{};
    for (final w in walls) {
      degree[w.$1] = (degree[w.$1] ?? 0) + 1;
      degree[w.$2] = (degree[w.$2] ?? 0) + 1;
    }
    final kept = [for (final w in walls) if (degree[w.$1]! > 1 && degree[w.$2]! > 1) w];
    if (kept.length == walls.length) break;
    walls = kept;
  }

  final out = <int, List<_Edge>>{};
  for (final w in walls) {
    out.putIfAbsent(w.$1, () => []).add(_Edge(w.$1, w.$2, w.$3));
    out.putIfAbsent(w.$2, () => []).add(_Edge(w.$2, w.$1, w.$3));
  }
  double angle(_Edge e) {
    final d = points[e.to] - points[e.from];
    return math.atan2(d.y, d.x);
  }

  for (final list in out.values) {
    list.sort((a, b) => angle(a).compareTo(angle(b)));
  }

  final visited = <String>{};
  final rooms = <Room>[];
  for (final list in out.values) {
    for (final first in list) {
      final face = <_Edge>[];
      var edge = first;
      while (visited.add('${edge.from}>${edge.to}')) {
        face.add(edge);
        final next = out[edge.to]!;
        final back = next.indexWhere((e) => e.to == edge.from);
        edge = next[(back - 1 + next.length) % next.length];
      }
      if (face.length < 3) continue;
      final axis = [for (final e in face) points[e.from]];
      // Le contour extérieur est parcouru dans l'autre sens : surface négative.
      if (signedArea(axis) <= 0.01) continue;
      final outline = _inset(points, face);
      final area = signedArea(outline);
      if (area <= 0.01) continue;
      RoomLabel? label;
      for (final l in level.labels) {
        if (pointInPolygon(l.point, axis)) label = l;
      }
      rooms.add(Room(axis, outline, area, label));
    }
  }
  return rooms;
}

/// Décale chaque côté vers l'intérieur d'une demi-épaisseur.
List<Vec2> _inset(List<Vec2> points, List<_Edge> face) {
  final result = <Vec2>[];
  for (var i = 0; i < face.length; i++) {
    final a = face[(i - 1 + face.length) % face.length];
    final b = face[i];
    final da = (points[a.to] - points[a.from]).normalized;
    final db = (points[b.to] - points[b.from]).normalized;
    final pa = points[b.from] + da.normal * a.half;
    final pb = points[b.from] + db.normal * b.half;
    final corner = lineIntersection(pa, da, pb, db);
    if (corner != null && corner.distanceTo(points[b.from]) <= 4 * math.max(a.half, b.half)) {
      result.add(corner);
    } else {
      result
        ..add(pa)
        ..add(pb);
    }
  }
  return result;
}
