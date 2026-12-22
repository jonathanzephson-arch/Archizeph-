// Panneau de propriétés du mur sélectionné.
import 'package:flutter/material.dart';

import '../core/editing.dart';
import '../core/model.dart';
import '../state/editor_controller.dart';
import 'dialogs.dart';
import 'plan_painter.dart';

const Map<String, String> kMaterials = {
  'peinture': 'Peinture',
  'enduit': 'Enduit',
  'beton': 'Béton',
  'brique': 'Brique',
  'pierre': 'Pierre',
  'bois': 'Bois',
  'marbre': 'Marbre',
};

class PropertyPanel extends StatelessWidget {
  const PropertyPanel({super.key, required this.c, required this.wall});
  final EditorController c;
  final Wall wall;

  Future<void> _edit(BuildContext context, String label, double value,
      bool Function(double v) change) async {
    final r = await askValues(context, label, {label: value.toStringAsFixed(2)});
    if (r == null) return;
    final v = parseNumber(r.first);
    if (v != null && v.isFinite) c.apply(() => change(v));
  }

  Widget _chip(String text, VoidCallback onPressed) =>
      ActionChip(label: Text(text), onPressed: onPressed);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _chip('Longueur ${metres(wall.length)}', () => _edit(context, 'Longueur (m)', wall.length, (v) => setLength(c.level, wall, v))),
          _chip('Angle ${wall.angleDegrees.toStringAsFixed(1)}°', () => _edit(context, 'Angle (degrés)', wall.angleDegrees, (v) => setAngle(c.level, wall, v))),
          _chip('Épaisseur ${metres(wall.thickness)}', () => _edit(context, 'Épaisseur (m)', wall.thickness, (v) {
                if (v < 0.03 || v > 1) return false;
                wall.thickness = v;
                return true;
              })),
          _chip('Hauteur ${metres(wall.height)}', () => _edit(context, 'Hauteur (m)', wall.height, (v) {
                if (v < 0.2 || v > 20) return false;
                wall.height = v;
                return true;
              })),
          PopupMenuButton<String>(
            onSelected: (m) => c.apply(() {
              wall.material = m;
              return true;
            }),
            itemBuilder: (_) => [
              for (final m in kMaterials.entries)
                PopupMenuItem(value: m.key, child: Text(m.value)),
            ],
            child: Chip(label: Text('Matériau : ${kMaterials[wall.material] ?? wall.material}')),
          ),
          FilterChip(
            label: const Text('Porteur'),
            selected: wall.structural,
            onSelected: (v) => c.apply(() {
              wall.structural = v;
              return true;
            }),
          ),
          IconButton(
            tooltip: 'Dupliquer',
            icon: const Icon(Icons.copy),
            onPressed: () => c.apply(() {
              c.selectedId = duplicateWall(c.project, c.level, wall).id;
              return true;
            }),
          ),
          IconButton(
            tooltip: 'Supprimer',
            icon: const Icon(Icons.delete_outline),
            onPressed: () => c.apply(() {
              deleteWall(c.level, wall.id);
              return true;
            }),
          ),
        ],
      ),
    );
  }
}
