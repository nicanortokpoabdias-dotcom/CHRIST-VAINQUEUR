import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/church_request.dart';
import '../services/admin_session.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import 'add_request_screen.dart';
import 'widgets/admin_unlock_view.dart';

enum _Filter { toutes, nouvelles, traitees }

/// Boîte de réception de l'administration : les demandes « Je veux une église
/// dans ma localité » envoyées depuis le site web arrivent ici, ainsi que
/// celles reçues par SMS et ajoutées à la main.
///
/// Les demandes contiennent des données personnelles : tant que la boîte n'a
/// pas été déverrouillée sur cet appareil avec son code secret, Firestore
/// refuse la lecture et l'écran demande ce code.
class RequestsAdminScreen extends StatelessWidget {
  const RequestsAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminSessionGate(
      lockedTitle: 'Boîte de réception protégée',
      lockedMessage: 'Les demandes envoyées depuis le site contiennent des noms et des numéros de téléphone : '
          'elles sont privées. Entrez le code de la boîte de réception pour les lire sur cet appareil '
          '(une seule fois par téléphone).',
      builder: (_) => const _RequestsInbox(),
    );
  }
}

class _RequestsInbox extends StatefulWidget {
  const _RequestsInbox();

  @override
  State<_RequestsInbox> createState() => _RequestsInboxState();
}

class _RequestsInboxState extends State<_RequestsInbox> {
  Stream<List<ChurchRequest>> _stream = FirestoreService.instance.watchChurchRequests();
  _Filter _filter = _Filter.toutes;

  bool _isDenied(Object? error) => error is FirebaseException && error.code == 'permission-denied';

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _open(Uri uri) async {
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) _snack('Impossible d’ouvrir cette action sur ce téléphone.');
    } catch (_) {
      if (mounted) _snack('Impossible d’ouvrir cette action sur ce téléphone.');
    }
  }

  Future<void> _toggleHandled(ChurchRequest request) async {
    try {
      await FirestoreService.instance.setRequestHandled(request.id, handled: request.isNew);
    } catch (e) {
      if (mounted) _snack('Erreur : $e');
    }
  }

  Future<void> _delete(ChurchRequest request) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer cette demande ?'),
        content: Text('La demande de ${request.nom.isEmpty ? 'ce visiteur' : request.nom} sera effacée définitivement.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await FirestoreService.instance.deleteRequest(request.id);
    } catch (e) {
      if (mounted) _snack('Erreur : $e');
    }
  }

  Future<void> _addRequest() async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const AddRequestScreen()),
    );
    if (added == true && mounted) _snack('Demande ajoutée à la boîte de réception.');
  }

  Future<void> _lockInbox() async {
    try {
      await AdminSession.instance.lock();
    } catch (_) {
      if (mounted) _snack('Impossible de verrouiller pour le moment : vérifiez la connexion internet.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<ChurchRequest>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          if (_isDenied(snapshot.error)) {
            // La session n'est plus valable : on revient à l'écran du code.
            WidgetsBinding.instance.addPostFrameCallback((_) => AdminSession.instance.markLocked());
            return const Center(child: CircularProgressIndicator());
          }
          return _MessageView(
            icon: Icons.cloud_off_outlined,
            title: 'Boîte de réception indisponible',
            text: 'Vérifiez la connexion internet, puis réessayez.',
            action: FilledButton(
              onPressed: () => setState(() => _stream = FirestoreService.instance.watchChurchRequests()),
              child: const Text('Réessayer'),
            ),
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        return _listView(context, snapshot.data!);
      },
    );
  }

  Widget _listView(BuildContext context, List<ChurchRequest> all) {
    final fresh = all.where((r) => r.isNew).length;
    final shown = switch (_filter) {
      _Filter.toutes => all,
      _Filter.nouvelles => all.where((r) => r.isNew).toList(),
      _Filter.traitees => all.where((r) => !r.isNew).toList(),
    };
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton.tonalIcon(
          onPressed: _addRequest,
          icon: const Icon(Icons.sms_outlined),
          label: const Text('Ajouter une demande reçue par SMS'),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: Text('Toutes (${all.length})'),
              selected: _filter == _Filter.toutes,
              onSelected: (_) => setState(() => _filter = _Filter.toutes),
            ),
            ChoiceChip(
              label: Text('Nouvelles ($fresh)'),
              selected: _filter == _Filter.nouvelles,
              onSelected: (_) => setState(() => _filter = _Filter.nouvelles),
            ),
            ChoiceChip(
              label: Text('Traitées (${all.length - fresh})'),
              selected: _filter == _Filter.traitees,
              onSelected: (_) => setState(() => _filter = _Filter.traitees),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              all.isEmpty
                  ? 'Aucune demande pour le moment.\nCelles envoyées depuis le site (« Je veux une église dans ma localité ») apparaîtront ici.'
                  : 'Aucune demande dans cette catégorie.',
              textAlign: TextAlign.center,
            ),
          ),
        for (final request in shown)
          _RequestCard(
            request: request,
            onOpen: _open,
            onToggle: () => _toggleHandled(request),
            onDelete: () => _delete(request),
          ),
        const SizedBox(height: 8),
        Center(
          child: TextButton.icon(
            onPressed: _lockInbox,
            icon: const Icon(Icons.lock_reset_rounded),
            label: const Text('Verrouiller la boîte sur cet appareil'),
          ),
        ),
      ],
    );
  }
}

