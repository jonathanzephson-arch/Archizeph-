// État de l'éditeur : outil, sélection, annulation, sauvegarde automatique.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../core/editing.dart';
import '../core/geometry.dart';
import '../core/model.dart';
import '../core/rooms.dart';
import '../core/snapping.dart';
import '../data/project_store.dart';

enum Tool { select, wall, door, window, measure }

enum SaveState { saved, pending, failed }

class EditorController extends ChangeNotifier {
  EditorController(this.project, this.store);

  Project project;
  final ProjectStore store;

  Tool tool = Tool.wall;
  int? selectedId;
  int? openingId;
  RoomLabel? roomLabel;
  Vec2? roomPoint;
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
  Opening? get opening {
    final w = selected;
    if (w == null) return null;
    for (final o in w.openings) {
      if (o.id == openingId) return o;
    }
    return null;
  }

  List<Room> get rooms => findRooms(level);

  /// Pièce sélectionnée, ou null.
  Room? get room {
    final p = roomPoint;
    if (p == null) return null;
    for (final r in rooms) {
      if (r.contains(p)) return r;
    }
    return null;
  }

  void clearSelection() {
    selectedId = null;
    openingId = null;
    roomPoint = null;
    roomLabel = null;
  }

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
    if (!change()) {
      _restore(before);
      notifyListeners();
      return false;
    }
    final openings = openingCount(level);
    normalize(project, level);
    if (openingCount(level) < openings) {
      _restore(before);
      message = 'Impossible : une porte ou une fenêtre serait perdue.';
      notifyListeners();
      return false;
    }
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
    clearSelection();
    _changed();
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_snapshot());
    _restore(_redo.removeLast());
    anchor = null;
    clearSelection();
    _changed();
  }

  void setTool(Tool t) {
    tool = t;
    anchor = null;
    cursor = null;
    measureFrom = null;
    measureTo = null;
    clearSelection();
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

  Opening? _openingAt(Wall w, Vec2 p) {
    final along = projectOnSegment(p, w.start, w.end) * w.length;
    for (final o in w.openings) {
      if ((o.offset - along).abs() <= o.width / 2) return o;
    }
    return null;
  }

  void selectAt(Vec2 p, double tolerance) {
    clearSelection();
    message = '';
    final w = hitWall(p, tolerance);
    if (w != null) {
      selectedId = w.id;
      openingId = _openingAt(w, p)?.id;
    } else {
      for (final r in rooms) {
        if (r.contains(p)) {
          roomPoint = p;
          roomLabel = r.label;
        }
      }
    }
    notifyListeners();
  }

  /// Pose une porte ou une fenêtre sur le mur touché.
  void placeOpening(Vec2 p, double tolerance) {
    final w = hitWall(p, tolerance);
    if (w == null) {
      message = 'Touchez un mur.';
      notifyListeners();
      return;
    }
    final type = tool == Tool.door ? OpeningType.door : OpeningType.window;
    final at = projectOnSegment(p, w.start, w.end) * w.length;
    if (!apply(() => addOpening(project, level.wallById(w.id)!, type, at) != null)) {
      message = 'Pas assez de place sur ce mur.';
      notifyListeners();
    }
  }

  void renameRoom(String name) {
    final r = room;
    if (r == null) return;
    final point = roomPoint!;
    apply(() {
      level.labels.removeWhere((l) => r.contains(l.point));
      if (name.isNotEmpty) level.labels.add(RoomLabel(point: point, name: name));
      return true;
    });
  }

  /// Commence le déplacement d'une extrémité ou du mur sélectionné.
  bool beginDrag(Vec2 p, double tolerance) {
    final w = selected;
    if (w == null) return false;
    final o = opening;
    if (o != null) {
      if (closestOnSegment(p, w.start, w.end).distanceTo(p) > tolerance + w.thickness / 2) {
        return false;
      }
      _dragNode = null;
    } else if (w.start.distanceTo(p) <= tolerance) {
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
    final o = opening;
    if (o != null) {
      var at = projectOnSegment(p, w.start, w.end) * w.length;
      if (snapSettings.grid) at = (at / 0.05).round() * 0.05;
      at = math.max(o.width / 2, math.min(w.length - o.width / 2, at));
      if (openingFits(w, at, o.width, ignore: o.id)) o.offset = at;
    } else if (node != null) {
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
    final openings = openingCount(level);
    normalize(project, level);
    if (openingCount(level) < openings) {
      _restore(before);
      message = 'Impossible : une porte ou une fenêtre serait perdue.';
      notifyListeners();
      return;
    }
    if (selected == null) selectedId = null;
    if (_snapshot() != before) {
      _remember(before);
      _changed();
    } else {
      notifyListeners();
    }
  }
}
