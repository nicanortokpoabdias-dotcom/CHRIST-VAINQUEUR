import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/chantier.dart';
import '../services/admin_session.dart';
import '../services/firestore_service.dart';
import '../services/photo_service.dart';
import '../theme/app_theme.dart';
import 'chantier_post_screen.dart';
import 'widgets/admin_unlock_view.dart';

/// Suivi du grand chantier (construction de la nouvelle église) : on publie ici
/// les nouvelles des travaux (avancement, photos, besoins) et le site les
/// affiche aussitôt dans la rubrique « Le chantier ».
class ChantierAdminScreen extends StatelessWidget {
  const ChantierAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminSessionGate(
      lockedTitle: 'Suivi du chantier protégé',
      lockedMessage: 'Pour publier les nouvelles du chantier (photos, avancement, besoins), entrez le code de '
          'la boîte de réception (le même que pour les demandes, une seule fois par téléphone).',
      builder: (_) => const _ChantierBody(),
    );
  }
}

class _ChantierBody extends StatefulWidget {
  const _ChantierBody();

  @override
  State<_ChantierBody> createState() => _ChantierBodyState();
}

class _ChantierBodyState extends State<_ChantierBody> {
  Stream<List<ChantierPost>> _stream = FirestoreService.instance.watchChantier();

  bool _isDenied(Object? error) => error is FirebaseException && error.code == 'permission-denied';

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open({ChantierPost? post, String phase = chantierOverviewId}) async {
    final result = await Navigator.of(context).push<ChantierEditResult>(
      MaterialPageRoute(builder: (_) => ChantierPostScreen(post: post, initialPhase: phase)),
    );
    if (!mounted || result == null) return;
    _snack(switch (result) {
      ChantierEditResult.saved => post == null ? 'Nouvelle publiée : elle apparaît sur le site.' : 'Publication mise à jour.',
      ChantierEditResult.deleted => 'Publication retirée du journal.',
    });
  }

  Future<void> _delete(ChantierPost post) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Retirer cette publication ?'),
        content: Text('« ${post.titre} » disparaîtra du journal du chantier${post.image.isEmpty ? '' : ' (sa photo sera supprimée aussi)'}.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Retirer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final removed = await FirestoreService.instance.deleteChantierPost(post.id);
      if (removed != null) await PhotoService.instance.deleteIfOurs(removed.image);
    } catch (e) {
      if (mounted) _snack('Suppression impossible : $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ChantierPost>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          if (_isDenied(snapshot.error)) {
            WidgetsBinding.instance.addPostFrameCallback((_) => AdminSession.instance.markLocked());
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.all(32),
            children: [
              const SizedBox(height: 24),
              const Icon(Icons.cloud_off_outlined, size: 44, color: AppColors.primary),
              const SizedBox(height: 16),
              Text('Suivi du chantier indisponible', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              const Text('Vérifiez la connexion internet, puis réessayez.', textAlign: TextAlign.center),
              const SizedBox(height: 20),
              Center(
                child: FilledButton(
                  onPressed: () => setState(() => _stream = FirestoreService.instance.watchChantier()),
                  child: const Text('Réessayer'),
                ),
              ),
            ],
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        return _content(context, snapshot.data!);
      },
    );
  }

  Widget _content(BuildContext context, List<ChantierPost> posts) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Le grand chantier', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                const Text(
                  'Publiez ici les nouvelles de la construction : ce qui a été fait, le pourcentage '
                  'd’avancement, les besoins et une photo. La publication la plus récente de chaque étape '
                  'donne son état sur le site ; les précédentes restent dans le journal.',
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () => _open(),
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Publier une mise à jour'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Où en est chaque étape ?', style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(
                  'Touchez une étape pour publier une nouvelle à son sujet.',
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                for (final phase in chantierPhases)
                  _PhaseRow(
                    phase: phase,
                    latest: ChantierPost.latestFor(posts, phase.id),
                    onTap: () => _open(phase: phase.id),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text('Journal des travaux (${posts.length})', style: theme.textTheme.titleMedium),
        ),
        const SizedBox(height: 8),
        if (posts.isEmpty)
          const Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Aucune publication pour le moment.\nLe site affiche les étapes du chantier à titre indicatif '
              'jusqu’à votre première publication.',
              textAlign: TextAlign.center,
            ),
          ),
        for (final post in posts)
          _PostTile(post: post, onEdit: () => _open(post: post), onDelete: () => _delete(post)),
      ],
    );
  }
}

Color _etatColor(String etat) => switch (etat) {
      etatTerminee => Colors.green.shade700,
      etatEnPause => Colors.orange.shade800,
      etatAVenir => Colors.blueGrey,
      _ => AppColors.primary,
    };

class _EtatPill extends StatelessWidget {
  const _EtatPill(this.etat);

  final String etat;

  @override
  Widget build(BuildContext context) {
    final color = _etatColor(etat);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(999)),
      child: Text(etat, style: TextStyle(color: color, fontSize: 11.5, fontWeight: FontWeight.w800)),
    );
  }
}

class _PhaseRow extends StatelessWidget {
  const _PhaseRow({required this.phase, required this.latest, required this.onTap});

  final ChantierPhase phase;
  final ChantierPost? latest;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final post = latest;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(phase.label, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
                if (post != null) ...[
                  _EtatPill(post.etat),
                  if (post.taux != null) ...[
                    const SizedBox(width: 8),
                    Text('${post.taux} %', style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                  ],
                ],
                const SizedBox(width: 4),
                const Icon(Icons.add_circle_outline_rounded, size: 20, color: AppColors.primary),
              ],
            ),
            const SizedBox(height: 3),
            Text(
              post == null ? 'Pas encore de publication : le site affiche cette étape à titre indicatif.' : post.titre,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
            if (post?.taux != null) ...[
              const SizedBox(height: 6),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(value: post!.taux! / 100, minHeight: 6, color: _etatColor(post.etat)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PostTile extends StatelessWidget {
  const _PostTile({required this.post, required this.onEdit, required this.onDelete});

  final ChantierPost post;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = post.date == null ? post.jour : DateFormat('d MMMM y', 'fr_FR').format(post.date!);
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onEdit,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: post.image.isEmpty
                    ? Container(
                        width: 64,
                        height: 64,
                        color: AppColors.primary.withValues(alpha: 0.08),
                        child: const Icon(Icons.construction_outlined, color: AppColors.primary),
                      )
                    : Image.network(
                        post.image,
                        width: 64,
                        height: 64,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: 64,
                          height: 64,
                          color: AppColors.primary.withValues(alpha: 0.08),
                          child: const Icon(Icons.broken_image_outlined),
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(post.titre, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700), maxLines: 2, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Text('${post.phaseLabel} · $date', style: theme.textTheme.bodySmall),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _EtatPill(post.etat),
                        if (post.taux != null) ...[
                          const SizedBox(width: 8),
                          Text('${post.taux} %', style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w800)),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                children: [
                  IconButton(tooltip: 'Modifier', icon: const Icon(Icons.edit_outlined), onPressed: onEdit),
                  IconButton(tooltip: 'Retirer', icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: onDelete),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
