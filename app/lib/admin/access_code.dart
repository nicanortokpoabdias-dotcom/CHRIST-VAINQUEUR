/// Met en forme le code de la boîte de réception saisi par l'administrateur :
/// majuscules, sans espaces ni tirets superflus, puis regroupé par 4
/// caractères (« K7TQ-4MXD-9HRB ») quand il compte 12 caractères.
String normalizeAccessCode(String input) {
  final clean = input.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');
  if (clean.length != 12) return clean;
  return '${clean.substring(0, 4)}-${clean.substring(4, 8)}-${clean.substring(8)}';
}
