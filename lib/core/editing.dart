// Opérations sur les murs : ajout, jonctions, déplacement, duplication.
import 'dart:math' as math;

import 'geometry.dart';
import 'model.dart';

const double kMinWall = 0.05;
const double _joinTolerance = 0.001;

/// Ajoute un mur puis découpe les murs qui se croisent ou se touchent.
/// Retourne false si le mur est trop court.
bool addWall(Project p, Level level, Vec2 a, Vec2 b,
    {double thickness = 0.15, double? height}) {
  if (a.distanceTo(b) < kMinWall) return false;
  level.walls.add(Wall(
    id: p.takeId(),
    start: a,
    end: b,
    thickness: thickness,
    height: height ?? level.height,
  ));
  normalize(p, level);
  return true;
}

/// Découpe chaque mur aux croisements et aux jonctions en T,
/// puis supprime les murs nuls ou en double.
void normalize(Project p, Level level) {
  final source = List<Wall>.of(level.walls);
  final result = <Wall>[];
  for (final w in source) {
    final cuts = <double>[];
    void addCut(Vec2 point) {
      if (point.distanceTo(w.start) <= kMinWall) return;
      if (point.distanceTo(w.end) <= kMinWall) return;
      if (closestOnSegment(point, w.start, w.end).distanceTo(point) > _joinTolerance) {
        return;
      }
      cuts.add(projectOnSegment(point, w.start, w.end));
    }

    for (final v in source) {
      if (identical(v, w)) continue;
      addCut(v.start);
      addCut(v.end);
      final x = segmentIntersection(w.start, w.end, v.start, v.end);
      if (x != null) addCut(x);
    }
    cuts.sort();

    var from = w.start;
    var first = true;
    final points = [for (final t in cuts) w.start + (w.end - w.start) * t, w.end];
    for (final to in points) {
      if (from.distanceTo(to) < kMinWall) continue;
      final piece = w.copyWith(id: first ? w.id : p.takeId(), start: from, end: to);
      _keepOpenings(w, piece);
      result.add(piece);
      first = false;
      from = to;
    }
  }

  level.walls.clear();
  for (final w in result) {
    final duplicate = level.walls.any((v) =>
        (v.start.closeTo(w.start, _joinTolerance) && v.end.closeTo(w.end, _joinTolerance)) ||
        (v.start.closeTo(w.end, _joinTolerance) && v.end.closeTo(w.start, _joinTolerance)));
    if (!duplicate) level.walls.add(w);
  }
}

/// Déplace des nœuds : les murs voisins suivent. Refusé si un mur devient nul.
bool moveNodes(Level level, Map<Vec2, Vec2> moves) {
  Vec2 target(Vec2 point) {
    for (final e in moves.entries) {
      if (point.closeTo(e.key, _joinTolerance)) return e.value;
    }
    return point;
  }

  final next = [for (final w in level.walls) (target(w.start), target(w.end))];
  if (next.any((s) => s.$1.distanceTo(s.$2) < kMinWall)) return false;
  for (var i = 0; i < level.walls.length; i++) {
    level.walls[i].start = next[i].$1;
    level.walls[i].end = next[i].$2;
  }
  return true;
}

bool moveWall(Level level, Wall w, Vec2 delta) =>
    moveNodes(level, {w.start: w.start + delta, w.end: w.end + delta});

/// Change la longueur en gardant le point de départ.
bool setLength(Level level, Wall w, double length) {
  if (length < kMinWall) return false;
  final end = w.start + (w.end - w.start).normalized * length;
  return moveNodes(level, {w.end: end});
}

/// Change l'orientation (degrés) en gardant le point de départ.
bool setAngle(Level level, Wall w, double degrees) {
  final r = degrees * math.pi / 180;
  final end = w.start + Vec2(math.cos(r), math.sin(r)) * w.length;
  return moveNodes(level, {w.end: end});
}

void deleteWall(Level level, int id) => level.walls.removeWhere((w) => w.id == id);

Wall duplicateWall(Project p, Level level, Wall w, {Vec2 offset = const Vec2(0.5, 0.5)}) {
  final copy = w.copyWith(id: p.takeId(), start: w.start + offset, end: w.end + offset);
  for (var i = 0; i < copy.openings.length; i++) {
    copy.openings[i] = copy.openings[i].copy(id: p.takeId());
  }
  level.walls.add(copy);
  return copy;
}

/// Murs partageant une extrémité avec [w].
List<Wall> neighbours(Level level, Wall w) => [
      for (final v in level.walls)
        if (v.id != w.id &&
            [v.start, v.end].any((q) =>
                q.closeTo(w.start, _joinTolerance) || q.closeTo(w.end, _joinTolerance)))
          v
    ];

/// Garde sur [piece] les ouvertures de [source] dont le centre s'y trouve,
/// en les replaçant à l'intérieur du morceau. Trop larges : retirées.
void _keepOpenings(Wall source, Wall piece) {
  final base = source.start.distanceTo(piece.start);
  final kept = <Opening>[];
  for (final o in source.openings) {
    final local = o.offset - base;
    final isFirst = base < kMinWall;
    final isLast = base + piece.length > source.length - kMinWall;
    if (local < 0 && !isFirst) continue;
    if (local >= piece.length && !isLast) continue;
    if (o.width > piece.length + _joinTolerance) continue;
    final offset = math.max(o.width / 2, math.min(piece.length - o.width / 2, local));
    if (kept.any((k) => (k.offset - offset).abs() < (k.width + o.width) / 2 - _joinTolerance)) {
      continue;
    }
    kept.add(o.copy(offset: offset));
  }
  piece.openings
    ..clear()
    ..addAll(kept);
}

int openingCount(Level level) =>
    level.walls.fold(0, (total, w) => total + w.openings.length);

/// Vrai si une ouverture de cette largeur tient à cet endroit du mur.
bool openingFits(Wall w, double offset, double width, {int? ignore}) {
  if (offset - width / 2 < -_joinTolerance) return false;
  if (offset + width / 2 > w.length + _joinTolerance) return false;
  return !w.openings.any((o) =>
      o.id != ignore && (o.offset - offset).abs() < (o.width + width) / 2 - _joinTolerance);
}

/// Insère une porte ou une fenêtre au plus près de [offset].
Opening? addOpening(Project p, Wall w, OpeningType type, double offset) {
  final door = type == OpeningType.door;
  final width = door ? 0.9 : 1.2;
  if (w.length < width) return null;
  final at = math.max(width / 2, math.min(w.length - width / 2, offset));
  if (!openingFits(w, at, width)) return null;
  final o = Opening(
    id: p.takeId(),
    type: type,
    offset: at,
    width: width,
    height: door ? 2.1 : 1.2,
    sill: door ? 0 : 0.9,
  );
  w.openings.add(o);
  return o;
}
