import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show MaxLengthEnforcement;
import 'package:intl/intl.dart';

/// Champ texte standard des formulaires d'administration.
class AdminTextField extends StatelessWidget {
  const AdminTextField({
    super.key,
    required this.controller,
    required this.label,
    this.maxLines = 1,
    this.keyboardType,
    this.helperText,
    this.suffixIcon,
    this.enabled = true,
    this.maxLength,
    this.textCapitalization = TextCapitalization.none,
  });

  final TextEditingController controller;
  final String label;
  final int maxLines;
  final TextInputType? keyboardType;
  final String? helperText;
  final Widget? suffixIcon;
  final bool enabled;

  /// Nombre maximum de caractères (le compteur n'est pas affiché).
  final int? maxLength;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: controller,
        maxLines: maxLines,
        enabled: enabled,
        maxLength: maxLength,
        maxLengthEnforcement: MaxLengthEnforcement.enforced,
        textCapitalization: textCapitalization,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          helperText: helperText,
          helperMaxLines: 4,
          suffixIcon: suffixIcon,
          counterText: '',
        ),
      ),
    );
  }
}

/// Liste déroulante à choix unique (valeur → libellé affiché).
class AdminChoiceField extends StatelessWidget {
  const AdminChoiceField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
    this.emptyLabel = 'Non précisé',
  });

  final String label;
  final String value;
  final Map<String, String> options;
  final ValueChanged<String> onChanged;

  /// Libellé de l'entrée « aucune valeur » ; null = pas d'entrée vide.
  final String? emptyLabel;

  @override
  Widget build(BuildContext context) {
    final items = <String, String>{'': ?emptyLabel, ...options};
    // Une valeur reçue d'ailleurs (SMS, ancienne fiche) reste affichable.
    if (value.isNotEmpty && !items.containsKey(value)) items[value] = value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: InputDecorator(
        decoration: InputDecoration(labelText: label),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            isExpanded: true,
            isDense: true,
            value: items.containsKey(value) ? value : null,
            hint: const Text('Choisir'),
            items: [
              for (final entry in items.entries)
                DropdownMenuItem(value: entry.key, child: Text(entry.value, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => onChanged(v ?? ''),
          ),
        ),
      ),
    );
  }
}

/// Sélecteur date + heure, affiché comme un champ cliquable.
class AdminDateTimeField extends StatelessWidget {
  const AdminDateTimeField({super.key, required this.value, required this.onChanged, this.label = 'Date'});

  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final String label;

  Future<void> _pick(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: value,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null) return;
    if (!context.mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(value),
    );
    if (time == null) return;
    onChanged(DateTime(date.year, date.month, date.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) {
    final formatted = DateFormat('EEEE d MMMM y, HH:mm', 'fr_FR').format(value);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => _pick(context),
        child: InputDecorator(
          decoration: InputDecoration(labelText: label),
          child: Row(
            children: [
              Expanded(child: Text(formatted)),
              const Icon(Icons.calendar_today_outlined, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ligne de sélection de fichier (image ou audio), avec aperçu du nom choisi
/// et barre de progression pendant l'envoi.
class AdminFilePickerField extends StatelessWidget {
  const AdminFilePickerField({
    super.key,
    required this.label,
    required this.fileName,
    required this.onPick,
    this.uploadProgress,
  });

  final String label;
  final String? fileName;
  final VoidCallback onPick;
  final double? uploadProgress;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          OutlinedButton.icon(
            onPressed: onPick,
            icon: const Icon(Icons.upload_file_outlined),
            label: Text(fileName ?? label),
          ),
          if (uploadProgress != null) ...[
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: uploadProgress == 0 ? null : uploadProgress),
            ),
          ],
        ],
      ),
    );
  }
}
