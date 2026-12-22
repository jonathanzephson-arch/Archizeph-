import 'package:archizeph/core/editing.dart';
import 'package:archizeph/core/geometry.dart';
import 'package:archizeph/core/model.dart';
import 'package:archizeph/core/rooms.dart';
import 'package:archizeph/data/project_store.dart';
import 'package:archizeph/state/editor_controller.dart';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

Project rectangle() {
  final p = Project(id: 't', name: 'Test');
  final l = p.levels.first;
  const c = [Vec2(0, 0), Vec2(4, 0), Vec2(4, 3), Vec2(0, 3)];
  for (var i = 0; i < 4; i++) {
    addWall(p, l, c[i], c[(i + 1) % 4], thickness: 0.2);
  }
  return p;
}

void main() {
  test('surface intérieure d\'un rectangle', () {
    final rooms = findRooms(rectangle().levels.first);
    expect(rooms.length, 1);
    expect(rooms.single.area, closeTo(3.8 * 2.8, 1e-6));
  });

  test('une cloison crée deux pièces', () {
    final p = rectangle();
    addWall(p, p.levels.first, const Vec2(2, 0), const Vec2(2, 3), thickness: 0.2);
    final rooms = findRooms(p.levels.first);
    expect(rooms.length, 2);
    expect(rooms.first.area, closeTo(1.8 * 2.8, 1e-6));
  });

  test('un mur libre ne change pas la pièce', () {
    final p = rectangle();
    addWall(p, p.levels.first, const Vec2(0, 0), const Vec2(-2, 0));
    expect(findRooms(p.levels.first).length, 1);
  });

  test('pas de pièce si le contour est ouvert', () {
    final p = rectangle();
    p.levels.first.walls.removeLast();
    expect(findRooms(p.levels.first), isEmpty);
  });

  test('une porte suit le bon morceau quand le mur est découpé', () {
    final p = rectangle();
    final l = p.levels.first;
    addOpening(p, l.walls.first, OpeningType.door, 3);
    addWall(p, l, const Vec2(2, 0), const Vec2(2, 3));
    final owner = l.walls.singleWhere((w) => w.openings.isNotEmpty);
    expect(owner.start.x, closeTo(2, 1e-6));
    expect(owner.openings.single.offset, closeTo(1, 1e-6));
  });

  test('deux ouvertures ne se chevauchent pas', () {
    final p = rectangle();
    final w = p.levels.first.walls.first;
    expect(addOpening(p, w, OpeningType.window, 2), isNotNull);
    expect(addOpening(p, w, OpeningType.door, 2.2), isNull);
  });

  test('une modification qui perdrait une porte est refusée', () {
    final p = rectangle();
    addOpening(p, p.levels.first.walls.first, OpeningType.door, 2);
    final c = EditorController(p, ProjectStore(Directory.systemTemp));
    final ok = c.apply(() => setLength(c.level, c.level.walls.first, 0.5));
    expect(ok, isFalse);
    expect(openingCount(c.level), 1);
    expect(c.level.walls.first.length, closeTo(4, 1e-6));
    c.dispose();
  });

  test('un projet de version 1 reste lisible', () {
    final p = Project.fromJson({
      'format': 'archizeph',
      'schemaVersion': 1,
      'id': 'a',
      'name': 'ancien',
      'nextId': 2,
      'gridStep': 0.25,
      'updatedAt': '2026-12-22T10:00:00',
      'levels': [
        {
          'name': 'Rez-de-chaussée',
          'elevation': 0,
          'height': 2.8,
          'walls': [
            {'id': 1, 'start': [0, 0], 'end': [3, 0], 'thickness': 0.15, 'height': 2.8}
          ]
        }
      ]
    });
    expect(p.levels.first.walls.single.openings, isEmpty);
  });
}
