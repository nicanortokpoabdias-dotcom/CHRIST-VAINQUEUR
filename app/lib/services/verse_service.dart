import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/daily_verse.dart';

/// Banque de versets embarquée dans l'application (Louis Segond 1910, domaine
/// public) : le verset du jour change tout seul chaque jour, sans aucune
/// intervention et même sans connexion internet.
class VerseService {
  VerseService._();
  static final VerseService instance = VerseService._();

  static const _asset = 'assets/data/verses.json';
  // Jour de référence de la rotation : le verset affiché ne dépend que de la
  // date, donc il est identique sur tous les téléphones le même jour.
  static final _epoch = DateTime.utc(2024, 1, 1);

  List<({String reference, String text})> _rotation = const [];
  Map<String, ({String reference, String text})> _featured = const {};
  Future<void>? _loading;

  /// Charge la banque (une seule fois). Sans effet si déjà chargée.
  Future<void> ensureLoaded() => _loading ??= _load();

  Future<void> _load() async {
    final raw = await rootBundle.loadString(_asset);
    final data = jsonDecode(raw) as Map<String, dynamic>;

    ({String reference, String text}) parse(dynamic e) {
      final map = e as Map<String, dynamic>;
      return (reference: map['reference'] as String, text: map['text'] as String);
    }

    _rotation = (data['verses'] as List<dynamic>).map(parse).toList();
    _featured = {
      for (final entry in (data['featured'] as Map<String, dynamic>).entries) entry.key: parse(entry.value),
    };
  }

  /// Verset du [date] : un verset "de fête" les jours spéciaux (1er janvier,
  /// veille de Noël, Noël, 31 décembre), sinon la rotation de la banque.
  DailyVerse verseFor(DateTime date) {
    if (_rotation.isEmpty) return DailyVerse.fallback();

    final key = '${_two(date.month)}-${_two(date.day)}';
    final featured = _featured[key];
    if (featured != null) {
      return DailyVerse(reference: featured.reference, text: featured.text, date: date);
    }

    final dayNumber = DateTime.utc(date.year, date.month, date.day).difference(_epoch).inDays;
    final verse = _rotation[dayNumber % _rotation.length];
    return DailyVerse(reference: verse.reference, text: verse.text, date: date);
  }

  static String _two(int n) => n.toString().padLeft(2, '0');
}
