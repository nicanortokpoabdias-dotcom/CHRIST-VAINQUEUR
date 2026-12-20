import 'package:cloud_firestore/cloud_firestore.dart';

import 'church.dart';

/// Demande « Je veux une église dans ma localité » envoyée depuis le site web
/// (collection Firestore `churchRequests`). Seule l'administration de
/// l'application peut la lire (voir `firebase/firestore.rules`).
class ChurchRequest {
  const ChurchRequest({
    required this.id,
    required this.nom,
    required this.contact,
    required this.ville,
    required this.departement,
    this.latitude,
    this.longitude,
    this.lieu = '',
    this.typeLieu = '',
    this.capacite = '',
    this.soutien = '',
    this.aide = '',
    this.message = '',
    this.statut = statutNouvelle,
    this.source = sourceSite,
    this.createdAt,
  });

  static const statutNouvelle = 'nouvelle';
  static const statutTraitee = 'traitee';
  static const sourceSite = 'site';
  static const sourceSms = 'sms';
  static const sourceManuel = 'manuel';

  final String id;
  final String nom;
  final String contact;
  final String ville;
  final String departement;
  final double? latitude;
  final double? longitude;

  /// « Secteur souhaité », « Lieu repéré » ou « Lieu à mettre à disposition ».
  final String lieu;
  final String typeLieu;
  final String capacite;

  /// « Oui », « Non » ou « À discuter », puis le détail dans [aide].
  final String soutien;
  final String aide;
  final String message;
  final String statut;

  /// D'où vient la demande : `site`, `sms` (SMS collé) ou `manuel`.
  final String source;
  final DateTime? createdAt;

