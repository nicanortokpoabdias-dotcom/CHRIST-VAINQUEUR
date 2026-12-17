import 'package:flutter/material.dart';

import '../models/prayer_event.dart';
import '../services/firestore_service.dart';
import '../widgets/event_card.dart';
import '../widgets/fade_slide_in.dart';
import '../widgets/shimmer_box.dart';

class EventsScreen extends StatefulWidget {
  const EventsScreen({super.key});

  @override
  State<EventsScreen> createState() => _EventsScreenState();
}

class _EventsScreenState extends State<EventsScreen> {
  late final Stream<List<PrayerEvent>> _stream = FirestoreService.instance.watchUpcomingEvents();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Programme')),
      body: StreamBuilder<List<PrayerEvent>>(
        stream: _stream,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const SingleChildScrollView(
              physics: NeverScrollableScrollPhysics(),
              child: SkeletonCardList(count: 3),
            );
          }
          final events = snapshot.data ?? const [];
          if (events.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(40),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.event_busy_rounded, size: 40, color: Colors.grey[300]),
                    const SizedBox(height: 12),
                    const Text(
                      "Aucun événement programmé pour le moment.",
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.builder(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            padding: const EdgeInsets.fromLTRB(0, 8, 0, 100),
            itemCount: events.length,
            itemBuilder: (context, index) => FadeSlideIn(
              delay: Duration(milliseconds: 60 * index),
              child: EventCard(event: events[index]),
            ),
          );
        },
      ),
    );
  }
}
