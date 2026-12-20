import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/contact_info.dart';
import '../models/department.dart';
import '../services/firestore_service.dart';
import '../services/photo_service.dart';
import '../theme/app_theme.dart';
import 'departments_admin_screen.dart' show departmentIcon;
import 'widgets/admin_field.dart';
import 'widgets/admin_photo_field.dart';

/// Adresse publique du site (pour copier le lien d'un département).
const String siteAddress = 'https://christvainqueur.org/';

class _LeaderDraft {
  _LeaderDraft(Leader leader)
      : nom = TextEditingController(text: leader.nom),
        role = TextEditingController(text: leader.role),
        contact = TextEditingController(text: leader.contact),
        whatsapp = leader.whatsapp,
        photoUrl = leader.photo;

  _LeaderDraft.blank() : this(const Leader(nom: ''));

  final TextEditingController nom;
  final TextEditingController role;
  final TextEditingController contact;
  bool whatsapp;

  /// Photo déjà publiée (vidée si on la retire).
  String photoUrl;

  /// Photo choisie sur le téléphone, pas encore envoyée.
  File? file;

  void dispose() {
    nom.dispose();
    role.dispose();
    contact.dispose();
  }

  Leader toLeader({String? photo}) => Leader(
        nom: nom.text.trim(),
        role: role.text.trim(),
        contact: contact.text.trim(),
        whatsapp: whatsapp,
        photo: photo ?? photoUrl,
      );
}

class _SlotDraft {
  _SlotDraft(AgendaSlot slot)
      : type = slot.type,
        jour = slot.jour,
        heure = slot.heure,
        frequence = TextEditingController(text: slot.frequence),
        lieu = TextEditingController(text: slot.lieu);

  String type;
  String jour;
  String heure;
  final TextEditingController frequence;
  final TextEditingController lieu;

  void dispose() {
    frequence.dispose();
    lieu.dispose();
  }

  AgendaSlot toSlot() => AgendaSlot(
        type: type,
        jour: jour,
        heure: heure,
        frequence: frequence.text.trim(),
        lieu: lieu.text.trim(),
      );
}

/// Fiche d'un département : rôle, responsables (nom, fonction, téléphone ou
/// WhatsApp, photo) et horaires des réunions et répétitions.
class DepartmentEditScreen extends StatefulWidget {
  const DepartmentEditScreen({super.key, required this.department});

  final Department department;

  @override
  State<DepartmentEditScreen> createState() => _DepartmentEditScreenState();
}

class _DepartmentEditScreenState extends State<DepartmentEditScreen> {
  late final _mission = TextEditingController(text: widget.department.mission);
  late final List<_LeaderDraft> _leaders = [for (final l in widget.department.leaders) _LeaderDraft(l)];
  late final List<_SlotDraft> _slots = [for (final s in widget.department.agenda) _SlotDraft(s)];
  bool _saving = false;
  String? _status;

  String get _defaultSlotType => const ['francais', 'fon'].contains(widget.department.code) ? 'Répétition' : 'Réunion';

  @override
  void dispose() {
    _mission.dispose();
    for (final d in _leaders) {
      d.dispose();
    }
    for (final d in _slots) {
      d.dispose();
    }
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Department _build({List<String>? photos}) {
    return Department(
      code: widget.department.code,
      mission: _mission.text.trim(),
      leaders: [
        for (var i = 0; i < _leaders.length; i++) _leaders[i].toLeader(photo: photos?[i]),
      ],
      agenda: [for (final s in _slots) s.toSlot()],
    );
  }

  Future<void> _pickPhoto(_LeaderDraft draft) async {
    try {
      final file = await PhotoService.instance.pick(context, maxSide: 700, quality: 85);
      if (file != null && mounted) setState(() => draft.file = file);
    } catch (e) {
      if (mounted) _snack('Impossible de récupérer la photo : $e');
    }
  }

  Future<void> _pickTime(_SlotDraft draft) async {
    final parts = draft.heure.split(':');
    final initial = parts.length == 2
        ? TimeOfDay(hour: int.tryParse(parts[0]) ?? 18, minute: int.tryParse(parts[1]) ?? 0)
        : const TimeOfDay(hour: 18, minute: 0);
    final picked = await showTimePicker(
      context: context,
      initialTime: initial,
      helpText: 'Heure au Bénin',
      builder: (context, child) =>
          MediaQuery(data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true), child: child!),
    );
    if (picked == null) return;
    setState(() => draft.heure = '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}');
  }

