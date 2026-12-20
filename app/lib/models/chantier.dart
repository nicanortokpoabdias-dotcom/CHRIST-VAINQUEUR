// Suivi du grand chantier (construction de la nouvelle église).
//
// Toutes les publications du journal des travaux sont rangées dans UN seul
// document Firestore, `chantier/journal` (champ `posts`) : le site le lit en
// une seule requête. La publication la plus récente de chaque étape donne
// l'état, le pourcentage et les besoins actuels de cette étape ; les
// précédentes restent dans le journal.

/// Collection et document du journal.
const String chantierCollection = 'chantier';
const String chantierJournalDoc = 'journal';

/// Nombre maximum de publications conservées (le document Firestore est limité
/// à 1 Mo ; chaque publication fait au plus quelques Ko).
const int maxChantierPosts = 150;

class ChantierPhase {
  const ChantierPhase(this.id, this.label);

  final String id;
  final String label;
}

/// Étape « vue d'ensemble » : avancement global du projet.
const String chantierOverviewId = 'projet';

const List<ChantierPhase> chantierPhases = [
  ChantierPhase(chantierOverviewId, 'Vue d’ensemble'),
  ChantierPhase('fondations', 'Fondations'),
  ChantierPhase('structure', 'Structure'),
  ChantierPhase('toiture', 'Toiture'),
  ChantierPhase('amenagement', 'Aménagement'),
  ChantierPhase('equipement', 'Équipement'),
];

const String etatEnCours = 'En cours';
const String etatAVenir = 'À venir';
const String etatEnPause = 'En pause';
const String etatTerminee = 'Terminée';
const List<String> chantierEtats = [etatEnCours, etatAVenir, etatEnPause, etatTerminee];

String chantierPhaseLabel(String id) {
  for (final phase in chantierPhases) {
    if (phase.id == id) return phase.label;
  }
  return 'Chantier';
}

/// Une publication du journal des travaux.
class ChantierPost {
  const ChantierPost({
    required this.id,
    required this.phase,
    required this.jour,
    required this.etat,
    required this.titre,
    required this.bilan,
    this.taux,
    this.besoins = '',
    this.soutien = '',
    this.image = '',
    this.legende = '',
    this.ts = 0,
  });

  /// Identifiant unique (généré par l'application).
  final String id;

  /// Étape concernée (voir [chantierPhases]).
  final String phase;

  /// Date des nouvelles, au format AAAA-MM-JJ.
  final String jour;

  /// « En cours », « À venir », « En pause » ou « Terminée ».
  final String etat;
  final String titre;

  /// Travaux réalisés ou prochaine étape.
  final String bilan;

  /// Avancement en pourcentage (0 à 100), ou null s'il n'est pas confirmé.
  final int? taux;

  /// Besoins actuels, un par ligne, par ordre de priorité.
  final String besoins;

  /// Modalités de soutien (lieu de dépôt, horaires, contacts officiels).
  final String soutien;

  /// Adresse de la photo (Firebase Storage), vide s'il n'y en a pas.
  final String image;
  final String legende;

  /// Heure de création (millisecondes), pour départager deux publications du
  /// même jour.
  final int ts;

  static const maxTitre = 105;
  static const maxBilan = 1800;
  static const maxBesoins = 1100;
  static const maxSoutien = 900;
  static const maxLegende = 160;

  static final RegExp _dayPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

