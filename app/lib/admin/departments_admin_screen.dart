import 'package:flutter/material.dart';

import '../models/department.dart';
import '../services/admin_session.dart';
import '../services/firestore_service.dart';
import '../theme/app_theme.dart';
import 'department_edit_screen.dart';
import 'department_requests_view.dart';
import 'widgets/admin_unlock_view.dart';

/// Pictogramme de chaque département (le site a les siens).
IconData departmentIcon(String code) => switch (code) {
      'accueil' => Icons.waving_hand_outlined,
      'propre' => Icons.cleaning_services_outlined,
      'francais' => Icons.music_note_rounded,
      'fon' => Icons.graphic_eq_rounded,
      'dimanche' => Icons.child_care_outlined,
      'evangelisation' => Icons.campaign_outlined,
      'communication' => Icons.photo_camera_outlined,
      _ => Icons.groups_outlined,
    };

/// Départements de l'église : le rôle, les responsables (nom, photo, téléphone
/// WhatsApp) et les horaires de chaque équipe, ainsi que les inscriptions
/// reçues depuis le site (« Rejoindre une équipe »).
class DepartmentsAdminScreen extends StatelessWidget {
  const DepartmentsAdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminSessionGate(
      lockedTitle: 'Départements protégés',
      lockedMessage: 'Les inscriptions aux départements contiennent des noms et des numéros de téléphone : '
          'elles sont privées. Entrez le code de la boîte de réception (le même que pour les demandes, '
          'une seule fois par téléphone) pour gérer les équipes et lire les inscriptions.',
      builder: (_) => const _DepartmentsBody(),
    );
  }
}

enum _Section { equipes, inscriptions }

class _DepartmentsBody extends StatefulWidget {
  const _DepartmentsBody();

  @override
  State<_DepartmentsBody> createState() => _DepartmentsBodyState();
}

class _DepartmentsBodyState extends State<_DepartmentsBody> {
  _Section _section = _Section.equipes;
  final Stream<int> _newCount = FirestoreService.instance.watchNewDepartmentRequestCount();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: StreamBuilder<int>(
            stream: _newCount,
            builder: (context, snapshot) {
              final count = snapshot.data ?? 0;
              return SizedBox(
                width: double.infinity,
                child: SegmentedButton<_Section>(
                  showSelectedIcon: false,
                  segments: [
                    const ButtonSegment(value: _Section.equipes, icon: Icon(Icons.groups_outlined), label: Text('Équipes')),
                    ButtonSegment(
                      value: _Section.inscriptions,
                      icon: Badge(isLabelVisible: count > 0, label: Text(count > 99 ? '99+' : '$count'), child: const Icon(Icons.how_to_reg_outlined)),
                      label: const Text('Inscriptions'),
                    ),
                  ],
                  selected: {_section},
                  onSelectionChanged: (value) => setState(() => _section = value.first),
                ),
              );
            },
          ),
        ),
        Expanded(
          child: switch (_section) {
            _Section.equipes => const _TeamsList(),
            _Section.inscriptions => const DepartmentRequestsView(),
          },
        ),
      ],
    );
  }
}

class _TeamsList extends StatefulWidget {
  const _TeamsList();

  @override
  State<_TeamsList> createState() => _TeamsListState();
}

class _TeamsListState extends State<_TeamsList> {
  Stream<Map<String, Department>> _stream = FirestoreService.instance.watchDepartments();

  void _snack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _edit(Department department) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => DepartmentEditScreen(department: department)),
    );
    if (saved == true && mounted) _snack('Fiche enregistrée : le site la prend en compte.');
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<Map<String, Department>>(
      stream: _stream,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          final error = snapshot.error;
          return ListView(
            padding: const EdgeInsets.all(32),
            children: [
              const SizedBox(height: 24),
              const Icon(Icons.cloud_off_outlined, size: 44, color: AppColors.primary),
              const SizedBox(height: 16),
              Text('Départements indisponibles', textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 10),
              Text(
                error.toString().contains('permission-denied')
                    ? 'Cet appareil n’est plus déverrouillé : verrouillez puis rouvrez l’administration.'
                    : 'Vérifiez la connexion internet, puis réessayez.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              Center(
                child: FilledButton(
                  onPressed: () {
                    AdminSession.instance.refresh();
                    setState(() => _stream = FirestoreService.instance.watchDepartments());
                  },
                  child: const Text('Réessayer'),
                ),
              ),
            ],
          );
        }
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final saved = snapshot.data!;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Text(
                'Touchez une équipe pour écrire son rôle, ajouter ses responsables (nom, photo, numéro WhatsApp) '
                'et ses horaires. Le site se met à jour aussitôt.',
              ),
            ),
            for (final template in departmentCatalog)
              _TeamCard(
                department: saved[template.code] ?? Department.initial(template.code),
                configured: saved.containsKey(template.code),
                onTap: () => _edit(saved[template.code] ?? Department.initial(template.code)),
              ),
          ],
        );
      },
    );
  }
}

class _TeamCard extends StatelessWidget {
  const _TeamCard({required this.department, required this.configured, required this.onTap});

  final Department department;
  final bool configured;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final leaders = department.leaders.take(3).toList();
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primary.withValues(alpha: 0.1),
                child: Icon(departmentIcon(department.code), color: AppColors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(department.name, style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(department.summary, style: theme.textTheme.bodySmall),
                    if (!configured)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text('À compléter', style: theme.textTheme.labelSmall?.copyWith(color: AppColors.gold, fontWeight: FontWeight.w800)),
                      ),
                  ],
                ),
              ),
              if (leaders.isNotEmpty)
                SizedBox(
                  width: 28.0 + 20.0 * (leaders.length - 1),
                  height: 28,
                  child: Stack(
                    children: [
                      for (var i = 0; i < leaders.length; i++)
                        Positioned(
                          left: 20.0 * i,
                          child: CircleAvatar(
                            radius: 14,
                            backgroundColor: theme.colorScheme.surface,
                            child: CircleAvatar(
                              radius: 12,
                              backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                              backgroundImage: leaders[i].photo.isEmpty ? null : NetworkImage(leaders[i].photo),
                              child: leaders[i].photo.isEmpty
                                  ? Text(leaders[i].initials, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: AppColors.primary))
                                  : null,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
