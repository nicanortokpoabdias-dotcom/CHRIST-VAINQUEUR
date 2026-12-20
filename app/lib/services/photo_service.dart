import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import 'storage_service.dart';

/// Photos du chantier et des responsables : choix (appareil photo ou galerie),
/// réduction par le téléphone (pour que le site reste rapide), envoi dans
/// Firebase Storage.
class PhotoService {
  PhotoService._();
  static final PhotoService instance = PhotoService._();

  static const String chantierFolder = 'chantier';
  static const String departmentsFolder = 'departements';

  final ImagePicker _picker = ImagePicker();

  /// Propose « Prendre une photo » ou « Choisir dans la galerie », puis renvoie
  /// la photo réduite à [maxSide] pixels (côté le plus long) ; null si
  /// l'utilisateur annule.
  Future<File?> pick(BuildContext context, {int maxSide = 1600, int quality = 82}) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Prendre une photo'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choisir dans la galerie'),
              onTap: () => Navigator.of(sheetContext).pop(ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return null;
    final picked = await _picker.pickImage(
      source: source,
      maxWidth: maxSide.toDouble(),
      maxHeight: maxSide.toDouble(),
      imageQuality: quality,
    );
    return picked == null ? null : File(picked.path);
  }

  /// Envoie [file] dans le dossier [folder] et renvoie son adresse publique.
  Future<String> upload(File file, String folder, {void Function(double progress)? onProgress}) {
    return StorageService.instance.uploadFile(file, folder, onProgress: onProgress);
  }

  /// Supprime une ancienne photo, au mieux : seules les photos de nos dossiers
  /// (chantier, départements) sont concernées, et une erreur est ignorée
  /// (la photo reste simplement dans le stockage).
  Future<void> deleteIfOurs(String url) async {
    if (url.isEmpty) return;
    try {
      final ref = FirebaseStorage.instance.refFromURL(url);
      final path = ref.fullPath;
      if (path.startsWith('$chantierFolder/') || path.startsWith('$departmentsFolder/')) {
        await ref.delete();
      }
    } catch (error) {
      debugPrint('Ancienne photo non supprimée : $error');
    }
  }
}
