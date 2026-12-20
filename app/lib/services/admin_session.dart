import 'package:flutter/foundation.dart';

import 'firestore_service.dart';

/// Session « sécurisée » de cet appareil.
///
/// La boîte de réception des demandes et l'annuaire des églises sont protégés
/// par les règles Firestore : ils ne s'ouvrent qu'après la saisie, une seule
/// fois par téléphone, du code de la boîte de réception (voir
/// `firebase/firestore.rules`). Cette classe mémorise le résultat pour que
/// tous les onglets concernés réagissent ensemble.
class AdminSession extends ChangeNotifier {
  AdminSession._();

  static final AdminSession instance = AdminSession._();

  bool? _unlocked;
  bool _checking = false;

  /// Vrai ou faux une fois la vérification faite ; null tant qu'elle n'a pas eu lieu.
  bool? get unlocked => _unlocked;

  /// Lance la vérification une seule fois (sans effet si déjà faite ou en cours).
  void ensureChecked() {
    if (_unlocked != null || _checking) return;
    refresh();
  }

  Future<void> refresh() async {
    _checking = true;
    bool value;
    try {
      value = await FirestoreService.instance.hasAdminSession();
    } catch (_) {
      value = false;
    }
    _checking = false;
    _set(value);
  }

  /// Tente de déverrouiller avec [code] (déjà mis en forme). Retourne false si
  /// le code est refusé ; une exception signale un problème de connexion.
  Future<bool> unlock(String code) async {
    final ok = await FirestoreService.instance.unlockInbox(code);
    if (ok) _set(true);
    return ok;
  }

  /// Reverrouille cet appareil. Lève une exception si la session n'a pas pu
  /// être supprimée (connexion).
  Future<void> lock() async {
    await FirestoreService.instance.lockInbox();
    _set(false);
  }

  /// Appelé quand Firestore refuse une lecture : la session n'est plus valable.
  void markLocked() => _set(false);

  void _set(bool value) {
    if (_unlocked == value) return;
    _unlocked = value;
    notifyListeners();
  }
}
