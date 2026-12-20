import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/department.dart';
import '../models/department_request.dart';
import '../services/admin_session.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import 'add_department_request_screen.dart';
import 'departments_admin_screen.dart' show departmentIcon;
import 'widgets/admin_field.dart';

enum _Filter { toutes, nouvelles, contactees }

/// Boîte des inscriptions aux départements : celles envoyées depuis le site
/// (« Rejoindre une équipe ») et celles ajoutées à la main (SMS, appel).
class DepartmentRequestsView extends StatefulWidget {
  const DepartmentRequestsView({super.key});

  @override
  State<DepartmentRequestsView> createState() => _DepartmentRequestsViewState();
}

class _DepartmentRequestsViewState extends State<DepartmentRequestsView> {
  Stream<List<DepartmentRequest>> _stream = FirestoreService.instance.watchDepartmentRequests();
  _Filter _filter = _Filter.toutes;
  String _dept = '';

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

  Future<void> _toggle(DepartmentRequest request) async {
    try {
      await FirestoreService.instance.setDepartmentRequestHandled(request.id, handled: request.isNew);
    } catch (e) {
      if (mounted) _snack('Erreur : $e');
    }
  }

  Future<void> _delete(DepartmentRequest request) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Supprimer cette inscription ?'),
        content: Text('L’inscription de ${request.nom.isEmpty ? 'cette personne' : request.nom} sera effacée définitivement.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(false), child: const Text('Annuler')),
          TextButton(onPressed: () => Navigator.of(dialogContext).pop(true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await FirestoreService.instance.deleteDepartmentRequest(request.id);
    } catch (e) {
      if (mounted) _snack('Erreur : $e');
    }
  }

  Future<void> _add() async {
    final added = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AddDepartmentRequestScreen(initialDept: _dept)),
    );
    if (added == true && mounted) _snack('Inscription ajoutée à la boîte.');
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<DepartmentRequest>>(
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
              Text('Inscriptions indisponibles', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              const Text('Vérifiez la connexion internet, puis réessayez.', textAlign: TextAlign.center),
              const SizedBox(height: 20),
              Center(
                child: FilledButton(
                  onPressed: () => setState(() => _stream = FirestoreService.instance.watchDepartmentRequests()),
                  child: const Text('Réessayer'),
                ),
              ),
            ],
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        return _list(context, snapshot.data!);
      },
    );
  }

  Widget _list(BuildContext context, List<DepartmentRequest> everything) {
    final all = _dept.isEmpty ? everything : everything.where((r) => r.dept == _dept).toList();
    final fresh = all.where((r) => r.isNew).length;
    final shown = switch (_filter) {
      _Filter.toutes => all,
      _Filter.nouvelles => all.where((r) => r.isNew).toList(),
      _Filter.contactees => all.where((r) => !r.isNew).toList(),
    };
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
      children: [
        FilledButton.tonalIcon(
          onPressed: _add,
          icon: const Icon(Icons.person_add_alt_outlined),
          label: const Text('Ajouter une inscription (SMS, appel…)'),
        ),
        const SizedBox(height: 12),
        AdminChoiceField(
          label: 'Département',
          value: _dept,
          options: {for (final d in departmentCatalog) d.code: d.name},
          emptyLabel: 'Tous les départements',
          onChanged: (v) => setState(() => _dept = v),
        ),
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
              label: Text('Contact pris (${all.length - fresh})'),
              selected: _filter == _Filter.contactees,
              onSelected: (_) => setState(() => _filter = _Filter.contactees),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              all.isEmpty
                  ? 'Aucune inscription pour le moment.\nCelles envoyées depuis le site (« Rejoindre une équipe ») apparaîtront ici.'
                  : 'Aucune inscription dans cette catégorie.',
              textAlign: TextAlign.center,
            ),
          ),
        for (final request in shown)
          _RequestCard(
            request: request,
            onOpen: _open,
            onToggle: () => _toggle(request),
            onDelete: () => _delete(request),
          ),
      ],
    );
  }
}

class _RequestCard extends StatelessWidget {
  const _RequestCard({required this.request, required this.onOpen, required this.onToggle, required this.onDelete});

  final DepartmentRequest request;
  final ValueChanged<Uri> onOpen;
  final VoidCallback onToggle;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.color?.withValues(alpha: 0.75);
    final date = request.createdAt == null ? '' : DateFormat('d MMM y · HH:mm', 'fr_FR').format(request.createdAt!.toLocal());
    final subtitle = [if (date.isNotEmpty) date, request.sourceLabel].join(' · ');
    final actions = <Widget>[
      if (request.callUri != null) _action(Icons.call_outlined, 'Appeler', request.callUri!),
      if (request.smsUri != null) _action(Icons.sms_outlined, 'SMS', request.smsUri!),
      if (request.whatsappUri != null) _action(Icons.chat_outlined, 'WhatsApp', request.whatsappUri!),
      if (request.emailUri != null) _action(Icons.mail_outline_rounded, 'E-mail', request.emailUri!),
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
                _Pill(isNew: request.isNew),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(subtitle, style: theme.textTheme.bodySmall?.copyWith(color: muted)),
            ),
            const SizedBox(height: 12),
            _Line(icon: departmentIcon(request.dept), text: request.deptName, bold: true),
            _Line(icon: Icons.contact_phone_outlined, text: request.contact.isEmpty ? 'Contact non précisé' : request.contact, selectable: true),
            if (request.localite.isNotEmpty) _Line(icon: Icons.place_outlined, text: request.localite),
            if (request.jours.isNotEmpty) _Line(icon: Icons.event_available_outlined, text: 'Disponible : ${request.jours.join(', ')}'),
            if (request.message.isNotEmpty) _Line(icon: Icons.chat_bubble_outline_rounded, text: request.message, selectable: true),
            if (actions.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 4, children: actions),
            ],
            const Divider(height: 24),
            Row(
              children: [
                Expanded(
                  child: TextButton.icon(
                    onPressed: onToggle,
                    icon: Icon(request.isNew ? Icons.check_circle_outline_rounded : Icons.undo_rounded),
                    label: Text(request.isNew ? 'Marquer « contact pris »' : 'Remettre à contacter'),
                  ),
                ),
                IconButton(tooltip: 'Supprimer', icon: const Icon(Icons.delete_outline, color: Colors.red), onPressed: onDelete),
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

class _Pill extends StatelessWidget {
  const _Pill({required this.isNew});

  final bool isNew;

  @override
  Widget build(BuildContext context) {
    final color = isNew ? AppColors.gold : Colors.green;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
      child: Text(
        isNew ? 'À CONTACTER' : 'CONTACT PRIS',
        style: TextStyle(
          color: isNew ? const Color(0xFF8A6A12) : Colors.green.shade800,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.text, this.selectable = false, this.bold = false});

  final IconData icon;
  final String text;
  final bool selectable;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context).textTheme.bodyMedium;
    final style = bold ? base?.copyWith(fontWeight: FontWeight.w700) : base;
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