  factory ChurchRequest.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) =>
      ChurchRequest.fromMap(doc.id, doc.data() ?? const {});

  factory ChurchRequest.fromMap(String id, Map<String, dynamic> data) {
    String text(String key) => (data[key] as String?)?.trim() ?? '';
    final created = data['createdAt'];
    return ChurchRequest(
      id: id,
      nom: text('nom'),
      contact: text('contact'),
      ville: text('ville'),
      departement: text('deptName'),
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      lieu: text('lieu'),
      typeLieu: text('typeLieu'),
      capacite: text('capacite'),
      soutien: text('soutien'),
      aide: text('aide'),
      message: text('message'),
      statut: text('statut').isEmpty ? statutNouvelle : text('statut'),
      source: text('source').isEmpty ? sourceSite : text('source'),
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }

  /// Analyse le texte reçu par SMS depuis le site (même présentation que le
  /// résumé « Votre demande est prête » : « Libellé — valeur » sur chaque
  /// ligne). Les champs absents restent vides ; l'identifiant est vide.
  static ChurchRequest parseSms(String text) {
    const keys = {'localite', 'repere', 'proposition', 'lieu', 'capacite', 'soutien', 'nom', 'contact', 'mot complementaire'};
    final values = <String, String>{};
    String? lastKey;
    for (final rawLine in text.split(RegExp(r'\r?\n'))) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;
      final match = RegExp(r'^(.{2,30}?)\s*[—–-]\s+(.*)$').firstMatch(line);
      if (match != null) {
        final key = foldText(match.group(1)!);
        if (keys.contains(key)) {
          values[key] = match.group(2)!.trim();
          lastKey = key;
          continue;
        }
      }
      // Suite d'un message complémentaire écrit sur plusieurs lignes.
      if (lastKey == 'mot complementaire') values['mot complementaire'] = '${values['mot complementaire']}\n$line';
    }

    final localite = (values['localite'] ?? '').split('·').map((part) => part.trim()).toList();
    final coords = parseCoordinates(values['repere'] ?? '');
    final capacite = (values['capacite'] ?? '').replaceFirst(RegExp(r'\s*personnes?\s*$', caseSensitive: false), '').trim();

    final supportRaw = values['soutien'] ?? '';
    final supportKey = foldText(supportRaw);
    var soutien = '';
    var aide = '';
    if (supportRaw.isNotEmpty) {
      if (supportKey == 'oui') {
        soutien = 'Oui';
      } else if (supportKey == 'non') {
        soutien = 'Non';
      } else if (supportKey == 'a discuter' || supportKey.contains('discuter')) {
        soutien = 'À discuter';
      } else {
        soutien = 'Oui';
        aide = supportRaw;
      }
    }

    return ChurchRequest(
      id: '',
      nom: values['nom'] ?? '',
      contact: values['contact'] ?? '',
      ville: localite.isNotEmpty ? localite.first : '',
      departement: localite.length > 1 ? localite[1] : '',
      latitude: coords?.lat,
      longitude: coords?.lon,
      lieu: values['proposition'] ?? '',
      typeLieu: values['lieu'] ?? '',
      capacite: capacite,
      soutien: soutien,
      aide: aide,
      message: values['mot complementaire'] ?? '',
    );
  }

  /// Document à écrire pour une demande ajoutée à la main par l'administration
  /// (`source` : « sms » ou « manuel »). L'heure est fixée par le serveur.
  Map<String, dynamic> toNewDocument({required String source}) => {
        'dept': departmentCodeFromName(departement) ?? '',
        'deptName': departement,
        'ville': ville,
        'localite': localite,
        if (latitude != null) 'latitude': latitude,
        if (longitude != null) 'longitude': longitude,
        'lieu': lieu,
        'typeLieu': typeLieu,
        'capacite': capacite,
        'soutien': soutien,
        'aide': aide,
        'nom': nom,
        'contact': contact,
        'message': message,
        'accord': true,
        'statut': statutNouvelle,
        'source': source,
        'createdAt': FieldValue.serverTimestamp(),
      };

  bool get isNew => statut != statutTraitee;

  String get sourceLabel => switch (source) {
        sourceSms => 'Reçue par SMS',
        sourceManuel => 'Ajoutée à la main',
        _ => 'Envoyée depuis le site',
      };

  /// « Bohicon · Zou »
  String get localite => [ville, departement].where((p) => p.isNotEmpty).join(' · ');

  bool get contactIsEmail => contact.contains('@');

  /// Résumé du lieu proposé : « Lieu repéré · Terrain · 30 à 100 personnes ».
  String get proposition {
    final people = capacite.isEmpty
        ? ''
        : (capacite == 'À déterminer' ? 'Capacité à déterminer' : '$capacite personnes');
    return [lieu, typeLieu, people].where((p) => p.isNotEmpty).join(' · ');
  }

  /// « Oui : Prière, Matériel » / « Non » / « À discuter ».
  String get soutienResume => aide.isEmpty ? soutien : '$soutien : $aide';

  /// Numéro au format international (+229…), ou null si le contact est un e-mail
  /// ou ne ressemble pas à un numéro. Depuis la réforme de la numérotation du
  /// Bénin, les numéros ont 10 chiffres et commencent par 01 (ex. +229 01 97
  /// 12 34 56) : les anciens numéros à 8 chiffres reçoivent ce 01.
  String? get phoneInternational {
    if (contactIsEmail) return null;
    final raw = contact.trim();
    var digits = raw.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 7) return null;
    var international = raw.startsWith('+');
    if (digits.startsWith('00')) {
      digits = digits.substring(2);
      international = true;
    }
    if (!international) {
      if (digits.length == 8) return '+22901$digits';
      if (digits.length == 10 && digits.startsWith('01')) return '+229$digits';
      if (digits.startsWith('229') && (digits.length == 11 || digits.length == 13)) {
        international = true;
      } else {
        return digits; // autre numéro : tel quel
      }
    }
    if (digits.startsWith('229') && digits.length == 11) return '+22901${digits.substring(3)}';
    return '+$digits';
  }

  Uri? get callUri => phoneInternational == null ? null : Uri(scheme: 'tel', path: phoneInternational);

  Uri? get smsUri => phoneInternational == null ? null : Uri(scheme: 'sms', path: phoneInternational);

  /// Lien « mailto: » : l'objet est encodé avec %20 (et non « + », que certaines
  /// messageries afficheraient tel quel).
  Uri? get emailUri => contactIsEmail
      ? Uri(
          scheme: 'mailto',
          path: contact,
          query: 'subject=${Uri.encodeComponent('Votre demande d’église Christ Vainqueur')}',
        )
      : null;

  /// Lien WhatsApp (uniquement pour un numéro au format international).
  Uri? get whatsappUri {
    final phone = phoneInternational;
    if (phone == null || !phone.startsWith('+')) return null;
    return Uri.https('wa.me', '/${phone.substring(1)}');
  }

  Uri? get mapUri {
    if (latitude == null || longitude == null) return null;
    return mapsSearchUri(latitude!, longitude!);
  }
}
