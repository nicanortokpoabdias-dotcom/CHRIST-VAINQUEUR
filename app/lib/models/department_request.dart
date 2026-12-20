import 'package:cloud_firestore/cloud_firestore.dart';

import 'contact_info.dart';
import 'department.dart';

/// Inscription à un département, envoyée depuis le site (« Rejoindre une
/// équipe ») ou ajoutée à la main depuis l'application (collection Firestore
/// `departmentRequests`). Seule l'administration déverrouillée peut la lire.
class DepartmentRequest {
  const DepartmentRequest({
    required this.id,
    required this.dept,
    required this.nom,
    required this.contact,
    this.localite = '',
    this.jours = const [],
    this.message = '',
    this.statut = statutNouvelle,
    this.source = sourceSite,
    this.createdAt,
  });

  static const statutNouvelle = 'nouvelle';
  static const statutTraitee = 'traitee';
  static const sourceSite = 'site';
  static const sourceManuel = 'manuel';

  final String id;

  /// Code du département (voir [departmentCatalog]).
  final String dept;
  final String nom;
  final String contact;
  final String localite;

  /// Jours de disponibilité cochés (parmi [weekDays]).
  final List<String> jours;
  final String message;
  final String statut;
  final String source;
  final DateTime? createdAt;

  factory DepartmentRequest.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) =>
      DepartmentRequest.fromMap(doc.id, doc.data() ?? const {});

  factory DepartmentRequest.fromMap(String id, Map<String, dynamic> data) {
    String text(String key) => (data[key] as String?)?.trim() ?? '';
    final created = data['createdAt'];
    final rawDays = data['jours'];
    return DepartmentRequest(
      id: id,
      dept: text('dept'),
      nom: text('nom'),
      contact: text('contact'),
      localite: text('localite'),
      jours: rawDays is List
          ? [
              for (final day in rawDays)
                if (day is String && weekDays.contains(day)) day,
            ]
          : const [],
      message: text('message'),
      statut: text('statut').isEmpty ? statutNouvelle : text('statut'),
      source: text('source').isEmpty ? sourceSite : text('source'),
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }

  /// Document à écrire pour une inscription ajoutée à la main par
  /// l'administration. L'heure est fixée par le serveur.
  Map<String, dynamic> toNewDocument() => {
        'dept': dept,
        'deptName': departmentName(dept),
        'nom': nom,
        'contact': contact,
        if (localite.isNotEmpty) 'localite': localite,
        'jours': jours,
        if (message.isNotEmpty) 'message': message,
        'accord': true,
        'statut': statutNouvelle,
        'source': sourceManuel,
        'createdAt': FieldValue.serverTimestamp(),
      };

  bool get isNew => statut != statutTraitee;

  String get deptName => departmentName(dept);

  String get sourceLabel => source == sourceManuel ? 'Ajoutée à la main' : 'Envoyée depuis le site';

  ContactInfo get contactInfo => ContactInfo(contact);

  Uri? get callUri => contactInfo.callUri;

  Uri? get smsUri => contactInfo.smsUri;

  Uri? get whatsappUri => contactInfo.whatsappUri;

  Uri? get emailUri => contactInfo.emailUri(subject: 'Votre inscription au département $deptName');

  /// Vérifie une inscription saisie à la main. Retourne un message en français,
  /// ou null si tout est correct.
  static String? validateManual({
    required String dept,
    required String nom,
    required String contact,
    String localite = '',
    String message = '',
  }) {
    if (departmentTemplate(dept) == null) return 'Choisissez le département.';
    if (nom.trim().length < 2) return 'Indiquez le nom de la personne.';
    if (nom.trim().length > 95) return 'Le nom est trop long.';
    if (!ContactInfo.isValid(contact)) return 'Indiquez un numéro de téléphone ou une adresse e-mail valide.';
    if (contact.trim().length > 150) return 'Le contact est trop long.';
    if (localite.trim().length > 120) return 'La localité est trop longue.';
    if (message.trim().length > 600) return 'Le message est trop long (600 caractères au plus).';
    return null;
  }
}
