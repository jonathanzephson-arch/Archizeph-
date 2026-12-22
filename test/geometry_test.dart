import 'package:archizeph/core/editing.dart';
import 'package:archizeph/core/geometry.dart';
import 'package:archizeph/core/joints.dart';
import 'package:archizeph/core/model.dart';
import 'package:archizeph/core/snapping.dart';
import 'package:flutter_test/flutter_test.dart';

Project project() => Project(id: 't', name: 'Test');

void main() {
  test('intersection de deux segments', () {
    final x = segmentIntersection(const Vec2(0, 0), const Vec2(2, 2), const Vec2(0, 2), const Vec2(2, 0));
    expect(x!.closeTo(const Vec2(1, 1)), isTrue);
  });

  test('deux murs qui se croisent sont découpés en quatre', () {
    final p = project();
    final l = p.levels.first;
    addWall(p, l, const Vec2(0, 1), const Vec2(4, 1));
    addWall(p, l, const Vec2(2, 0), const Vec2(2, 3));
    expect(l.walls.length, 4);
    expect(l.walls.map((w) => w.id).toSet().length, 4);
  });

  test('jonction en T : le mur traversé est découpé', () {
    final p = project();
    final l = p.levels.first;
    addWall(p, l, const Vec2(0, 0), const Vec2(4, 0));
    addWall(p, l, const Vec2(2, 0), const Vec2(2, 3));
    expect(l.walls.length, 3);
  });

  test('un mur trop court ou en double est ignoré', () {
    final p = project();
    final l = p.levels.first;
    expect(addWall(p, l, const Vec2(0, 0), const Vec2(0.01, 0)), isFalse);
    addWall(p, l, const Vec2(0, 0), const Vec2(3, 0));
    addWall(p, l, const Vec2(3, 0), const Vec2(0, 0));
    expect(l.walls.length, 1);
  });

  test('changer la longueur déplace le mur voisin', () {
    final p = project();
    final l = p.levels.first;
    addWall(p, l, const Vec2(0, 0), const Vec2(3, 0));
    addWall(p, l, const Vec2(3, 0), const Vec2(3, 2));
    expect(setLength(l, l.walls.first, 5), isTrue);
    expect(l.walls[1].start.closeTo(const Vec2(5, 0)), isTrue);
  });

  test("l'angle droit donne un coin net", () {
    final p = project();
    final l = p.levels.first;
    addWall(p, l, const Vec2(0, 0), const Vec2(3, 0), thickness: 0.2);
    addWall(p, l, const Vec2(3, 0), const Vec2(3, 2), thickness: 0.2);
    final corners = wallOutlines(l)[l.walls.first.id]!;
    expect(corners.any((c) => c.closeTo(const Vec2(3.1, -0.1))), isTrue);
    expect(corners.any((c) => c.closeTo(const Vec2(2.9, 0.1))), isTrue);
  });

  test("accrochage : extrémité avant grille", () {
    final p = project();
    final l = p.levels.first;
    addWall(p, l, const Vec2(0.1, 0), const Vec2(3.1, 0));
    final end = snapPoint(const Vec2(3.15, 0.05), level: l, gridStep: 0.25, tolerance: 0.2);
    expect(end.kind, SnapKind.endpoint);
    final grid = snapPoint(const Vec2(6.1, 2.9), level: l, gridStep: 0.25, tolerance: 0.2);
    expect(grid.kind, SnapKind.grid);
    expect(grid.point.closeTo(const Vec2(6, 3)), isTrue);
  });
}
