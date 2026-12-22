// Écran de l'éditeur 2D et gestes tactiles.
import 'package:flutter/material.dart';

import '../core/geometry.dart';
import '../core/snapping.dart';
import '../data/project_store.dart';
import '../core/model.dart';
import '../state/editor_controller.dart';
import 'dialogs.dart';
import 'opening_panel.dart';
import 'plan_painter.dart';
import 'property_panel.dart';

enum _Gesture { none, pan, move, draw }

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.project, required this.store});
  final Project project;
  final ProjectStore store;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> with WidgetsBindingObserver {
  late final EditorController c = EditorController(widget.project, widget.store);
  final PlanView view = PlanView();
  Offset _down = Offset.zero;
  Offset _lastFocal = Offset.zero;
  double _startScale = 60;
  _Gesture _gesture = _Gesture.none;

  double get _tolerance => 18 / view.scale;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (c.saveState != SaveState.saved) c.saveNow();
    c.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Sauvegarde dès que l'application passe en arrière-plan.
    if (state != AppLifecycleState.resumed && c.saveState != SaveState.saved) {
      c.saveNow();
    }
  }

  void _onTap(Offset position) {
    final p = view.toWorld(position);
    if (c.tool == Tool.select) {
      c.selectAt(p, _tolerance);
    } else if (c.tool == Tool.door || c.tool == Tool.window) {
      c.placeOpening(p, _tolerance);
    } else {
      c.place(c.snap(p, _tolerance, from: c.anchor ?? c.measureFrom).point);
    }
  }

  void _onStart(ScaleStartDetails d) {
    _lastFocal = d.localFocalPoint;
    _startScale = view.scale;
    if (d.pointerCount > 1) {
      _gesture = _Gesture.pan;
    } else if (c.tool == Tool.select && c.beginDrag(view.toWorld(_down), _tolerance)) {
      _gesture = _Gesture.move;
    } else if (c.tool == Tool.wall) {
      _gesture = _Gesture.draw;
      c.anchor ??= c.snap(view.toWorld(_down), _tolerance).point;
    } else {
      _gesture = _Gesture.pan;
    }
  }

  void _onUpdate(ScaleUpdateDetails d) {
    if (d.pointerCount > 1 && _gesture != _Gesture.pan) {
      // Un second doigt annule le dessin ou le déplacement en cours.
      if (_gesture == _Gesture.move) c.endDrag(cancel: true);
      if (_gesture == _Gesture.draw) c.endChain();
      _gesture = _Gesture.pan;
      _startScale = view.scale / d.scale;
    }
    switch (_gesture) {
      case _Gesture.pan:
        setState(() {
          view.origin += d.localFocalPoint - _lastFocal;
          if (d.pointerCount > 1) view.zoomAt(d.localFocalPoint, _startScale * d.scale);
        });
      case _Gesture.move:
        c.updateDrag(view.toWorld(d.localFocalPoint), _tolerance);
      case _Gesture.draw:
        c.hover(view.toWorld(d.localFocalPoint), _tolerance);
      case _Gesture.none:
        break;
    }
    _lastFocal = d.localFocalPoint;
  }

  void _onEnd(ScaleEndDetails d) {
    if (_gesture == _Gesture.move) c.endDrag();
    final target = c.cursor;
    if (_gesture == _Gesture.draw && target != null) c.place(target);
    _gesture = _Gesture.none;
  }

  Future<void> _enterNumbers() async {
    final anchor = c.anchor;
    if (anchor == null) {
      final r = await askValues(context, 'Point de départ', {'X (m)': '0', 'Y (m)': '0'});
      if (r == null) return;
      final x = parseNumber(r[0]);
      final y = parseNumber(r[1]);
      if (x != null && y != null) c.place(Vec2(x, y));
    } else {
      final r = await askValues(context, 'Mur depuis le dernier point', {'Longueur (m)': '3', 'Angle (degrés)': '0'});
      if (r == null) return;
      final length = parseNumber(r[0]);
      final angle = parseNumber(r[1]);
      if (length != null && angle != null) c.placeByLength(length, angle);
    }
  }

  Widget _toolButton(Tool t, IconData icon, String label) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: ChoiceChip(
          avatar: Icon(icon, size: 18),
          label: Text(label),
          selected: c.tool == t,
          showCheckmark: false,
          onSelected: (_) => c.setTool(t),
        ),
      );

  Widget _snapToggle(String label, bool value, SnapSettings Function(bool) make) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: FilterChip(label: Text(label), selected: value, onSelected: (v) => c.setSnapSettings(make(v))),
      );

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) {
        final s = c.snapSettings;
        final wall = c.selected;
        final opening = c.opening;
        final room = c.room;
        return Scaffold(
          appBar: AppBar(
            title: Text(c.project.name, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(tooltip: 'Annuler', icon: const Icon(Icons.undo), onPressed: c.canUndo ? c.undo : null),
              IconButton(tooltip: 'Rétablir', icon: const Icon(Icons.redo), onPressed: c.canRedo ? c.redo : null),
              IconButton(
                tooltip: 'Sauvegarder',
                icon: Icon(c.saveState == SaveState.saved
                    ? Icons.cloud_done_outlined
                    : c.saveState == SaveState.pending
                        ? Icons.save
                        : Icons.error_outline),
                onPressed: c.saveNow,
              ),
            ],
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ClipRect(
                    child: Listener(
                      onPointerDown: (e) => _down = e.localPosition,
                      child: GestureDetector(
                        onTapUp: (d) => _onTap(d.localPosition),
                        onScaleStart: _onStart,
                        onScaleUpdate: _onUpdate,
                        onScaleEnd: _onEnd,
                        child: CustomPaint(size: Size.infinite, painter: PlanPainter(c, view)),
                      ),
                    ),
                  ),
                ),
                if (c.message.isNotEmpty) Text(c.message),
                if (wall != null && opening == null) PropertyPanel(c: c, wall: wall),
                if (wall != null && opening != null) OpeningPanel(c: c, wall: wall, opening: opening),
                if (room != null) RoomPanel(c: c, room: room),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(children: [
                    _toolButton(Tool.select, Icons.near_me_outlined, 'Sélection'),
                    _toolButton(Tool.wall, Icons.polyline_outlined, 'Mur'),
                    _toolButton(Tool.door, Icons.door_front_door_outlined, 'Porte'),
                    _toolButton(Tool.window, Icons.window_outlined, 'Fenêtre'),
                    _toolButton(Tool.measure, Icons.straighten, 'Mesure'),
                    if (c.tool == Tool.wall) ...[
                      ActionChip(label: const Text('Saisir'), onPressed: _enterNumbers),
                      const SizedBox(width: 8),
                      if (c.anchor != null) ActionChip(label: const Text('Terminer'), onPressed: c.endChain),
                    ],
                  ]),
                ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(children: [
                    _snapToggle('Grille', s.grid, (v) => SnapSettings(grid: v, objects: s.objects, angles: s.angles)),
                    _snapToggle('Accrochage', s.objects, (v) => SnapSettings(grid: s.grid, objects: v, angles: s.angles)),
                    _snapToggle('Angles 15°', s.angles, (v) => SnapSettings(grid: s.grid, objects: s.objects, angles: v)),
                    PopupMenuButton<double>(
                      onSelected: c.setGridStep,
                      itemBuilder: (_) => [
                        for (final g in const [0.05, 0.1, 0.25, 0.5, 1.0])
                          PopupMenuItem(value: g, child: Text(metres(g))),
                      ],
                      child: Chip(label: Text('Pas ${metres(c.project.gridStep)}')),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      label: Text('Nouveaux murs ${metres(c.thickness)}'),
                      onPressed: () async {
                        final r = await askValues(context, 'Épaisseur (m)', {'Épaisseur (m)': c.thickness.toStringAsFixed(2)});
                        final v = r == null ? null : parseNumber(r.first);
                        if (v != null && v >= 0.03 && v <= 1) setState(() => c.thickness = v);
                      },
                    ),
                  ]),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
