// Accrochage : extrémités, intersections, murs, angles, axes, grille.
import 'dart:math' as math;

import 'geometry.dart';
import 'model.dart';

enum SnapKind { none, endpoint, intersection, onWall, angle, axis, grid }

class Snap {
  const Snap(this.point, this.kind);
  final Vec2 point;
  final SnapKind kind;
}

class SnapSettings {
  const SnapSettings({
    this.grid = true,
    this.objects = true,
    this.angles = true,
    this.angleStep = 15,
  });
  final bool grid;
  final bool objects;
  final bool angles;
  final double angleStep;
}

Snap snapPoint(
  Vec2 raw, {
  required Level level,
  required double gridStep,
  required double tolerance,
  Vec2? from,
  SnapSettings settings = const SnapSettings(),
  Set<int> ignore = const {},
}) {
  final walls = [for (final w in level.walls) if (!ignore.contains(w.id)) w];

  if (settings.objects) {
    Snap? best;
    var bestDistance = tolerance;
    void consider(Vec2 q, SnapKind kind) {
      final d = q.distanceTo(raw);
      if (d <= bestDistance) {
        best = Snap(q, kind);
        bestDistance = d;
      }
    }

    for (final w in walls) {
      consider(w.start, SnapKind.endpoint);
      consider(w.end, SnapKind.endpoint);
    }
    if (best != null) return best!;

    for (var i = 0; i < walls.length; i++) {
      for (var j = i + 1; j < walls.length; j++) {
        final x = segmentIntersection(
            walls[i].start, walls[i].end, walls[j].start, walls[j].end);
        if (x != null) consider(x, SnapKind.intersection);
      }
    }
    if (best != null) return best!;

    for (final w in walls) {
      consider(closestOnSegment(raw, w.start, w.end), SnapKind.onWall);
    }
    if (best != null) return best!;
  }

  if (from != null && settings.angles && raw.distanceTo(from) > tolerance) {
    final d = raw - from;
    final step = settings.angleStep * math.pi / 180;
    final angle = (math.atan2(d.y, d.x) / step).round() * step;
    var length = d.length;
    if (settings.grid) length = (length / gridStep).round() * gridStep;
    return Snap(from + Vec2(math.cos(angle), math.sin(angle)) * length, SnapKind.angle);
  }

  // Alignement sur les axes des extrémités existantes.
  var x = raw.x;
  var y = raw.y;
  var aligned = false;
  if (settings.objects) {
    for (final w in walls) {
      for (final q in [w.start, w.end]) {
        if ((q.x - raw.x).abs() < tolerance / 2) {
          x = q.x;
          aligned = true;
        }
        if ((q.y - raw.y).abs() < tolerance / 2) {
          y = q.y;
          aligned = true;
        }
      }
    }
  }
  if (aligned) return Snap(Vec2(x, y), SnapKind.axis);

  if (settings.grid) {
    return Snap(
        Vec2((raw.x / gridStep).round() * gridStep,
            (raw.y / gridStep).round() * gridStep),
        SnapKind.grid);
  }
  return Snap(raw, SnapKind.none);
}
