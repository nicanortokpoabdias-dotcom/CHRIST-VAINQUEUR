import 'contact_info.dart';

/// Les sept départements (équipes de service) de l'église. Leur nom et leur
/// pictogramme sont fixes (ils sont aussi dans le site) ; l'administration
/// modifie le rôle, les responsables et les horaires de chacun.
class DepartmentTemplate {
  const DepartmentTemplate(this.code, this.name, this.mission);

  final String code;
  final String name;

  /// Rôle affiché tant que l'administration n'en a pas écrit un autre.
  final String mission;
}

const List<DepartmentTemplate> departmentCatalog = [
  DepartmentTemplate(
    'accueil',
    'Ordre et accueil',
    'Accueillir les visiteurs, les orienter et les aider à trouver leur place. '
        'Pendant les cultes, l’équipe veille à la bonne circulation de chacun.',
  ),
  DepartmentTemplate(
    'propre',
    'Toujours propre',
    'Préparer les espaces avant les rencontres, entretenir la salle et ranger le matériel '
        'pour que chacun trouve un lieu de prière propre et accueillant.',
  ),
  DepartmentTemplate(
    'francais',
    'Chorale française',
    'Préparer les chants en français, travailler les harmonies et conduire l’assemblée '
        'dans la louange pendant les cultes et les rassemblements.',
  ),
  DepartmentTemplate(
    'fon',
    'Chorale fon',
    'Faire vivre la louange en langue fon, apprendre les chants ensemble et accompagner '
        'l’assemblée au rythme des célébrations.',
  ),
  DepartmentTemplate(
    'dimanche',
    'Moniteurs de l’école du dimanche',
    'Accompagner les enfants dans la découverte de la Bible. Les moniteurs préparent des récits, '
        'des jeux et des temps de prière adaptés à leur âge.',
  ),
  DepartmentTemplate(
    'evangelisation',
    'Évangélisation',
    'Aller à la rencontre des habitants, partager l’Évangile et accueillir les personnes '
        'qui souhaitent découvrir la vie de l’église.',
  ),
  DepartmentTemplate(
    'communication',
    'Cellule communication',
    'Faire connaître les activités du Centre. L’équipe prépare les annonces et les visuels, '
        'réalise les photos et les vidéos et relaie les nouvelles de l’église.',
  ),
];

DepartmentTemplate? departmentTemplate(String code) {
  for (final template in departmentCatalog) {
    if (template.code == code) return template;
  }
  return null;
}

String departmentName(String code) => departmentTemplate(code)?.name ?? code;

/// Collections Firestore.
const String departmentsCollection = 'departments';
const String departmentRequestsCollection = 'departmentRequests';

const List<String> weekDays = ['Lundi', 'Mardi', 'Mercredi', 'Jeudi', 'Vendredi', 'Samedi', 'Dimanche'];
const List<String> slotTypes = ['Réunion', 'Répétition', 'Service', 'Formation'];

const int maxLeaders = 12;
const int maxSlots = 21;

/// Un responsable de département.
class Leader {
  const Leader({
    required this.nom,
    this.role = 'Responsable',
    this.contact = '',
    this.whatsapp = true,
    this.photo = '',
  });

  static const maxNom = 95;
  static const maxRole = 100;
  static const maxContact = 150;

  final String nom;

  /// Fonction (« Responsable », « Adjointe », « Chef de chorale »…).
  final String role;

  /// Numéro de téléphone (de préférence WhatsApp) ou adresse e-mail.
  final String contact;

  /// Vrai si le numéro est joignable sur WhatsApp (le site propose alors le
  /// bouton WhatsApp en plus de l'appel).
  final bool whatsapp;

  /// Adresse de la photo (Firebase Storage), vide s'il n'y en a pas.
  final String photo;

  static Leader? fromMap(Object? raw) {
    if (raw is! Map) return null;
    String text(String key) {
      final value = raw[key];
      return value is String ? value.trim() : '';
    }

    final nom = text('nom');
    if (nom.length < 2) return null;
    final role = text('role');
    return Leader(
      nom: nom,
      role: role.isEmpty ? 'Responsable' : role,
      contact: text('contact'),
      whatsapp: raw['whatsapp'] is bool ? raw['whatsapp'] as bool : true,
      photo: text('photo'),
    );
  }

  Map<String, dynamic> toMap() => {
        'nom': nom,
        'role': role,
        if (contact.isNotEmpty) 'contact': contact,
        if (contact.isNotEmpty && !ContactInfo(contact).isEmail) 'whatsapp': whatsapp,
        if (photo.isNotEmpty) 'photo': photo,
      };

  Leader copyWith({String? nom, String? role, String? contact, bool? whatsapp, String? photo}) => Leader(
        nom: nom ?? this.nom,
        role: role ?? this.role,
        contact: contact ?? this.contact,
        whatsapp: whatsapp ?? this.whatsapp,
        photo: photo ?? this.photo,
      );

  /// « AB » pour « Adolphe Bio » : initiales affichées quand il n'y a pas de photo.
  String get initials {
    final words = nom.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).take(2);
    return words.map((w) => w.substring(0, 1).toUpperCase()).join();
  }
}

/// Un créneau de réunion ou de répétition.
class AgendaSlot {
  const AgendaSlot({
    required this.type,
    required this.jour,
    this.heure = '',
    this.frequence = '',
    this.lieu = '',
  });

  static const maxFrequence = 85;
  static const maxLieu = 135;

  /// « Réunion », « Répétition », « Service » ou « Formation ».
  final String type;

  /// Un des jours de [weekDays].
  final String jour;

