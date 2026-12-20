import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/chantier.dart';
import '../services/firestore_service.dart';
import '../services/photo_service.dart';
import 'widgets/admin_field.dart';
import 'widgets/admin_photo_field.dart';

/// Résultat renvoyé à la liste après l'écran de publication.
enum ChantierEditResult { saved, deleted }

/// Publication d'une nouvelle du chantier (ou modification d'une publication
/// existante) : étape, date, état, avancement, texte, besoins, soutien, photo.
class ChantierPostScreen extends StatefulWidget {
  const ChantierPostScreen({super.key, this.post, this.initialPhase = chantierOverviewId});

  /// La publication à modifier ; null pour en créer une.
  final ChantierPost? post;
  final String initialPhase;

  @override
  State<ChantierPostScreen> createState() => _ChantierPostScreenState();
}

class _ChantierPostScreenState extends State<ChantierPostScreen> {
  late final _titre = TextEditingController(text: widget.post?.titre ?? '');
  late final _bilan = TextEditingController(text: widget.post?.bilan ?? '');
  late final _besoins = TextEditingController(text: widget.post?.besoins ?? '');
  late final _soutien = TextEditingController(text: widget.post?.soutien ?? '');
  late final _legende = TextEditingController(text: widget.post?.legende ?? '');
  late final _taux = TextEditingController(text: widget.post?.taux?.toString() ?? '');
  late String _phase = widget.post?.phase ?? widget.initialPhase;
  late String _etat = widget.post?.etat ?? etatEnCours;
  late DateTime _jour = widget.post?.date ?? DateTime.now();

  /// Adresse de la photo déjà publiée (vidée si on la retire).
  late String _photoUrl = widget.post?.image ?? '';

  /// Photo choisie sur le téléphone, pas encore envoyée.
  File? _file;
  bool _saving = false;
  double? _progress;

  @override
  void initState() {
    super.initState();
    _applyEtat();
  }

