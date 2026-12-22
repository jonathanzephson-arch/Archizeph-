// Boîtes de saisie (texte et nombres).
import 'package:flutter/material.dart';

double? parseNumber(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

/// Demande une ou plusieurs valeurs ; retourne null si annulé.
Future<List<String>?> askValues(
  BuildContext context,
  String title,
  Map<String, String> fields, {
  bool numeric = true,
}) {
  final values = fields.values.toList();
  return showDialog<List<String>>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < values.length; i++)
              TextFormField(
                initialValue: values[i],
                autofocus: i == 0,
                keyboardType: numeric
                    ? const TextInputType.numberWithOptions(decimal: true, signed: true)
                    : TextInputType.text,
                decoration: InputDecoration(labelText: fields.keys.elementAt(i)),
                onChanged: (v) => values[i] = v,
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
        FilledButton(onPressed: () => Navigator.pop(context, values), child: const Text('Valider')),
      ],
    ),
  );
}
