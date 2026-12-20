import 'package:flutter/material.dart';

import '../models/church.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import 'church_edit_screen.dart';
import 'widgets/admin_unlock_view.dart';

/// Annuaire des églises : corriger ou préciser l'emplacement de chaque église,
/// en ajouter, en cacher ou en supprimer. Le site web lit cette liste pour sa
/// carte « Nos églises » ; tant qu'elle est vide, il affiche la liste d'origine.
class ChurchesAdminScreen extends StatelessWidget {
  const ChurchesAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminSessionGate(
      lockedTitle: 'Annuaire des églises protégé',
      lockedMessage: 'Pour corriger ou préciser l’emplacement des églises, entrez le code de la boîte '
          'de réception (le même que pour les demandes, une seule fois par téléphone).',
      builder: (_) => const _ChurchesList(),
    );
  }
}

class _ChurchesList extends StatefulWidget {
  const _ChurchesList();

  @override
  State<_ChurchesList> createState() => _ChurchesListState();
}

class _ChurchesListState extends State<_ChurchesList> {
  Stream<List<Church>> _stream = FirestoreService.instance.watchChurches();
  final _search = TextEditingController();
  String _query = '';
  bool _importing = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit(Church? church, List<Church> all) async {
    final result = await Navigator.of(context).push<ChurchEditResult>(
      MaterialPageRoute(builder: (_) => ChurchEditScreen(church: church, all: all)),
    );
    if (!mounted || result == null) return;
    _snack(result == ChurchEditResult.deleted ? 'Église supprimée.' : 'Église enregistrée : le site la prendra en compte.');
  }

  Future<void> _import() async {
    setState(() => _importing = true);
    try {
      final count = await FirestoreService.instance.importDefaultChurches();
      if (mounted) _snack('$count églises importées : vous pouvez maintenant les corriger.');
    } catch (e) {
      if (mounted) _snack('Importation impossible : $e');
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<Church>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return ListView(
            padding: const EdgeInsets.all(32),
            children: [
              const SizedBox(height: 24),
              const Icon(Icons.cloud_off_outlined, size: 44, color: AppColors.primary),
              const SizedBox(height: 16),
              Text('Liste indisponible', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              const Text('Vérifiez la connexion internet, puis réessayez.', textAlign: TextAlign.center),
              const SizedBox(height: 20),
              Center(
                child: FilledButton(
                  onPressed: () => setState(() => _stream = FirestoreService.instance.watchChurches()),
                  child: const Text('Réessayer'),
                ),
              ),
            ],
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final all = snapshot.data!;
        return all.isEmpty ? _emptyView(context) : _listView(context, all);
      },
    );
  }

  Widget _emptyView(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Liste d’origine du site', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                const Text(
                  'Le site affiche pour l’instant les 66 églises d’origine, que l’on ne peut pas modifier d’ici. '
                  'Importez-les une fois : elles deviennent alors modifiables (position, repère, nom) et '
                  'le site utilisera cette liste.',
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: _importing ? null : _import,
                  icon: const Icon(Icons.download_rounded),
                  label: Text(_importing ? 'Importation…' : 'Importer les 66 églises'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _importing ? null : () => _edit(null, const []),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Commencer avec une liste vide'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _listView(BuildContext context, List<Church> all) {
    final theme = Theme.of(context);
    final query = foldText(_query);
    final shown = query.isEmpty
        ? all
        : all.where((c) => foldText('${c.name} ${c.commune} ${c.repere} ${c.scope}').contains(query)).toList();

    // Regroupement par commune, dans l'ordre de la liste.
    final groups = <String, List<Church>>{};
    for (final church in shown) {
      groups.putIfAbsent(foldText(church.commune), () => []).add(church);
    }
    final communeCount = {for (final c in all) foldText(c.commune)}.length;
    final hidden = all.where((c) => !c.active).length;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        Text(
          '${all.length} église${all.length > 1 ? 's' : ''} · $communeCount commune${communeCount > 1 ? 's' : ''}'
          '${hidden > 0 ? ' · $hidden masquée${hidden > 1 ? 's' : ''}' : ''}',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: () => _edit(null, all),
          icon: const Icon(Icons.add_location_alt_outlined),
          label: const Text('Ajouter une église'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _search,
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            labelText: 'Chercher une église, une commune, un repère',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _query.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Effacer',
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () => setState(() {
                      _search.clear();
                      _query = '';
                    }),
                  ),
          ),
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text('Aucune église ne correspond à cette recherche.', textAlign: TextAlign.center),
          ),
        for (final group in groups.values) ...[
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 6),
            child: Text(
              '${group.first.commune} · ${group.first.departmentName} (${group.length})',
              style: theme.textTheme.titleSmall?.copyWith(color: AppColors.primary, fontWeight: FontWeight.w800),
            ),
          ),
          for (final church in group) _ChurchTile(church: church, onTap: () => _edit(church, all)),
        ],
      ],
    );
  }
}

class _ChurchTile extends StatelessWidget {
  const _ChurchTile({required this.church, required this.onTap});

  final Church church;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.color?.withValues(alpha: 0.75);
    final position = '${church.lat.toStringAsFixed(5)}, ${church.lon.toStringAsFixed(5)}';
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        onTap: onTap,
        leading: Icon(church.active ? Icons.church_outlined : Icons.visibility_off_outlined, color: AppColors.primary),
        title: Text(church.name, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          [
            if (church.repere.isNotEmpty) church.repere,
            position,
            if (!church.active) 'Masquée sur le site',
          ].join('\n'),
          style: theme.textTheme.bodySmall?.copyWith(color: muted),
        ),
        isThreeLine: church.repere.isNotEmpty || !church.active,
        trailing: const Icon(Icons.edit_outlined),
      ),
    );
  }
}