class _MessageView extends StatelessWidget {
  const _MessageView({required this.icon, required this.title, required this.text, this.action});

  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(32),
      children: [
        const SizedBox(height: 24),
        Icon(icon, size: 44, color: AppColors.primary),
        const SizedBox(height: 16),
        Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 10),
        Text(text, textAlign: TextAlign.center),
        if (action != null) ...[const SizedBox(height: 20), Center(child: action)],
      ],
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({
    required this.request,
    required this.onOpen,
    required this.onToggle,
    required this.onDelete,
  });

  final ChurchRequest request;
  final ValueChanged<Uri> onOpen;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.color?.withValues(alpha: 0.75);
    final date = request.createdAt == null
        ? ''
        : DateFormat('d MMM y · HH:mm', 'fr_FR').format(request.createdAt!.toLocal());
    final subtitle = [if (date.isNotEmpty) date, request.sourceLabel].join(' · ');
    final actions = <Widget>[
      if (request.callUri != null) _action(Icons.call_outlined, 'Appeler', request.callUri!),
      if (request.smsUri != null) _action(Icons.sms_outlined, 'SMS', request.smsUri!),
      if (request.whatsappUri != null) _action(Icons.chat_outlined, 'WhatsApp', request.whatsappUri!),
      if (request.emailUri != null) _action(Icons.mail_outline_rounded, 'E-mail', request.emailUri!),
      if (request.mapUri != null) _action(Icons.map_outlined, 'Carte', request.mapUri!),
    ];
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    request.nom.isEmpty ? 'Sans nom' : request.nom,
                    style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
                _StatusPill(isNew: request.isNew),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
            ),
            const SizedBox(height: 12),
            _InfoLine(icon: Icons.place_outlined, text: request.localite.isEmpty ? 'Localité non précisée' : request.localite),
            if (request.proposition.isNotEmpty) _InfoLine(icon: Icons.home_work_outlined, text: request.proposition),
            if (request.soutien.isNotEmpty) _InfoLine(icon: Icons.volunteer_activism_outlined, text: 'Soutien : ${request.soutienResume}'),
            _InfoLine(icon: Icons.contact_phone_outlined, text: request.contact.isEmpty ? 'Contact non précisé' : request.contact, selectable: true),
            if (request.message.isNotEmpty) _InfoLine(icon: Icons.chat_bubble_outline_rounded, text: request.message, selectable: true),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 4, children: actions),
            ],
            const Divider(height: 24),
            Row(
              children: [
                TextButton.icon(
                  onPressed: onToggle,
                  icon: Icon(request.isNew ? Icons.check_circle_outline_rounded : Icons.undo_rounded),
                  label: Text(request.isNew ? 'Marquer comme traitée' : 'Remettre en nouvelle'),
                ),
                const Spacer(),
                IconButton(
                  tooltip: 'Supprimer',
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: onDelete,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _action(IconData icon, String label, Uri uri) {
    return ActionChip(avatar: Icon(icon, size: 18), label: Text(label), onPressed: () => onOpen(uri));
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.isNew});

  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final color = isNew ? AppColors.gold : Colors.green;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
      child: Text(
        isNew ? 'NOUVELLE' : 'TRAITÉE',
        style: TextStyle(color: isNew ? const Color(0xFF8A6A12) : Colors.green.shade800, fontSize: 11, fontWeight: FontWeight.w800, letterSpacing: 0.6),
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.icon, required this.text, this.selectable = false});

  final IconData icon;
  final String text;
  final bool selectable;

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodyMedium;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(padding: const EdgeInsets.only(top: 2), child: Icon(icon, size: 18, color: AppColors.primary)),
          const SizedBox(width: 10),
          Expanded(child: selectable ? SelectableText(text, style: style) : Text(text, style: style)),
        ],
      ),
    );
  }
}
