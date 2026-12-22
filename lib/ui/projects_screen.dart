// Mes projets : créer, ouvrir, renommer, dupliquer, supprimer.
import 'package:flutter/material.dart';

import '../core/model.dart';
import '../data/project_store.dart';
import 'dialogs.dart';
import 'editor_screen.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key, required this.store});
  final ProjectStore store;

  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  List<Project>? _projects;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final list = await widget.store.list();
      if (mounted) setState(() => _projects = list);
    } catch (e) {
      if (mounted) setState(() => _error = 'Lecture impossible : $e');
    }
  }

  Future<void> _open(Project p) async {
    await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => EditorScreen(project: p, store: widget.store)));
    await _refresh();
  }

  Future<String?> _askName(String initial) async {
    final r = await askValues(context, 'Nom du projet', {'Nom': initial}, numeric: false);
    final name = r?.first.trim();
    return name == null || name.isEmpty ? null : name;
  }

  Future<void> _action(String action, Project p) async {
    if (action == 'rename') {
      final name = await _askName(p.name);
      if (name == null) return;
      p.name = name;
      await widget.store.save(p);
    } else if (action == 'duplicate') {
      await widget.store.duplicate(p);
    } else if (action == 'delete') {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text('Supprimer « ${p.name} » ?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Supprimer')),
          ],
        ),
      );
      if (ok != true) return;
      await widget.store.delete(p.id);
    }
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final list = _projects;
    return Scaffold(
      appBar: AppBar(title: const Text('ARCHIZEPH PRO')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Nouveau projet'),
        onPressed: () async {
          final name = await _askName('Ma maison');
          if (name == null) return;
          await _open(await widget.store.create(name));
        },
      ),
      body: _error != null
          ? Center(child: Text(_error!))
          : list == null
              ? const Center(child: CircularProgressIndicator())
              : list.isEmpty
                  ? const Center(child: Text('Aucun projet. Touchez « Nouveau projet ».'))
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 88),
                      children: [
                        for (final p in list)
                          ListTile(
                            leading: const Icon(Icons.home_work_outlined),
                            title: Text(p.name),
                            subtitle: Text('${p.levels.first.walls.length} murs'),
                            onTap: () => _open(p),
                            trailing: PopupMenuButton<String>(
                              onSelected: (a) => _action(a, p),
                              itemBuilder: (_) => const [
                                PopupMenuItem(value: 'rename', child: Text('Renommer')),
                                PopupMenuItem(value: 'duplicate', child: Text('Dupliquer')),
                                PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                              ],
                            ),
                          ),
                      ],
                    ),
    );
  }
}
