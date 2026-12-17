import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../models/audio_message.dart';
import '../models/daily_verse.dart';
import '../models/news_article.dart';
import '../models/prayer_event.dart';
import '../models/video_item.dart';
import 'verse_service.dart';

/// Convertit les erreurs du flux (réseau, permissions) en une valeur de repli
/// plutôt que de faire planter l'UI.
StreamTransformer<T, T> _fallbackOnError<T>(T fallback) {
  return StreamTransformer.fromHandlers(
    handleError: (error, stackTrace, sink) {
      debugPrint('Firestore indisponible, utilisation du contenu de repli: $error');
      sink.add(fallback);
    },
  );
}

/// Attend que Firebase soit initialisé. `main()` affiche l'UI avant la fin de
/// `Firebase.initializeApp()` (pour éviter un écran blanc), donc les premiers
/// écrans (dans l'IndexedStack de RootScreen) construisent leur StreamBuilder
/// avant que `FirebaseFirestore.instance` soit utilisable. Sans cette attente,
/// l'appel échouerait immédiatement et resterait bloqué sur le contenu de
/// repli pour toujours, même une fois Firebase prêt.
Future<void> _waitForFirebase() async {
  while (Firebase.apps.isEmpty) {
    await Future.delayed(const Duration(milliseconds: 200));
  }
}

class FirestoreService {
  FirestoreService._();
  static final FirestoreService instance = FirestoreService._();

  Stream<List<NewsArticle>> watchNews() async* {
    await _waitForFirebase();
    yield* FirebaseFirestore.instance
        .collection('news')
        .orderBy('publishedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(NewsArticle.fromFirestore).toList())
        .transform(_fallbackOnError(const <NewsArticle>[]));
  }

  Stream<List<PrayerEvent>> watchUpcomingEvents() async* {
    await _waitForFirebase();
    final startOfToday = DateTime(
      DateTime.now().year,
      DateTime.now().month,
      DateTime.now().day,
    );
    yield* FirebaseFirestore.instance
        .collection('events')
        .where('startAt', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfToday))
        .orderBy('startAt')
        .snapshots()
        .map((snap) => snap.docs.map(PrayerEvent.fromFirestore).toList())
        .transform(_fallbackOnError(const <PrayerEvent>[]));
  }

  Stream<List<AudioMessage>> watchAudioMessages() async* {
    await _waitForFirebase();
    yield* FirebaseFirestore.instance
        .collection('audioMessages')
        .orderBy('recordedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(AudioMessage.fromFirestore).toList())
        .transform(_fallbackOnError(const <AudioMessage>[]));
  }

  Stream<List<VideoItem>> watchVideos() async* {
    await _waitForFirebase();
    yield* FirebaseFirestore.instance
        .collection('videos')
        .orderBy('publishedAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(VideoItem.fromFirestore).toList())
        .transform(_fallbackOnError(const <VideoItem>[]));
  }

  /// Verset du jour : celui de la banque embarquée (automatique, il change
  /// chaque jour à minuit sans intervention), sauf si l'administration en a
  /// publié un pour la date du jour — c'est alors celui-là qui s'affiche.
  Stream<DailyVerse> watchDailyVerse() {
    late final StreamController<DailyVerse> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? overrideSub;
    Timer? midnightTimer;
    DailyVerse? adminVerse;
    // Vrai dès que l'écoute est arrêtée : empêche les tâches encore en attente
    // (chargement de la banque, attente de Firebase, minuit) de repartir.
    var cancelled = false;

    void emit() {
      if (controller.isClosed || cancelled) return;
      controller.add(adminVerse ?? VerseService.instance.verseFor(DateTime.now()));
    }

    Future<void> listenForOverride() async {
      await overrideSub?.cancel();
      overrideSub = null;
      await _waitForFirebase();
      if (controller.isClosed || cancelled) return;
      final now = DateTime.now();
      final startOfDay = DateTime(now.year, now.month, now.day);
      final endOfDay = startOfDay.add(const Duration(days: 1));
      overrideSub = FirebaseFirestore.instance
          .collection('dailyVerse')
          .where('date', isGreaterThanOrEqualTo: Timestamp.fromDate(startOfDay))
          .where('date', isLessThan: Timestamp.fromDate(endOfDay))
          .orderBy('date', descending: true)
          .limit(1)
          .snapshots()
          .listen(
        (snap) {
          adminVerse = snap.docs.isEmpty ? null : DailyVerse.fromFirestore(snap.docs.first);
          emit();
        },
        onError: (Object error) {
          debugPrint('Verset personnalisé indisponible, verset automatique conservé: $error');
        },
      );
    }

    void scheduleMidnight() {
      final now = DateTime.now();
      final nextMidnight = DateTime(now.year, now.month, now.day + 1, 0, 0, 5);
      midnightTimer = Timer(nextMidnight.difference(now), () {
        if (cancelled) return;
        adminVerse = null;
        emit();
        listenForOverride();
        scheduleMidnight();
      });
    }

    controller = StreamController<DailyVerse>(
      onListen: () async {
        await VerseService.instance.ensureLoaded().catchError((Object error) {
          debugPrint('Banque de versets indisponible: $error');
        });
        if (cancelled) return;
        emit();
        scheduleMidnight();
        await listenForOverride();
      },
      onCancel: () async {
        cancelled = true;
        midnightTimer?.cancel();
        await overrideSub?.cancel();
      },
    );
    return controller.stream;
  }
}
