import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/church.dart';
import '../models/church_request.dart';
import '../services/firestore_service.dart';
import 'widgets/admin_field.dart';

/// Ajout d'une demande reçue autrement que par le site : le plus souvent un
/// SMS reçu sur l'un des deux numéros du Centre. L'application ne peut pas lire
/// les SMS d'un téléphone toute seule ; on copie le message, on le colle ici,
/// et les champs se remplissent automatiquement.
class AddRequestScreen extends StatefulWidget {
  const AddRequestScreen({super.key});

  @override
  State<AddRequestScreen> createState() => _AddRequestScreenState();
}

class _AddRequestScreenState extends State<AddRequestScreen> {
  static const _lieuOptions = ['Secteur souhaité', 'Lieu repéré', 'Lieu à mettre à disposition'];
  static const _typeOptions = ['Terrain', 'Maison', 'Salle', 'Autre', 'À préciser'];
  static const _sizeOptions = ['Moins de 30', '30 à 100', 'Plus de 100', 'À déterminer'];
  static const _supportOptions = ['Oui', 'Non', 'À discuter'];

  final _sms = TextEditingController();
  final _nom = TextEditingController();
  final _contact = TextEditingController();
  final _ville = TextEditingController();
  final _aide = TextEditingController();
  final _message = TextEditingController();
  final _position = TextEditingController();
  String _departement = '';
  String _lieu = '';
  String _type = '';
  String _capacite = '';
  String _soutien = '';
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [_sms, _nom, _contact, _ville, _aide, _message, _position]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _pasteAndAnalyze() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      _snack('Le presse-papiers est vide : copiez d’abord le SMS reçu (appui long sur le message → Copier).');
      return;
    }
    _sms.text = text;
    _analyze();
  }

  void _analyze() {
    final text = _sms.text.trim();
    if (text.isEmpty) {
      _snack('Collez d’abord le texte du SMS.');
      return;
    }
    final parsed = ChurchRequest.parseSms(text);
    final recognized = [parsed.nom, parsed.contact, parsed.ville, parsed.lieu].where((v) => v.isNotEmpty).length;
    setState(() {
      _nom.text = parsed.nom;
      _contact.text = parsed.contact;
      _ville.text = parsed.ville;
      _departement = beninDepartments[departmentCodeFromName(parsed.departement)] ?? '';
      _lieu = parsed.lieu;
      _type = parsed.typeLieu;
      _capacite = parsed.capacite;
      _soutien = parsed.soutien;
      _aide.text = parsed.aide;
      _message.text = parsed.message;
      _position.text = parsed.latitude == null ? '' : '${parsed.latitude}, ${parsed.longitude}';
    });
    _snack(
      recognized == 0
          ? 'Ce texte ne ressemble pas à une demande du site : remplissez les champs à la main.'
          : 'Champs remplis : vérifiez-les, puis enregistrez.',
    );
  }

  Future<void> _save() async {
    final nom = _nom.text.trim();
    final contact = _contact.text.trim();
    final ville = _ville.text.trim();
    if (nom.isEmpty || contact.isEmpty || ville.isEmpty) {
      _snack('Le nom, le contact et la localité sont obligatoires pour pouvoir recontacter la personne.');
      return;
    }
    double? latitude;
    double? longitude;
    if (_position.text.trim().isNotEmpty) {
      final coords = parseCoordinates(_position.text);
      if (coords == null) {
        _snack('Position non reconnue : collez des coordonnées (ex. 7.1816, 2.0696) ou un lien Google Maps complet.');
        return;
      }
      if (!isInBenin(coords.lat, coords.lon)) {
        _snack('Cette position n’est pas située au Bénin.');
        return;
      }
      latitude = coords.lat;
      longitude = coords.lon;
    }
    final message = _message.text.trim();
    final request = ChurchRequest(
      id: '',
      nom: nom,
      contact: contact,
      ville: ville,
      departement: _departement,
      latitude: latitude,
      longitude: longitude,
      lieu: _lieu,
      typeLieu: _type,
      capacite: _capacite,
      soutien: _soutien,
      aide: _aide.text.trim(),
      message: message.length > 1500 ? message.substring(0, 1500) : message,
    );
    setState(() => _saving = true);
    try {
      await FirestoreService.instance.addManualRequest(
        request,
        source: _sms.text.trim().isEmpty ? ChurchRequest.sourceManuel : ChurchRequest.sourceSms,
      );
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack('Enregistrement impossible : $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Ajouter une demande')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Demande reçue par SMS', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  const Text(
                    'Une personne a écrit sur l’un des deux numéros du Centre ? Dans votre messagerie, '
                    'appuyez longuement sur son message, choisissez « Copier », puis touchez le bouton '
                    'ci-dessous : les champs se remplissent tout seuls.',
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _pasteAndAnalyze,
                    icon: const Icon(Icons.content_paste_go_rounded),
                    label: const Text('Coller le SMS et remplir'),
                  ),
                  const SizedBox(height: 12),
                  AdminTextField(controller: _sms, label: 'Texte du SMS (ou collez-le ici)', maxLines: 4),
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _analyze,
                      icon: const Icon(Icons.auto_fix_high_rounded),
                      label: const Text('Remplir à partir du texte'),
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
                  Text('Détails de la demande', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  AdminTextField(controller: _nom, label: 'Nom ou prénom *'),
                  AdminTextField(controller: _contact, label: 'Téléphone ou e-mail *', keyboardType: TextInputType.emailAddress),
                  AdminTextField(controller: _ville, label: 'Ville, village ou quartier *'),
                  AdminChoiceField(
                    label: 'Département',
                    value: _departement,
                    options: {for (final name in beninDepartments.values) name: name},
                    onChanged: (v) => setState(() => _departement = v),
                  ),
                  AdminChoiceField(
                    label: 'Que représente le repère ?',
                    value: _lieu,
                    options: {for (final o in _lieuOptions) o: o},
                    onChanged: (v) => setState(() => _lieu = v),
                  ),
                  AdminChoiceField(
                    label: 'Type de lieu',
                    value: _type,
                    options: {for (final o in _typeOptions) o: o},
                    onChanged: (v) => setState(() => _type = v),
                  ),
                  AdminChoiceField(
                    label: 'Capacité (personnes)',
                    value: _capacite,
                    options: {for (final o in _sizeOptions) o: o},
                    onChanged: (v) => setState(() => _capacite = v),
                  ),
                  AdminChoiceField(
                    label: 'Soutien proposé',
                    value: _soutien,
                    options: {for (final o in _supportOptions) o: o},
                    onChanged: (v) => setState(() => _soutien = v),
                  ),
                  AdminTextField(controller: _aide, label: 'Précisions sur le soutien (prière, matériel…)'),
                  AdminTextField(
                    controller: _position,
                    label: 'Position (facultatif)',
                    helperText: 'Coordonnées (ex. 7.1816, 2.0696) ou lien Google Maps complet.',
                  ),
                  AdminTextField(controller: _message, label: 'Mot complémentaire', maxLines: 3),
                  const SizedBox(height: 4),
                  FilledButton(
                    onPressed: _saving ? null : _save,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(_saving ? 'Enregistrement…' : 'Enregistrer dans la boîte de réception'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
