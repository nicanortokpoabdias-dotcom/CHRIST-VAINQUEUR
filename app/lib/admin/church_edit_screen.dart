import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/church.dart';
import '../services/firestore_service.dart';
import 'widgets/admin_field.dart';

/// Résultat renvoyé à la liste après l'écran de modification.
enum ChurchEditResult { saved, deleted }

/// Création ou correction d'une église : nom, commune, département, repère
/// d'itinéraire et position exacte sur la carte.
class ChurchEditScreen extends StatefulWidget {
  const ChurchEditScreen({super.key, this.church, required this.all});

  /// L'église à modifier ; null pour en ajouter une.
  final Church? church;

  /// Toutes les églises actuelles (pour proposer les communes existantes).
  final List<Church> all;

  @override
  State<ChurchEditScreen> createState() => _ChurchEditScreenState();
}

class _ChurchEditScreenState extends State<ChurchEditScreen> {
  late final _name = TextEditingController(text: widget.church?.name ?? '');
  late final _commune = TextEditingController(text: widget.church?.commune ?? '');
  late final _repere = TextEditingController(text: widget.church?.repere ?? '');
  late final _scope = TextEditingController(text: widget.church?.scope ?? '');
  late final _lat = TextEditingController(text: widget.church == null ? '' : '${widget.church!.lat}');
  late final _lon = TextEditingController(text: widget.church == null ? '' : '${widget.church!.lon}');
  final _paste = TextEditingController();
  late String _dept = widget.church?.dept ?? '';
  late bool _active = widget.church?.active ?? true;
  bool _saving = false;

