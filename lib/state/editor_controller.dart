// État de l'éditeur : outil, sélection, annulation, sauvegarde automatique.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/editing.dart';
import '../core/geometry.dart';
import '../core/model.dart';
import '../core/snapping.dart';
import '../data/project_store.dart';

enum Tool { select, wall, measure }

enum SaveState { saved, pending, failed }

class EditorController extends ChangeNotifier {
  EditorController(this.project, this.store);

  Project project;
  final ProjectStore store;

  Tool tool = Tool.wall;
  int? selectedId;
  Vec2? anchor;
  Vec2? cursor;
  SnapKind snapKind = SnapKind.none;
  Vec2? measureFrom;
  Vec2? measureTo;
  double thickness = 0.15;
  SnapSettings snapSettings = const SnapSettings();
  SaveState saveState = SaveState.saved;
  String message = '';

  final List<String> _undo = [];
  final List<String> _redo = [];
  Timer? _saveTimer;

  // Déplacement en cours.
  String? _dragStart;
  Vec2? _dragOrigin;
  Vec2? _dragNode;

  Level get level => project.levels.first;
  Wall? get selected => selectedId == null ? null : level.wallById(selectedId!);
  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;
  bool get dragging => _dragStart != null;

  String _snapshot() => jsonEncode(project.toJson());

  void _restore(String s) {
    project = Project.fromJson(jsonDecode(s) as Map<String, dynamic>);
    if (selected == null) selectedId = null;
  }

  void _remember(String before) {
    _undo.add(before);
    if (_undo.length > 100) _undo.removeAt(0);
    _redo.clear();
  }

  void _changed() {
    saveState = SaveState.pending;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 800), saveNow);
    notifyListeners();
  }

  Future<void> saveNow() async {
    _saveTimer?.cancel();
    try {
      await store.save(project);
      saveState = SaveState.saved;
    } catch (e) {
      saveState = SaveState.failed;
      message = 'Sauvegarde impossible : $e';
    }
    if (!_disposed) notifyListeners();
  }

  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    _saveTimer?.cancel();
    super.dispose();
  }

  /// Applique une modification annulable.
  bool apply(bool Function() change) {
    final before = _snapshot();
    if (!change()) return false;
    normalize(project, level);
    _remember(before);
    if (selected == null) selectedId = null;
    message = '';
    _changed();
    return true;
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(_snapshot());
    _restore(_undo.removeLast());
    anchor = null;
    _changed();
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_snapshot());
    _restore(_redo.removeLast());
    anchor = null;
    _changed();
  }

  void setTool(Tool t) {
    tool = t;
    anchor = null;
    cursor = null;
    measureFrom = null;
    measureTo = null;
    selectedId = null;
    message = '';
    notifyListeners();
  }

  void setGridStep(double step) {
    project.gridStep = step;
    _changed();
  }

  void setSnapSettings(SnapSettings s) {
    snapSettings = s;
    notifyListeners();
  }

  Snap snap(Vec2 raw, double tolerance, {Vec2? from, Set<int> ignore = const {}}) =>
      snapPoint(raw,
          level: level,
          gridStep: project.gridStep,
          tolerance: tolerance,
          from: from,
          settings: snapSettings,
          ignore: ignore);

  void hover(Vec2 raw, double tolerance) {
    final s = snap(raw, tolerance, from: anchor ?? measureFrom);
    cursor = s.point;
    snapKind = s.kind;
    notifyListeners();
  }

  /// Point validé dans l'outil Mur ou Mesure (toucher ou saisie).
  void place(Vec2 p) {
    if (tool == Tool.measure) {
      if (measureFrom == null || measureTo != null) {
        measureFrom = p;
        measureTo = null;
      } else {
        measureTo = p;
      }
      notifyListeners();
      return;
    }
    final a = anchor;
    if (a == null) {
      anchor = p;
    } else if (apply(() => addWall(project, level, a, p, thickness: thickness))) {
      anchor = p;
    } else {
      anchor = null;
    }
    cursor = null;
    notifyListeners();
  }

  void placeByLength(double length, double degrees) {
    final a = anchor;
    if (a == null || length <= 0) return;
    final r = degrees * math.pi / 180;
    place(a + Vec2(math.cos(r), math.sin(r)) * length);
  }

  void endChain() {
    anchor = null;
    cursor = null;
    notifyListeners();
  }

  /// Mur le plus proche du point, dans la tolérance.
  Wall? hitWall(Vec2 p, double tolerance) {
    Wall? best;
    var bestDistance = double.infinity;
    for (final w in level.walls) {
      final d = closestOnSegment(p, w.start, w.end).distanceTo(p);
      if (d <= tolerance + w.thickness / 2 && d < bestDistance) {
        best = w;
        bestDistance = d;
      }
    }
    return best;
  }

  void selectAt(Vec2 p, double tolerance) {
    selectedId = hitWall(p, tolerance)?.id;
    notifyListeners();
  }

  /// Commence le déplacement d'une extrémité ou du mur sélectionné.
  bool beginDrag(Vec2 p, double tolerance) {
    final w = selected;
    if (w == null) return false;
    if (w.start.distanceTo(p) <= tolerance) {
      _dragNode = w.start;
    } else if (w.end.distanceTo(p) <= tolerance) {
      _dragNode = w.end;
    } else if (closestOnSegment(p, w.start, w.end).distanceTo(p) <=
        tolerance + w.thickness / 2) {
      _dragNode = null;
    } else {
      return false;
    }
    _dragStart = _snapshot();
    _dragOrigin = p;
    return true;
  }

  void updateDrag(Vec2 p, double tolerance) {
    final before = _dragStart;
    if (before == null) return;
    _restore(before);
    final w = selected;
    if (w == null) return;
    final node = _dragNode;
    if (node != null) {
      final ignore = {w.id, for (final n in neighbours(level, w)) n.id};
      moveNodes(level, {node: snap(p, tolerance, ignore: ignore).point});
    } else {
      var delta = p - _dragOrigin!;
      if (snapSettings.grid) {
        final g = project.gridStep;
        delta = Vec2((delta.x / g).round() * g, (delta.y / g).round() * g);
      }
      moveWall(level, w, delta);
    }
    notifyListeners();
  }

  void endDrag({bool cancel = false}) {
    final before = _dragStart;
    _dragStart = null;
    if (before == null) return;
    if (cancel) {
      _restore(before);
      notifyListeners();
      return;
    }
    normalize(project, level);
    if (selected == null) selectedId = null;
    if (_snapshot() != before) {
      _remember(before);
      _changed();
    } else {
      notifyListeners();
    }
  }
}