  Future<void> _save() async {
    // 1) Contrôle de la fiche avant d'envoyer la moindre photo.
    final check = _build().validate();
    if (check != null) return _snack(check);

    setState(() {
      _saving = true;
      _status = null;
    });
    final uploaded = <String>[];
    try {
      // 2) Envoi des nouvelles photos, une par une.
      final photos = <String>[];
      for (var i = 0; i < _leaders.length; i++) {
        final draft = _leaders[i];
        if (draft.file != null) {
          if (mounted) setState(() => _status = 'Envoi de la photo de ${draft.nom.text.trim()}…');
          final url = await PhotoService.instance.upload(draft.file!, PhotoService.departmentsFolder);
          uploaded.add(url);
          photos.add(url);
        } else {
          photos.add(draft.photoUrl);
        }
      }
      if (mounted) setState(() => _status = 'Enregistrement de la fiche…');
      final department = _build(photos: photos);
      await FirestoreService.instance.saveDepartment(department);

      // 3) Photos remplacées ou retirées : suppression de l'ancien fichier.
      final kept = photos.toSet();
      for (final old in widget.department.leaders.map((l) => l.photo)) {
        if (old.isNotEmpty && !kept.contains(old)) await PhotoService.instance.deleteIfOurs(old);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      for (final url in uploaded) {
        await PhotoService.instance.deleteIfOurs(url);
      }
      if (!mounted) return;
      setState(() {
        _saving = false;
        _status = null;
      });
      _snack('Enregistrement impossible : $e');
    }
  }

  Future<void> _copyLink() async {
    await Clipboard.setData(ClipboardData(text: '$siteAddress#servir-${widget.department.code}'));
    if (mounted) _snack('Lien copié : collez-le dans WhatsApp ou Facebook pour inviter à rejoindre cette équipe.');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final department = widget.department;
    return Scaffold(
      appBar: AppBar(title: Text(department.name)),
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
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                          child: Icon(departmentIcon(department.code), color: AppColors.primary),
                        ),
                        const SizedBox(width: 12),
                        Expanded(child: Text('Rôle du département', style: theme.textTheme.titleMedium)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    AdminTextField(
                      controller: _mission,
                      label: 'Rôle affiché sur le site *',
                      maxLines: 4,
                      maxLength: Department.maxMission,
                      textCapitalization: TextCapitalization.sentences,
                    ),
                    OutlinedButton.icon(
                      onPressed: _copyLink,
                      icon: const Icon(Icons.link_rounded),
                      label: const Text('Copier le lien de ce département'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Responsables (${_leaders.length})', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text(
              'Le nom, la fonction, la photo et le numéro seront visibles sur le site. '
              'Utilisez les informations que les responsables vous autorisent à publier.',
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _leaders.length; i++) _leaderCard(i),
            OutlinedButton.icon(
              onPressed: _leaders.length >= maxLeaders ? null : () => setState(() => _leaders.add(_LeaderDraft.blank())),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: Text(_leaders.length >= maxLeaders ? 'Maximum atteint ($maxLeaders)' : 'Ajouter un responsable'),
            ),
            const SizedBox(height: 20),
            Text('Réunions et répétitions (${_slots.length})', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            const Text('Un horaire par jour ou par activité. Les heures sont celles du Bénin.'),
            const SizedBox(height: 8),
            for (var i = 0; i < _slots.length; i++) _slotCard(i),
            OutlinedButton.icon(
              onPressed: _slots.length >= maxSlots
                  ? null
                  : () => setState(() => _slots.add(_SlotDraft(AgendaSlot(type: _defaultSlotType, jour: '')))),
              icon: const Icon(Icons.more_time_rounded),
              label: Text(_slots.length >= maxSlots ? 'Maximum atteint ($maxSlots)' : 'Ajouter un horaire'),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text(_saving ? (_status ?? 'Enregistrement…') : 'Enregistrer la fiche'),
              ),
            ),
            if (_saving) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
          ],
        ),
      ),
    );
  }

  Widget _leaderCard(int index) {
    final draft = _leaders[index];
    final theme = Theme.of(context);
    final isPhone = draft.contact.text.trim().isNotEmpty && !ContactInfo(draft.contact.text).isEmail;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Responsable ${index + 1}', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
                IconButton(
                  tooltip: 'Retirer ce responsable',
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () => setState(() => _leaders.removeAt(index).dispose()),
                ),
              ],
            ),
            AdminPhotoField(
              label: 'Photo',
              url: draft.photoUrl,
              file: draft.file,
              round: true,
              size: 84,
              onPick: () => _pickPhoto(draft),
              onRemove: () => setState(() {
                draft.file = null;
                draft.photoUrl = '';
              }),
            ),
            AdminTextField(controller: draft.nom, label: 'Nom et prénom *', maxLength: Leader.maxNom, textCapitalization: TextCapitalization.words),
            AdminTextField(controller: draft.role, label: 'Fonction *', maxLength: Leader.maxRole, textCapitalization: TextCapitalization.sentences),
            AdminTextField(
              controller: draft.contact,
              label: 'Téléphone (WhatsApp de préférence)',
              keyboardType: TextInputType.phone,
              maxLength: Leader.maxContact,
              helperText: 'Ex. 01 97 12 34 56. Une adresse e-mail est aussi acceptée.',
              suffixIcon: IconButton(
                tooltip: 'Actualiser',
                icon: const Icon(Icons.check_rounded),
                onPressed: () => setState(() {}),
              ),
            ),
            if (isPhone)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Ce numéro est sur WhatsApp'),
                subtitle: const Text('Le site affichera un bouton « WhatsApp » en plus de l’appel.'),
                value: draft.whatsapp,
                onChanged: (v) => setState(() => draft.whatsapp = v),
              ),
          ],
        ),
      ),
    );
  }

  Widget _slotCard(int index) {
    final draft = _slots[index];
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text('Horaire ${index + 1}', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800))),
                IconButton(
                  tooltip: 'Retirer cet horaire',
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: () => setState(() => _slots.removeAt(index).dispose()),
                ),
              ],
            ),
            AdminChoiceField(
              label: 'Activité',
              value: draft.type,
              options: {for (final type in slotTypes) type: type},
              emptyLabel: null,
              onChanged: (v) => setState(() => draft.type = v),
            ),
            AdminChoiceField(
              label: 'Jour *',
              value: draft.jour,
              options: {for (final day in weekDays) day: day},
              emptyLabel: 'Choisir un jour',
              onChanged: (v) => setState(() => draft.jour = v),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () => _pickTime(draft),
                child: InputDecorator(
                  decoration: const InputDecoration(labelText: 'Heure au Bénin (facultatif)'),
                  child: Row(
                    children: [
                      Expanded(child: Text(draft.heure.isEmpty ? 'Choisir une heure' : draft.heure.replaceFirst(':', ' h '))),
                      if (draft.heure.isNotEmpty)
                        GestureDetector(
                          onTap: () => setState(() => draft.heure = ''),
                          child: const Icon(Icons.close_rounded, size: 18),
                        )
                      else
                        const Icon(Icons.schedule_outlined, size: 18),
                    ],
                  ),
                ),
              ),
            ),
            AdminTextField(
              controller: draft.frequence,
              label: 'Fréquence (facultatif)',
              maxLength: AgendaSlot.maxFrequence,
              helperText: 'Ex. Chaque semaine, Le premier samedi du mois',
            ),
            AdminTextField(
              controller: draft.lieu,
              label: 'Lieu (facultatif)',
              maxLength: AgendaSlot.maxLieu,
              helperText: 'Salle ou point de rencontre',
            ),
          ],
        ),
      ),
    );
  }
}
