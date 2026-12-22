import 'dart:convert';
import 'dart:io';

import 'package:archizeph/core/editing.dart';
import 'package:archizeph/core/geometry.dart';
import 'package:archizeph/core/model.dart';
import 'package:archizeph/data/project_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory dir;
  late ProjectStore store;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('azph');
    store = ProjectStore(dir);
  });
  tearDown(() => dir.delete(recursive: true));

  test('sauvegarde puis restauration', () async {
    final p = await store.create('Villa');
    addWall(p, p.levels.first, const Vec2(0, 0), const Vec2(4, 0), thickness: 0.2);
    await store.save(p);
    final back = await store.load(p.id);
    expect(back.name, 'Villa');
    expect(back.levels.first.walls.single.thickness, 0.2);
    expect(back.levels.first.walls.single.length, closeTo(4, 1e-9));
  });

  test('fichier abîmé : la copie de secours est utilisée', () async {
    final p = await store.create('Villa');
    await store.save(p);
    await File('${dir.path}/${p.id}.azph').writeAsString('{abîmé');
    expect((await store.load(p.id)).name, 'Villa');
  });

  test('dupliquer et supprimer', () async {
    final p = await store.create('Villa');
    final copy = await store.duplicate(p);
    expect((await store.list()).length, 2);
    await store.delete(copy.id);
    expect((await store.list()).length, 1);
  });

  test("une version future est refusée", () {
    final json = jsonDecode(jsonEncode(Project(id: 'a', name: 'b').toJson())) as Map<String, dynamic>;
    json['schemaVersion'] = 99;
    expect(() => Project.fromJson(json), throwsFormatException);
  });
}
