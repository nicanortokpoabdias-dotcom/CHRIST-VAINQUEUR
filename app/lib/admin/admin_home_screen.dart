import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../services/firestore_service.dart';
import 'audio_admin_screen.dart';
import 'chantier_admin_screen.dart';
import 'churches_admin_screen.dart';
import 'departments_admin_screen.dart';
import 'events_admin_screen.dart';
import 'news_admin_screen.dart';
import 'requests_admin_screen.dart';
import 'verse_admin_screen.dart';
import 'videos_admin_screen.dart';

class AdminHomeScreen extends StatefulWidget {
  const AdminHomeScreen({super.key});

  @override
  State<AdminHomeScreen> createState() => _AdminHomeScreenState();
}

class _AdminHomeScreenState extends State<AdminHomeScreen> {
  // Un abonnement par pastille : nouvelles demandes d'église et nouvelles inscriptions aux départements.
  final Stream<int> _newRequests = FirestoreService.instance.watchNewRequestCount();
  final Stream<int> _newMembers = FirestoreService.instance.watchNewDepartmentRequestCount();

  Future<void> _lock(BuildContext context) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('cv_admin_unlocked');
    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 9,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Administration'),
          actions: [
            IconButton(
              tooltip: 'Verrouiller',
              icon: const Icon(Icons.lock_outline_rounded),
              onPressed: () => _lock(context),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: [
              Tab(
                icon: StreamBuilder<int>(
                  stream: _newRequests,
                  builder: (context, snapshot) {
                    final count = snapshot.data ?? 0;
                    return Badge(
                      isLabelVisible: count > 0,
                      label: Text(count > 99 ? '99+' : '$count'),
                      child: const Icon(Icons.inbox_outlined),
                    );
                  },
                ),
                text: 'Demandes',
              ),
              Tab(
                icon: StreamBuilder<int>(
                  stream: _newMembers,
                  builder: (context, snapshot) {
                    final count = snapshot.data ?? 0;
                    return Badge(
                      isLabelVisible: count > 0,
                      label: Text(count > 99 ? '99+' : '$count'),
                      child: const Icon(Icons.groups_outlined),
                    );
                  },
                ),
                text: 'Départements',
              ),
              const Tab(icon: Icon(Icons.construction_outlined), text: 'Chantier'),
              const Tab(icon: Icon(Icons.newspaper_outlined), text: 'Actualités'),
              const Tab(icon: Icon(Icons.calendar_month_outlined), text: 'Programme'),
              const Tab(icon: Icon(Icons.headphones_outlined), text: 'Prières'),
              const Tab(icon: Icon(Icons.play_circle_outline_rounded), text: 'Vidéos'),
              const Tab(icon: Icon(Icons.auto_stories_outlined), text: 'Verset'),
              const Tab(icon: Icon(Icons.church_outlined), text: 'Églises'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            RequestsAdminScreen(),
            DepartmentsAdminScreen(),
            ChantierAdminScreen(),
            NewsAdminScreen(),
            EventsAdminScreen(),
            AudioAdminScreen(),
            VideosAdminScreen(),
            VerseAdminScreen(),
            ChurchesAdminScreen(),
          ],
        ),
      ),
    );
  }
}