  @override
  void dispose() {
    for (final controller in [_titre, _bilan, _besoins, _soutien, _legende, _taux]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  bool get _tauxEditable => _etat == etatEnCours || _etat == etatEnPause;

  /// Selon l'état : 100 % si l'étape est terminée, aucun pourcentage si elle est à venir.
  void _applyEtat() {
    if (_etat == etatTerminee) {
      _taux.text = '100';
    } else if (_etat == etatAVenir || _taux.text == '100') {
      _taux.text = '';
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _jour.isAfter(now) ? now : _jour,
      firstDate: DateTime(2020),
      lastDate: now,
      helpText: 'Date des nouvelles',
    );
    if (picked != null) setState(() => _jour = picked);
  }

  Future<void> _pickPhoto() async {
    try {
      final file = await PhotoService.instance.pick(context);
      if (file != null && mounted) setState(() => _file = file);
    } catch (e) {
      if (mounted) _snack('Impossible de récupérer la photo : $e');
    }
  }

  String _newId() =>
      '${DateTime.now().millisecondsSinceEpoch.toRadixString(36)}${math.Random().nextInt(1 << 30).toRadixString(36)}';

  Future<void> _save() async {
    final typed = int.tryParse(_taux.text.trim());
    if (_tauxEditable && _taux.text.trim().isNotEmpty && (typed == null || typed < 0 || typed > 99)) {
      return _snack('Le pourcentage doit être compris entre 0 et 99 (100 % s’affiche tout seul quand l’étape est terminée).');
    }
    final taux = ChantierPost.tauxFor(_etat, typed);
    final jour = DateFormat('yyyy-MM-dd').format(_jour);
    final hasPhoto = _file != null || _photoUrl.isNotEmpty;
    final error = ChantierPost.validate(
      jour: jour,
      phase: _phase,
      etat: _etat,
      taux: taux,
      titre: _titre.text,
      bilan: _bilan.text,
      besoins: _besoins.text,
      soutien: _soutien.text,
      legende: hasPhoto ? _legende.text : '',
    );
    if (error != null) return _snack(error);

    setState(() {
      _saving = true;
      _progress = null;
    });
    String? uploaded;
    try {
      var image = _photoUrl;
      if (_file != null) {
        setState(() => _progress = 0);
        image = uploaded = await PhotoService.instance.upload(
          _file!,
          PhotoService.chantierFolder,
          onProgress: (p) {
            if (mounted) setState(() => _progress = p);
          },
        );
      }
      final post = ChantierPost(
        id: widget.post?.id ?? _newId(),
        phase: _phase,
        jour: jour,
        etat: _etat,
        taux: taux,
        titre: _titre.text.trim(),
        bilan: _bilan.text.trim(),
        besoins: _besoins.text.trim(),
        soutien: _soutien.text.trim(),
        image: image,
        legende: image.isEmpty ? '' : _legende.text.trim(),
        ts: widget.post?.ts ?? DateTime.now().millisecondsSinceEpoch,
      );
      final previous = await FirestoreService.instance.saveChantierPost(post);
      // Ancienne photo remplacée ou retirée : on la supprime du stockage.
      final oldImage = previous?.image ?? '';
      if (oldImage.isNotEmpty && oldImage != image) await PhotoService.instance.deleteIfOurs(oldImage);
      if (mounted) Navigator.of(context).pop(ChantierEditResult.saved);
    } catch (e) {
      // Échec après l'envoi de la photo : on ne laisse pas de photo orpheline.
      if (uploaded != null) await PhotoService.instance.deleteIfOurs(uploaded);
      if (!mounted) return;
      setState(() {
        _saving = false;
        _progress = null;
      });
      _snack('Publication impossible : $e');
    }
  }

  Future<void> _delete() async {
    final post = widget.post;
    if (post == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Retirer cette publication ?'),
        content: Text('« ${post.titre} » disparaîtra du journal du chantier.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Retirer')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _saving = true);
    try {
      final removed = await FirestoreService.instance.deleteChantierPost(post.id);
      if (removed != null) await PhotoService.instance.deleteIfOurs(removed.image);
      if (mounted) Navigator.of(context).pop(ChantierEditResult.deleted);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack('Suppression impossible : $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final editing = widget.post != null;
    final hasPhoto = _file != null || _photoUrl.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: Text(editing ? 'Modifier la publication' : 'Publier une mise à jour')),
      body: AbsorbPointer(
        absorbing: _saving,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Étape et état', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    AdminChoiceField(
                      label: 'Étape du chantier *',
                      value: _phase,
                      options: {for (final phase in chantierPhases) phase.id: phase.label},
                      emptyLabel: null,
                      onChanged: (v) => setState(() => _phase = v),
                    ),
                    AdminChoiceField(
                      label: 'État de l’étape *',
                      value: _etat,
                      options: {for (final etat in chantierEtats) etat: etat},
                      emptyLabel: null,
                      onChanged: (v) => setState(() {
                        _etat = v;
                        _applyEtat();
                      }),
                    ),
                    AdminTextField(
                      controller: _taux,
                      label: 'Avancement en % (facultatif)',
                      keyboardType: TextInputType.number,
                      enabled: _tauxEditable,
                      helperText: switch (_etat) {
                        etatTerminee => 'Étape terminée : 100 % s’affiche automatiquement.',
                        etatAVenir => 'Étape à venir : pas de pourcentage.',
                        _ => 'De 0 à 99. Laissez vide si vous n’êtes pas sûr du chiffre.',
                      },
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _pickDate,
                      child: InputDecorator(
                        decoration: const InputDecoration(labelText: 'Date des nouvelles *'),
                        child: Row(
                          children: [
                            Expanded(child: Text(DateFormat('EEEE d MMMM y', 'fr_FR').format(_jour))),
                            const Icon(Icons.calendar_today_outlined, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Les nouvelles', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    AdminTextField(
                      controller: _titre,
                      label: 'Titre *',
                      maxLength: ChantierPost.maxTitre,
                      textCapitalization: TextCapitalization.sentences,
                      helperText: 'Que souhaitez-vous annoncer ?',
                    ),
                    AdminTextField(
                      controller: _bilan,
                      label: 'Travaux réalisés ou prochaine étape *',
                      maxLines: 5,
                      maxLength: ChantierPost.maxBilan,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    AdminTextField(
                      controller: _besoins,
                      label: 'Besoins actuels (facultatif)',
                      maxLines: 4,
                      maxLength: ChantierPost.maxBesoins,
                      textCapitalization: TextCapitalization.sentences,
                      helperText: 'Un besoin par ligne, du plus urgent au moins urgent. '
                          'Précisez les quantités si vous les connaissez (ex. « 200 sacs de ciment »).',
                    ),
                    AdminTextField(
                      controller: _soutien,
                      label: 'Modalités de soutien (facultatif)',
                      maxLines: 3,
                      maxLength: ChantierPost.maxSoutien,
                      textCapitalization: TextCapitalization.sentences,
                      helperText: 'Lieu de dépôt, horaires, consignes et contacts officiels.',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Photo du chantier', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 12),
                    AdminPhotoField(
                      label: hasPhoto ? 'Photo prête' : 'Aucune photo',
                      url: _photoUrl,
                      file: _file,
                      size: 110,
                      progress: _saving ? _progress : null,
                      onPick: _pickPhoto,
                      onRemove: () => setState(() {
                        _file = null;
                        _photoUrl = '';
                      }),
                    ),
                    if (hasPhoto)
                      AdminTextField(
                        controller: _legende,
                        label: 'Description de la photo (facultatif)',
                        maxLength: ChantierPost.maxLegende,
                        textCapitalization: TextCapitalization.sentences,
                      ),
                    const Text(
                      'La photo est réduite automatiquement pour que le site reste rapide. '
                      'Vérifiez que vous avez le droit de diffuser les personnes visibles sur la photo.',
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(_saving ? 'Publication…' : (editing ? 'Enregistrer les modifications' : 'Publier sur le site')),
              ),
            ),
            if (editing) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _saving ? null : _delete,
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                label: const Text('Retirer cette publication', style: TextStyle(color: Colors.red)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
