// Un fichier JSON par projet, écriture atomique et copie de secours.
import 'dart:convert';
import 'dart:io';

import '../core/model.dart';

class ProjectStore {
  ProjectStore(this.directory);
  final Directory directory;
  Future<void> _queue = Future<void>.value();

  File _file(String id) => File('${directory.path}/$id.azph');

  /// Les sauvegardes sont mises en file pour ne jamais se chevaucher.
  Future<void> save(Project project) {
    project.updatedAt = DateTime.now();
    final text = jsonEncode(project.toJson());
    final file = _file(project.id);
    final next = _queue.catchError((Object _) {}).then((_) async {
      await directory.create(recursive: true);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(text, flush: true);
      if (await file.exists()) await file.copy('${file.path}.bak');
      await tmp.rename(file.path);
    });
    _queue = next;
    return next;
  }

  /// Charge un projet ; utilise la copie de secours si le fichier est abîmé.
  Future<Project> load(String id) async {
    try {
      return await _read(_file(id));
    } catch (_) {
      return _read(File('${_file(id).path}.bak'));
    }
  }

  Future<Project> _read(File f) async =>
      Project.fromJson(jsonDecode(await f.readAsString()) as Map<String, dynamic>);

  Future<List<Project>> list() async {
    // Attend les sauvegardes en cours.
    await _queue.catchError((Object _) {});
    if (!await directory.exists()) return [];
    final result = <Project>[];
    await for (final entry in directory.list()) {
      if (entry is! File || !entry.path.endsWith('.azph')) continue;
      final name = entry.uri.pathSegments.last;
      try {
        result.add(await load(name.substring(0, name.length - 5)));
      } catch (_) {
        // Fichier illisible : on le laisse en place sans bloquer la liste.
      }
    }
    result.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return result;
  }

  Future<Project> create(String name) async {
    final p = Project(id: DateTime.now().microsecondsSinceEpoch.toString(), name: name);
    await save(p);
    return p;
  }

  Future<Project> duplicate(Project source) async {
    final json = source.toJson();
    json['id'] = DateTime.now().microsecondsSinceEpoch.toString();
    json['name'] = '${source.name} (copie)';
    final copy = Project.fromJson(json);
    await save(copy);
    return copy;
  }

  Future<void> delete(String id) async {
    for (final suffix in ['', '.bak', '.tmp']) {
      final f = File('${_file(id).path}$suffix');
      if (await f.exists()) await f.delete();
    }
  }
}