  @override
  void dispose() {
    for (final controller in [_name, _commune, _repere, _scope, _lat, _lon, _paste]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  double? _number(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.'));

  /// Les communes déjà présentes (première fiche de chacune), pour les proposer
  /// en un clic et reprendre le même département.
  List<Church> get _communes {
    final seen = <String>{};
    return [
      for (final church in widget.all)
        if (church.commune.isNotEmpty && seen.add(foldText(church.commune))) church,
    ];
  }

  void _applyPosition() {
    final coords = parseCoordinates(_paste.text);
    if (coords == null) {
      _snack(
        'Position non reconnue. Collez deux nombres (ex. 7.1816, 2.0696) '
        'ou le lien complet d’un point Google Maps.',
      );
      return;
    }
    setState(() {
      _lat.text = '${coords.lat}';
      _lon.text = '${coords.lon}';
      _paste.clear();
    });
    _snack('Position appliquée : ${coords.lat}, ${coords.lon}');
  }

  Future<void> _pasteFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (!mounted) return;
    if (text.isEmpty) {
      _snack('Le presse-papiers est vide : copiez d’abord les coordonnées ou le lien.');
      return;
    }
    _paste.text = text;
    _applyPosition();
  }

  Future<void> _openMap() async {
    final lat = _number(_lat);
    final lon = _number(_lon);
    if (lat == null || lon == null) {
      _snack('Indiquez d’abord la latitude et la longitude.');
      return;
    }
    try {
      final ok = await launchUrl(mapsSearchUri(lat, lon), mode: LaunchMode.externalApplication);
      if (!ok && mounted) _snack('Impossible d’ouvrir la carte sur ce téléphone.');
    } catch (_) {
      if (mounted) _snack('Impossible d’ouvrir la carte sur ce téléphone.');
    }
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    final commune = _commune.text.trim();
    if (name.isEmpty) return _snack('Le nom de l’église est obligatoire.');
    if (commune.isEmpty) return _snack('Indiquez la commune (ex. Bohicon).');
    if (_dept.isEmpty) return _snack('Choisissez le département.');
    final lat = _number(_lat);
    final lon = _number(_lon);
    if (lat == null || lon == null) {
      return _snack('Indiquez la position : latitude et longitude (ou collez un lien Google Maps).');
    }
    if (!isInBenin(lat, lon)) {
      return _snack(
        'Ces coordonnées ne sont pas situées au Bénin. Latitude attendue : 6,1 à 12,6 ; '
        'longitude : 0,65 à 3,95.',
      );
    }

    // Le centre de la commune sert à cadrer la carte du site : on reprend celui
    // des autres églises de la même commune, sinon celui de la fiche d'origine
    // (si la commune n'a pas changé), sinon la position de l'église.
    final editing = widget.church;
    final sibling = widget.all.where((c) => c.id != editing?.id && foldText(c.commune) == foldText(commune)).firstOrNull;
    final sameCommune = editing != null && foldText(editing.commune) == foldText(commune);
    final centerLat = sibling?.centerLat ?? (sameCommune ? editing.centerLat : null) ?? lat;
    final centerLon = sibling?.centerLon ?? (sameCommune ? editing.centerLon : null) ?? lon;
    final nextOrder = widget.all.fold<int>(0, (highest, c) => math.max(highest, c.ordre)) + 1;

    final church = Church(
      id: editing?.id ?? '',
      name: name,
      commune: commune,
      dept: _dept,
      lat: lat,
      lon: lon,
      repere: _repere.text.trim(),
      scope: _scope.text.trim(),
      centerLat: centerLat,
      centerLon: centerLon,
      ordre: editing?.ordre ?? nextOrder,
      active: _active,
    );
    setState(() => _saving = true);
    try {
      await FirestoreService.instance.saveChurch(church);
      if (mounted) Navigator.of(context).pop(ChurchEditResult.saved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack('Enregistrement impossible : $e');
    }
  }

  Future<void> _delete() async {
    final church = widget.church;
    if (church == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer cette église ?'),
        content: Text(
          '« ${church.name} » disparaîtra définitivement de la liste et du site. '
          'Pour seulement la cacher, désactivez plutôt « Afficher sur le site ».',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _saving = true);
    try {
      await FirestoreService.instance.deleteChurch(church.id);
      if (mounted) Navigator.of(context).pop(ChurchEditResult.deleted);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      _snack('Suppression impossible : $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final communes = _communes;
    return Scaffold(
      appBar: AppBar(title: Text(widget.church == null ? 'Ajouter une église' : 'Modifier l’église')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Informations', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 12),
                  AdminTextField(controller: _name, label: 'Nom de l’église *'),
                  AdminTextField(controller: _commune, label: 'Commune *'),
                  if (communes.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Text('Communes existantes :', style: theme.textTheme.bodySmall),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 4,
                        children: [
                          for (final c in communes)
                            ActionChip(
                              label: Text(c.commune),
                              onPressed: () => setState(() {
                                _commune.text = c.commune;
                                _dept = c.dept;
                              }),
                            ),
                        ],
                      ),
                    ),
                  ],
                  AdminChoiceField(
                    label: 'Département *',
                    value: _dept,
                    options: beninDepartments,
                    emptyLabel: null,
                    onChanged: (v) => setState(() => _dept = v),
                  ),
                  AdminTextField(
                    controller: _repere,
                    label: 'Repère pour s’y rendre',
                    maxLines: 2,
                    helperText: 'Ex. « Von de la pharmacie Goho. » Affiché sous le nom sur le site.',
                  ),
                  AdminTextField(
                    controller: _scope,
                    label: 'Secteur ou autre nom (facultatif)',
                    helperText: 'Sert aussi à la recherche sur le site.',
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Afficher sur le site'),
                    subtitle: const Text('Désactivez pour cacher cette église sans la supprimer.'),
                    value: _active,
                    onChanged: (v) => setState(() => _active = v),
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
                  Text('Emplacement exact', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  const Text(
                    'Dans Google Maps, appuyez longuement sur l’endroit exact de l’église : '
                    'les coordonnées s’affichent en haut. Copiez-les (ou copiez le lien complet du point), '
                    'puis touchez « Coller la position ».',
                  ),
                  const SizedBox(height: 12),
                  FilledButton.tonalIcon(
                    onPressed: _pasteFromClipboard,
                    icon: const Icon(Icons.content_paste_go_rounded),
                    label: const Text('Coller la position'),
                  ),
                  const SizedBox(height: 12),
                  AdminTextField(
                    controller: _paste,
                    label: 'Ou écrivez / collez ici les coordonnées ou le lien',
                    suffixIcon: IconButton(
                      tooltip: 'Appliquer',
                      icon: const Icon(Icons.check_rounded),
                      onPressed: _applyPosition,
                    ),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: AdminTextField(
                          controller: _lat,
                          label: 'Latitude *',
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AdminTextField(
                          controller: _lon,
                          label: 'Longitude *',
                          keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                        ),
                      ),
                    ],
                  ),
                  OutlinedButton.icon(
                    onPressed: _openMap,
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Voir cette position sur la carte'),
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
              child: Text(_saving ? 'Enregistrement…' : 'Enregistrer'),
            ),
          ),
          if (widget.church != null) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _saving ? null : _delete,
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              label: const Text('Supprimer cette église', style: TextStyle(color: Colors.red)),
            ),
          ],
        ],
      ),
    );
  }
}
