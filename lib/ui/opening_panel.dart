// Panneaux de propriétés des portes, fenêtres et pièces.
import 'package:flutter/material.dart';

import '../core/editing.dart';
import '../core/model.dart';
import '../core/rooms.dart';
import '../state/editor_controller.dart';
import 'dialogs.dart';
import 'plan_painter.dart';

class OpeningPanel extends StatelessWidget {
  const OpeningPanel({super.key, required this.c, required this.wall, required this.opening});
  final EditorController c;
  final Wall wall;
  final Opening opening;

  Widget _value(BuildContext context, String label, double value, void Function(double v) set,
          {double min = 0.1, double max = 100}) =>
      ActionChip(
        label: Text('$label ${metres(value)}'),
        onPressed: () async {
          final r = await askValues(context, '$label (m)', {'$label (m)': value.toStringAsFixed(2)});
          final v = r == null ? null : parseNumber(r.first);
          if (v == null || v < min || v > max) return;
          c.apply(() {
            set(v);
            return openingFits(wall, opening.offset, opening.width, ignore: opening.id);
          });
        },
      );

  Widget _flip(String label, VoidCallback change) => ActionChip(
        label: Text(label),
        onPressed: () => c.apply(() {
          change();
          return true;
        }),
      );

  @override
  Widget build(BuildContext context) {
    final door = opening.type == OpeningType.door;
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text(door ? 'Porte' : 'Fenêtre'),
          _value(context, 'Largeur', opening.width, (v) => opening.width = v, min: 0.3, max: 6),
          _value(context, 'Hauteur', opening.height, (v) => opening.height = v, min: 0.3, max: 4),
          _value(context, 'Position', opening.offset, (v) => opening.offset = v),
          if (!door) _value(context, 'Allège', opening.sill, (v) => opening.sill = v, min: 0, max: 3),
          if (door) _flip('Changer les gonds', () => opening.hingeAtEnd = !opening.hingeAtEnd),
          if (door) _flip('Ouvrir de l\'autre côté', () => opening.swingOtherSide = !opening.swingOtherSide),
          IconButton(
            tooltip: 'Supprimer',
            icon: const Icon(Icons.delete_outline),
            onPressed: () {
              // Suppression volontaire : retirée avant le contrôle des pertes.
              c.apply(() {
                wall.openings.remove(opening);
                return true;
              });
              c.openingId = null;
            },
          ),
        ],
      ),
    );
  }
}

class RoomPanel extends StatelessWidget {
  const RoomPanel({super.key, required this.c, required this.room});
  final EditorController c;
  final Room room;

  @override
  Widget build(BuildContext context) {
    final area = room.area.toStringAsFixed(2).replaceAll('.', ',');
    return Padding(
      padding: const EdgeInsets.all(8),
      child: Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Text('${room.label?.name ?? 'Pièce'} : $area m²'),
          ActionChip(
            label: const Text('Renommer'),
            onPressed: () async {
              final r = await askValues(context, 'Nom de la pièce', {'Nom': room.label?.name ?? ''}, numeric: false);
              if (r != null) c.renameRoom(r.first.trim());
            },
          ),
        ],
      ),
    );
  }
}