  /// Heure au Bénin, au format HH:MM (vide si elle n'est pas fixée).
  final String heure;
  final String frequence;
  final String lieu;

  static final RegExp _timePattern = RegExp(r'^([01]\d|2[0-3]):[0-5]\d$');

  static AgendaSlot? fromMap(Object? raw) {
    if (raw is! Map) return null;
    String text(String key) {
      final value = raw[key];
      return value is String ? value.trim() : '';
    }

    final jour = text('jour');
    if (!weekDays.contains(jour)) return null;
    final type = text('type');
    final heure = text('heure');
    return AgendaSlot(
      type: type.isEmpty ? 'Réunion' : type,
      jour: jour,
      heure: _timePattern.hasMatch(heure) ? heure : '',
      frequence: text('frequence'),
      lieu: text('lieu'),
    );
  }

  Map<String, dynamic> toMap() => {
        'type': type,
        'jour': jour,
        if (heure.isNotEmpty) 'heure': heure,
        if (frequence.isNotEmpty) 'frequence': frequence,
        if (lieu.isNotEmpty) 'lieu': lieu,
      };

  /// « Samedi · 16 h 30 ».
  String get title => heure.isEmpty ? jour : '$jour · ${heure.replaceFirst(':', ' h ')}';

  /// « Répétition · Chaque semaine · Salle principale ».
  String get details => [type, frequence, lieu].where((part) => part.isNotEmpty).join(' · ');

  static bool isValidTime(String value) => _timePattern.hasMatch(value);

  static int compare(AgendaSlot a, AgendaSlot b) {
    final byDay = weekDays.indexOf(a.jour).compareTo(weekDays.indexOf(b.jour));
    return byDay != 0 ? byDay : a.heure.compareTo(b.heure);
  }
}

/// La fiche d'un département telle qu'elle est enregistrée (document
/// `departments/{code}`).
class Department {
  const Department({
    required this.code,
    required this.mission,
    this.leaders = const [],
    this.agenda = const [],
  });

  static const minMission = 4;
  static const maxMission = 750;

  final String code;
  final String mission;
  final List<Leader> leaders;
  final List<AgendaSlot> agenda;

  /// Fiche d'origine (rôle par défaut, ni responsable ni horaire).
  factory Department.initial(String code) =>
      Department(code: code, mission: departmentTemplate(code)?.mission ?? '');

  factory Department.fromMap(String code, Map<String, dynamic>? data) {
    final rawMission = data?['mission'];
    final mission = rawMission is String && rawMission.trim().length >= minMission
        ? rawMission.trim()
        : (departmentTemplate(code)?.mission ?? '');
    final rawLeaders = data?['responsables'];
    final rawAgenda = data?['agenda'];
    return Department(
      code: code,
      mission: mission,
      leaders: rawLeaders is List
          ? [
              for (final item in rawLeaders) ?Leader.fromMap(item),
            ]
          : const [],
      agenda: rawAgenda is List
          ? ([
              for (final item in rawAgenda) ?AgendaSlot.fromMap(item),
            ]..sort(AgendaSlot.compare))
          : const [],
    );
  }

  Map<String, dynamic> toMap() => {
        'mission': mission,
        'responsables': [for (final leader in leaders) leader.toMap()],
        'agenda': [for (final slot in [...agenda]..sort(AgendaSlot.compare)) slot.toMap()],
      };

  String get name => departmentName(code);

  /// Résumé affiché dans la liste : « 2 responsables · 3 horaires ».
  String get summary {
    String plural(int n, String one, String many) => '$n ${n > 1 ? many : one}';
    final parts = [
      leaders.isEmpty ? 'Aucun responsable' : plural(leaders.length, 'responsable', 'responsables'),
      agenda.isEmpty ? 'aucun horaire' : plural(agenda.length, 'horaire', 'horaires'),
    ];
    return parts.join(' · ');
  }

  /// Vérifie la fiche avant enregistrement. Retourne un message en français,
  /// ou null si tout est correct.
  String? validate() {
    final text = mission.trim();
    if (text.length < minMission) return 'Précisez le rôle de ce département.';
    if (text.length > maxMission) return 'Le rôle du département est trop long (750 caractères au plus).';
    if (leaders.length > maxLeaders) return 'Au plus $maxLeaders responsables par département.';
    if (agenda.length > maxSlots) return 'Au plus $maxSlots horaires par département.';
    for (final leader in leaders) {
      if (leader.nom.trim().length < 2) return 'Indiquez le nom de chaque responsable.';
      if (leader.nom.length > Leader.maxNom) return 'Le nom « ${leader.nom} » est trop long.';
      if (leader.role.trim().length < 2) return 'Indiquez la fonction de ${leader.nom}.';
      if (leader.role.length > Leader.maxRole) return 'La fonction de ${leader.nom} est trop longue.';
      if (leader.contact.isNotEmpty && !ContactInfo.isValid(leader.contact)) {
        return 'Vérifiez le numéro de téléphone (ou l’e-mail) de ${leader.nom}.';
      }
      if (leader.contact.length > Leader.maxContact) return 'Le contact de ${leader.nom} est trop long.';
    }
    for (final slot in agenda) {
      if (!weekDays.contains(slot.jour)) return 'Choisissez le jour de chaque horaire.';
      if (slot.heure.isNotEmpty && !AgendaSlot.isValidTime(slot.heure)) return 'Une heure n’est pas valide.';
      if (slot.frequence.length > AgendaSlot.maxFrequence) return 'Une fréquence est trop longue.';
      if (slot.lieu.length > AgendaSlot.maxLieu) return 'Un lieu est trop long.';
    }
    return null;
  }
}
