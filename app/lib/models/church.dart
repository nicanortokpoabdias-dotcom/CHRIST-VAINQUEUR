import 'package:cloud_firestore/cloud_firestore.dart';

/// Limites du Bénin (mêmes que sur le site web) : un repère hors de cette
/// zone est refusé.
const double beninMinLat = 6.1;
const double beninMaxLat = 12.6;
const double beninMinLon = 0.65;
const double beninMaxLon = 3.95;

bool isInBenin(double lat, double lon) =>
    lat >= beninMinLat && lat <= beninMaxLat && lon >= beninMinLon && lon <= beninMaxLon;

/// Départements du Bénin (code utilisé dans la base → nom affiché).
const Map<String, String> beninDepartments = {
  'AL': 'Alibori',
  'AK': 'Atacora',
  'AQ': 'Atlantique',
  'BO': 'Borgou',
  'CL': 'Collines',
  'CF': 'Couffo',
  'DO': 'Donga',
  'LI': 'Littoral',
  'MO': 'Mono',
  'OU': 'Ouémé',
  'PL': 'Plateau',
  'ZO': 'Zou',
};

/// Minuscules sans accents ni espaces superflus, pour comparer des noms.
String foldText(String text) => text
    .toLowerCase()
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[àâä]'), 'a')
    .replaceAll(RegExp('[ôö]'), 'o')
    .replaceAll(RegExp('[îï]'), 'i')
    .replaceAll(RegExp('[ûü]'), 'u')
    .replaceAll('ç', 'c')
    .trim();

/// Code d'un département à partir de son nom (sans tenir compte de la casse
/// ni des accents), ou null.
String? departmentCodeFromName(String name) {
  final wanted = foldText(name);
  if (wanted.isEmpty) return null;
  for (final entry in beninDepartments.entries) {
    if (foldText(entry.value) == wanted) return entry.key;
  }
  return null;
}

/// Extrait une latitude / longitude d'un texte collé : « 7.1816, 2.0696 »,
/// « 7,1816 2,0696 », ou un lien Google Maps (`@7.18,2.07`, `q=7.18,2.07`,
/// `!3d7.18!4d2.07`). Retourne null si rien d'exploitable.
({double lat, double lon})? parseCoordinates(String input) {
  final text = input.trim();
  if (text.isEmpty) return null;

  final dataForm = RegExp(r'!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)').firstMatch(text);
  if (dataForm != null) {
    return (lat: double.parse(dataForm.group(1)!), lon: double.parse(dataForm.group(2)!));
  }

  final pair = RegExp(r'(-?\d{1,2}\.\d+)\s*[,;\s]\s*(-?\d{1,3}\.\d+)');
  var match = pair.firstMatch(text);
  if (match == null) {
    // Virgules décimales (« 7,1816 2,0696 ») : on les remplace par des points.
    final dotted = text.replaceAllMapped(RegExp(r'(\d),(\d)'), (m) => '${m[1]}.${m[2]}');
    match = pair.firstMatch(dotted);
  }
  if (match == null) return null;
  return (lat: double.parse(match.group(1)!), lon: double.parse(match.group(2)!));
}

/// Lien Google Maps qui affiche un point précis.
Uri mapsSearchUri(double lat, double lon) =>
    Uri.https('www.google.com', '/maps/search/', {'api': '1', 'query': '$lat,$lon'});

/// Un lieu de prière de l'annuaire (collection `churches`). Le site web lit
/// cette collection pour sa carte ; s'il n'y en a pas, il utilise la liste
/// intégrée aux 66 églises d'origine.
class Church {
  const Church({
    required this.id,
    required this.name,
    required this.commune,
    required this.dept,
    required this.lat,
    required this.lon,
    this.repere = '',
    this.scope = '',
    this.centerLat,
    this.centerLon,
    this.ordre = 0,
    this.active = true,
  });

  final String id;
  final String name;

  /// Commune (ex. « Bohicon »).
  final String commune;

  /// Code du département (ex. « ZO »).
  final String dept;
  final double lat;
  final double lon;

  /// Indication d'itinéraire (« Von de la pharmacie Goho. »).
  final String repere;

  /// Secteur / autre nom utilisé pour la recherche et affiché sous le nom.
  final String scope;

  /// Centre de la commune (sert à la carte).
  final double? centerLat;
  final double? centerLon;
  final int ordre;

  /// Faux = masqué sur le site (sans supprimer la fiche).
  final bool active;

  String get departmentName => beninDepartments[dept] ?? dept;

  factory Church.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) =>
      Church.fromMap(doc.id, doc.data() ?? const {});

  factory Church.fromMap(String id, Map<String, dynamic> data) {
    String text(String key) => (data[key] as String?)?.trim() ?? '';
    return Church(
      id: id,
      name: text('name'),
      commune: text('commune'),
      dept: text('dept'),
      lat: (data['lat'] as num?)?.toDouble() ?? 0,
      lon: (data['lon'] as num?)?.toDouble() ?? 0,
      repere: text('repere'),
      scope: text('scope'),
      centerLat: (data['centerLat'] as num?)?.toDouble(),
      centerLon: (data['centerLon'] as num?)?.toDouble(),
      ordre: (data['ordre'] as num?)?.toInt() ?? 0,
      active: data['active'] as bool? ?? true,
    );
  }

  /// Champs écrits dans Firestore (le service ajoute `updatedAt`).
  Map<String, dynamic> toMap() => {
        'name': name,
        'commune': commune,
        'dept': dept,
        'lat': lat,
        'lon': lon,
        'repere': repere,
        'scope': scope,
        'centerLat': centerLat ?? lat,
        'centerLon': centerLon ?? lon,
        'ordre': ordre,
        'active': active,
      };

  Church copyWith({
    String? name,
    String? commune,
    String? dept,
    double? lat,
    double? lon,
    String? repere,
    String? scope,
    double? centerLat,
    double? centerLon,
    int? ordre,
    bool? active,
  }) {
    return Church(
      id: id,
      name: name ?? this.name,
      commune: commune ?? this.commune,
      dept: dept ?? this.dept,
      lat: lat ?? this.lat,
      lon: lon ?? this.lon,
      repere: repere ?? this.repere,
      scope: scope ?? this.scope,
      centerLat: centerLat ?? this.centerLat,
      centerLon: centerLon ?? this.centerLon,
      ordre: ordre ?? this.ordre,
      active: active ?? this.active,
    );
  }

  Uri get mapUri => mapsSearchUri(lat, lon);
}
