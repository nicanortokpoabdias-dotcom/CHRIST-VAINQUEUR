/// Un contact saisi à la main ou reçu d'un visiteur (numéro de téléphone ou
/// adresse e-mail) et les actions que l'on peut en tirer : appeler, envoyer un
/// SMS, écrire sur WhatsApp, écrire un e-mail.
class ContactInfo {
  const ContactInfo(this.raw);

  final String raw;

  /// Même contrôle que sur le site : une adresse e-mail plausible, ou un numéro
  /// de 7 à 16 chiffres (espaces, points, tirets, parenthèses et « + » admis).
  static bool isValid(String raw) {
    final text = raw.trim();
    if (RegExp(r'^[^\s@<>:]+@[^\s@<>:]+\.[^\s@<>:]+$').hasMatch(text)) return true;
    if (!RegExp(r'^\+?[\d ().-]+$').hasMatch(text)) return false;
    final digits = text.replaceAll(RegExp(r'\D'), '').length;
    return digits >= 7 && digits <= 16;
  }

  bool get isEmail => raw.contains('@');

  /// Numéro au format international (+229…), ou null si le contact est un
  /// e-mail ou ne ressemble pas à un numéro. Depuis la réforme de la
  /// numérotation du Bénin, les numéros ont 10 chiffres et commencent par 01
  /// (ex. +229 01 97 12 34 56) : les anciens numéros à 8 chiffres reçoivent
  /// ce 01.
  String? get phoneInternational {
    if (isEmail) return null;
    final text = raw.trim();
    var digits = text.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 7) return null;
    var international = text.startsWith('+');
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

  /// Lien « mailto: » : l'objet est encodé avec %20 (et non « + », que
  /// certaines messageries afficheraient tel quel).
  Uri? emailUri({String? subject}) {
    if (!isEmail) return null;
    return Uri(
      scheme: 'mailto',
      path: raw.trim(),
      query: subject == null ? null : 'subject=${Uri.encodeComponent(subject)}',
    );
  }

  /// Lien WhatsApp (uniquement pour un numéro au format international).
  Uri? get whatsappUri {
    final phone = phoneInternational;
    if (phone == null || !phone.startsWith('+')) return null;
    return Uri.https('wa.me', '/${phone.substring(1)}');
  }
}
