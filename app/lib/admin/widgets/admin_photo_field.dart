import 'dart:io';

import 'package:flutter/material.dart';

import '../../theme/app_theme.dart';

/// Aperçu d'une photo (celle qui vient d'être choisie sur le téléphone, ou
/// celle déjà publiée) avec les boutons « Choisir / Changer » et « Retirer ».
class AdminPhotoField extends StatelessWidget {
  const AdminPhotoField({
    super.key,
    required this.label,
    required this.url,
    required this.file,
    required this.onPick,
    required this.onRemove,
    this.round = false,
    this.size = 96,
    this.progress,
  });

  final String label;

  /// Photo déjà publiée (vide s'il n'y en a pas).
  final String url;

  /// Photo choisie sur le téléphone, pas encore envoyée.
  final File? file;
  final VoidCallback onPick;
  final VoidCallback onRemove;
  final bool round;
  final double size;

  /// Avancement de l'envoi (0 à 1), ou null.
  final double? progress;

  bool get _hasPhoto => file != null || url.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shape = round ? BoxShape.circle : BoxShape.rectangle;
    final Widget image;
    if (file != null) {
      image = Image.file(file!, width: size, height: size, fit: BoxFit.cover);
    } else if (url.isNotEmpty) {
      image = Image.network(
        url,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => _placeholder(Icons.broken_image_outlined),
      );
    } else {
      image = _placeholder(round ? Icons.person_outline_rounded : Icons.photo_outlined);
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: size,
            height: size,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              shape: shape,
              borderRadius: round ? null : BorderRadius.circular(14),
              border: Border.all(color: theme.dividerColor),
            ),
            child: image,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: theme.textTheme.titleSmall),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    OutlinedButton.icon(
                      onPressed: progress == null ? onPick : null,
                      icon: const Icon(Icons.add_a_photo_outlined, size: 18),
                      label: Text(_hasPhoto ? 'Changer' : 'Ajouter'),
                    ),
                    if (_hasPhoto)
                      TextButton.icon(
                        onPressed: progress == null ? onRemove : null,
                        icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                        label: const Text('Retirer', style: TextStyle(color: Colors.red)),
                      ),
                  ],
                ),
                if (progress != null) ...[
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(value: progress == 0 ? null : progress),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _placeholder(IconData icon) => ColoredBox(
        color: AppColors.primary.withValues(alpha: 0.06),
        child: SizedBox(width: size, height: size, child: Icon(icon, color: AppColors.primary, size: size * 0.4)),
      );
}
