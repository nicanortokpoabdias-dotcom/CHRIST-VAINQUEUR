import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../models/audio_message.dart';
import '../models/chantier.dart';
import '../models/church.dart';
import '../models/church_request.dart';
import '../models/daily_verse.dart';
import '../models/department.dart';
import '../models/department_request.dart';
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

  // ---------------------------------------------------------------------
  // Boîte de réception : demandes « Je veux une église dans ma localité »
  // envoyées depuis le site web (collection `churchRequests`).
  //
  // Ces demandes contiennent des données personnelles : les règles Firestore
  // n'autorisent leur lecture qu'aux appareils dont la « session
  // administrateur » (`adminSessions/{uid}`) a été créée avec le code secret
  // de la boîte de réception (voir firebase/firestore.rules).
  // ---------------------------------------------------------------------

  Future<User> _ensureSignedIn() async {
    final auth = FirebaseAuth.instance;
    return auth.currentUser ?? (await auth.signInAnonymously()).user!;
  }

  /// Demandes reçues, les plus récentes d'abord. Si la boîte est verrouillée
  /// sur cet appareil, le flux se termine par une erreur `permission-denied`.
  Stream<List<ChurchRequest>> watchChurchRequests() async* {
    await _waitForFirebase();
    await _ensureSignedIn();
    yield* FirebaseFirestore.instance
        .collection('churchRequests')
        .orderBy('createdAt', descending: true)
        .limit(300)
        .snapshots()
        .map((snap) => snap.docs.map(ChurchRequest.fromFirestore).toList());
  }

  /// Nombre de nouvelles demandes (pastille de l'onglet). Vaut 0 tant que la
  /// boîte est verrouillée ; se rétablit seul (nouvel essai toutes les 8 s)
  /// après le déverrouillage. L'écoute Firestore est arrêtée dès que plus
  /// personne n'observe ce flux.
  Stream<int> watchNewRequestCount() => _watchNewCount('churchRequests', ChurchRequest.statutNouvelle);

  /// Nombre de nouvelles inscriptions aux départements (pastille de l'onglet).
  Stream<int> watchNewDepartmentRequestCount() =>
      _watchNewCount(departmentRequestsCollection, DepartmentRequest.statutNouvelle);

  Stream<int> _watchNewCount(String collection, String newStatus) {
    late final StreamController<int> controller;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? subscription;
    Timer? retryTimer;
    var cancelled = false;

    Future<void> run() async {
      if (cancelled) return;
      void retryLater() {
        if (!cancelled) retryTimer = Timer(const Duration(seconds: 8), run);
      }

      try {
        await _waitForFirebase();
        await _ensureSignedIn();
        if (cancelled) return;
        subscription = FirebaseFirestore.instance
            .collection(collection)
            .where('statut', isEqualTo: newStatus)
            .snapshots()
            .listen(
          (snap) => controller.add(snap.size),
          onError: (Object error) {
            debugPrint('Boîte « $collection » verrouillée ou indisponible: $error');
            subscription?.cancel();
            subscription = null;
            controller.add(0);
            retryLater();
          },
          cancelOnError: true,
        );
      } catch (error) {
        debugPrint('Compteur « $collection » indisponible: $error');
        controller.add(0);
        retryLater();
      }
    }

    controller = StreamController<int>(
      onListen: run,
      onCancel: () async {
        cancelled = true;
        retryTimer?.cancel();
        await subscription?.cancel();
      },
    );
    return controller.stream;
  }

  /// Déverrouille la boîte sur cet appareil. Retourne false si le code est
  /// refusé par les règles Firestore.
  Future<bool> unlockInbox(String code) async {
    await _waitForFirebase();
    final user = await _ensureSignedIn();
    try {
      await FirebaseFirestore.instance.collection('adminSessions').doc(user.uid).set({
        'code': code,
        'createdAt': FieldValue.serverTimestamp(),
      });
      return true;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return false;
      rethrow;
    }
  }

  /// Reverrouille la boîte sur cet appareil (supprime la session).
  Future<void> lockInbox() async {
    await _waitForFirebase();
    final user = await _ensureSignedIn();
    await FirebaseFirestore.instance.collection('adminSessions').doc(user.uid).delete();
  }

  Future<void> setRequestHandled(String id, {required bool handled}) {
    return FirebaseFirestore.instance.collection('churchRequests').doc(id).update({
      'statut': handled ? ChurchRequest.statutTraitee : ChurchRequest.statutNouvelle,
    });
  }

  Future<void> deleteRequest(String id) {
    return FirebaseFirestore.instance.collection('churchRequests').doc(id).delete();
  }

  /// Vrai si cet appareil a déverrouillé l'administration sécurisée (boîte de
  /// réception et annuaire des églises). Le test est une lecture d'une seule
  /// demande : les règles Firestore ne l'acceptent que si la session de cet
  /// appareil contient le code secret actuel.
  Future<bool> hasAdminSession() async {
    await _waitForFirebase();
    await _ensureSignedIn();
    try {
      await FirebaseFirestore.instance.collection('churchRequests').limit(1).get();
      return true;
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') return false;
      rethrow;
    }
  }

  /// Ajoute une demande saisie à la main (ex. reçue par SMS). Réservé à
  /// l'administration déverrouillée.
  Future<void> addManualRequest(ChurchRequest request, {required String source}) {
    return FirebaseFirestore.instance.collection('churchRequests').add(request.toNewDocument(source: source));
  }

  // ---------------------------------------------------------------------
  // Annuaire des églises (collection `churches`) : lecture publique, écriture
  // réservée à l'administration déverrouillée. Le site web lit cette liste
  // pour sa carte ; tant qu'elle est vide, il utilise la liste intégrée.
  // ---------------------------------------------------------------------

  Stream<List<Church>> watchChurches() async* {
    await _waitForFirebase();
    yield* FirebaseFirestore.instance
        .collection('churches')
        .orderBy('ordre')
        .snapshots()
        .map((snap) => snap.docs.map(Church.fromFirestore).toList());
  }

  Future<void> saveChurch(Church church) {
    final collection = FirebaseFirestore.instance.collection('churches');
    final doc = church.id.isEmpty ? collection.doc() : collection.doc(church.id);
    return doc.set({...church.toMap(), 'updatedAt': FieldValue.serverTimestamp()});
  }

  Future<void> deleteChurch(String id) {
    return FirebaseFirestore.instance.collection('churches').doc(id).delete();
  }

  /// Importe les 66 églises d'origine (fichier intégré à l'application) dans
  /// la base, pour les rendre modifiables. Les fiches qui portent le même
  /// identifiant sont remplacées par la version d'origine : à n'utiliser que
  /// sur une liste vide.
  Future<int> importDefaultChurches() async {
    final raw = await rootBundle.loadString('assets/data/churches.json');
    final items = (jsonDecode(raw) as Map<String, dynamic>)['churches'] as List<dynamic>;
    final collection = FirebaseFirestore.instance.collection('churches');
    // Par lots de 10 : les règles de sécurité vérifient la session
    // administrateur pour chaque écriture, et Firestore limite ces
    // vérifications à 20 par lot.
    for (var start = 0; start < items.length; start += 10) {
      final batch = FirebaseFirestore.instance.batch();
      for (final item in items.skip(start).take(10)) {
        final map = item as Map<String, dynamic>;
        final church = Church.fromMap(map['id'] as String, map);
        batch.set(collection.doc(church.id), {...church.toMap(), 'updatedAt': FieldValue.serverTimestamp()});
      }
      await batch.commit();
    }
    return items.length;
  }

  // ---------------------------------------------------------------------
  // Grand chantier (document `chantier/journal`) : lecture publique (le site
  // l'affiche), écriture réservée à l'administration déverrouillée.
  // ---------------------------------------------------------------------

  DocumentReference<Map<String, dynamic>> get _journalRef =>
      FirebaseFirestore.instance.collection(chantierCollection).doc(chantierJournalDoc);

  /// Publications du journal des travaux, de la plus récente à la plus ancienne.
  Stream<List<ChantierPost>> watchChantier() async* {
    await _waitForFirebase();
    yield* _journalRef.snapshots().map((snap) => ChantierPost.listFromDocument(snap.data()));
  }

  /// Ajoute une publication, ou remplace celle qui porte le même identifiant.
  /// Retourne l'ancienne version (pour supprimer son ancienne photo), ou null.
  Future<ChantierPost?> saveChantierPost(ChantierPost post) async {
    await _ensureSignedIn();
    return FirebaseFirestore.instance.runTransaction<ChantierPost?>((transaction) async {
      final snap = await transaction.get(_journalRef);
      final others = <ChantierPost>[];
      ChantierPost? previous;
      for (final existing in ChantierPost.listFromDocument(snap.data())) {
        if (existing.id == post.id) {
          previous = existing;
        } else {
          others.add(existing);
        }
      }
      if (previous == null && others.length >= maxChantierPosts) {
        throw StateError('Le journal contient déjà $maxChantierPosts publications : supprimez les plus anciennes.');
      }
      final sorted = ChantierPost.sortNewestFirst([...others, post]);
      transaction.set(_journalRef, {
        'posts': [for (final item in sorted) item.toMap()],
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return previous;
    });
  }

  /// Retire une publication du journal. Retourne la publication retirée (pour
  /// supprimer sa photo), ou null si elle n'existait plus.
  Future<ChantierPost?> deleteChantierPost(String id) async {
    await _ensureSignedIn();
    return FirebaseFirestore.instance.runTransaction<ChantierPost?>((transaction) async {
      final snap = await transaction.get(_journalRef);
      final posts = ChantierPost.listFromDocument(snap.data());
      final removed = posts.where((p) => p.id == id).firstOrNull;
      if (removed == null) return null;
      transaction.set(_journalRef, {
        'posts': [for (final item in posts.where((p) => p.id != id)) item.toMap()],
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return removed;
    });
  }

  // ---------------------------------------------------------------------
  // Départements (collection `departments`, un document par département :
  // rôle, responsables, horaires) : lecture publique, écriture réservée à
  // l'administration déverrouillée. Les inscriptions (`departmentRequests`)
  // sont privées, comme les demandes d'église.
  // ---------------------------------------------------------------------

  /// Fiches enregistrées, par code de département (les départements sans fiche
  /// enregistrée n'y figurent pas : l'écran utilise alors [Department.initial]).
  Stream<Map<String, Department>> watchDepartments() async* {
    await _waitForFirebase();
    yield* FirebaseFirestore.instance
        .collection(departmentsCollection)
        .snapshots()
        .map((snap) => {for (final doc in snap.docs) doc.id: Department.fromMap(doc.id, doc.data())});
  }

  Future<void> saveDepartment(Department department) async {
    await _ensureSignedIn();
    await FirebaseFirestore.instance.collection(departmentsCollection).doc(department.code).set({
      ...department.toMap(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Inscriptions reçues, les plus récentes d'abord. Si l'administration est
  /// verrouillée sur cet appareil, le flux se termine par `permission-denied`.
  Stream<List<DepartmentRequest>> watchDepartmentRequests() async* {
    await _waitForFirebase();
    await _ensureSignedIn();
    yield* FirebaseFirestore.instance
        .collection(departmentRequestsCollection)
        .orderBy('createdAt', descending: true)
        .limit(300)
        .snapshots()
        .map((snap) => snap.docs.map(DepartmentRequest.fromFirestore).toList());
  }

  Future<void> setDepartmentRequestHandled(String id, {required bool handled}) {
    return FirebaseFirestore.instance.collection(departmentRequestsCollection).doc(id).update({
      'statut': handled ? DepartmentRequest.statutTraitee : DepartmentRequest.statutNouvelle,
    });
  }

  Future<void> deleteDepartmentRequest(String id) {
    return FirebaseFirestore.instance.collection(departmentRequestsCollection).doc(id).delete();
  }

  /// Ajoute une inscription saisie à la main (SMS ou appel reçu). Réservé à
  /// l'administration déverrouillée.
  Future<void> addManualDepartmentRequest(DepartmentRequest request) {
    return FirebaseFirestore.instance.collection(departmentRequestsCollection).add(request.toNewDocument());
  }
}