  /// Lit une publication du document Firestore ; null si elle est inexploitable.
  static ChantierPost? fromMap(Object? raw) {
    if (raw is! Map) return null;
    String text(String key) {
      final value = raw[key];
      return value is String ? value.trim() : '';
    }

    final id = text('id');
    final phase = text('phase');
    final jour = text('jour');
    if (id.isEmpty || !chantierPhases.any((p) => p.id == phase) || !_dayPattern.hasMatch(jour)) return null;
    final etat = chantierEtats.contains(text('etat')) ? text('etat') : etatEnCours;
    final rawTaux = raw['taux'];
    final taux = rawTaux is num ? rawTaux.round().clamp(0, 100) : null;
    final tsValue = raw['ts'];
    return ChantierPost(
      id: id,
      phase: phase,
      jour: jour,
      etat: etat,
      titre: text('titre'),
      bilan: text('bilan'),
      taux: taux,
      besoins: text('besoins'),
      soutien: text('soutien'),
      image: text('image'),
      legende: text('legende'),
      ts: tsValue is num ? tsValue.toInt() : 0,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'phase': phase,
        'jour': jour,
        'etat': etat,
        if (taux != null) 'taux': taux,
        'titre': titre,
        'bilan': bilan,
        if (besoins.isNotEmpty) 'besoins': besoins,
        if (soutien.isNotEmpty) 'soutien': soutien,
        if (image.isNotEmpty) 'image': image,
        if (image.isNotEmpty && legende.isNotEmpty) 'legende': legende,
        'ts': ts,
      };

  ChantierPost copyWith({String? image, String? legende}) => ChantierPost(
        id: id,
        phase: phase,
        jour: jour,
        etat: etat,
        titre: titre,
        bilan: bilan,
        taux: taux,
        besoins: besoins,
        soutien: soutien,
        image: image ?? this.image,
        legende: legende ?? this.legende,
        ts: ts,
      );

  DateTime? get date => DateTime.tryParse(jour);

  String get phaseLabel => chantierPhaseLabel(phase);

  bool get isDone => etat == etatTerminee;

  /// Vérifie les champs saisis (mêmes limites que sur le site). Retourne un
  /// message en français décrivant le problème, ou null si tout est correct.
  static String? validate({
    required String jour,
    required String phase,
    required String etat,
    required int? taux,
    required String titre,
    required String bilan,
    String besoins = '',
    String soutien = '',
    String legende = '',
  }) {
    if (!chantierPhases.any((p) => p.id == phase)) return 'Choisissez l’étape concernée.';
    if (!chantierEtats.contains(etat)) return 'Choisissez l’état de l’étape.';
    if (!_dayPattern.hasMatch(jour)) return 'Choisissez la date des nouvelles.';
    if (titre.trim().length < 3) return 'Le titre doit faire au moins 3 caractères.';
    if (titre.trim().length > maxTitre) return 'Le titre est trop long (105 caractères au plus).';
    if (bilan.trim().length < 5) return 'Décrivez les travaux réalisés ou la prochaine étape.';
    if (bilan.trim().length > maxBilan) return 'Le texte des travaux est trop long (1 800 caractères au plus).';
    if (besoins.trim().length > maxBesoins) return 'La liste des besoins est trop longue (1 100 caractères au plus).';
    if (soutien.trim().length > maxSoutien) return 'Les modalités de soutien sont trop longues (900 caractères au plus).';
    if (legende.trim().length > maxLegende) return 'La description de la photo est trop longue (160 caractères au plus).';
    if (taux != null && (taux < 0 || taux > 100)) return 'Le pourcentage doit être compris entre 0 et 100.';
    return null;
  }

  /// Valeur du pourcentage à enregistrer selon l'état : 100 si l'étape est
  /// terminée, aucune si elle est « à venir », sinon la valeur saisie (0 à 99).
  static int? tauxFor(String etat, int? typed) {
    if (etat == etatTerminee) return 100;
    if (etat == etatAVenir) return null;
    if (typed == null) return null;
    return typed.clamp(0, 99);
  }

  /// Du plus récent au plus ancien (date des nouvelles, puis heure de création).
  static List<ChantierPost> sortNewestFirst(Iterable<ChantierPost> posts) {
    final list = posts.toList();
    list.sort((a, b) {
      final byDay = b.jour.compareTo(a.jour);
      return byDay != 0 ? byDay : b.ts.compareTo(a.ts);
    });
    return list;
  }

  /// Publication la plus récente d'une étape, ou null.
  static ChantierPost? latestFor(Iterable<ChantierPost> sortedPosts, String phase) {
    for (final post in sortedPosts) {
      if (post.phase == phase) return post;
    }
    return null;
  }

  /// Lit le champ `posts` du document `chantier/journal` (publications
  /// inexploitables ignorées), du plus récent au plus ancien.
  static List<ChantierPost> listFromDocument(Map<String, dynamic>? data) {
    final raw = data?['posts'];
    if (raw is! List) return const [];
    return sortNewestFirst([
      for (final item in raw) ?ChantierPost.fromMap(item),
    ]);
  }
}
