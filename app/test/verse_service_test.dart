// Vérifie la banque de versets embarquée et la rotation automatique par date.
import 'package:flutter_test/flutter_test.dart';

import 'package:christ_vainqueur_app/services/verse_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final service = VerseService.instance;

  setUpAll(() async {
    await service.ensureLoaded();
  });

  test('une même date donne toujours le même verset', () {
    final a = service.verseFor(DateTime(2027, 3, 14, 8));
    final b = service.verseFor(DateTime(2027, 3, 14, 22, 30));
    expect(a.reference, b.reference);
    expect(a.text, b.text);
  });

  test('chaque jour d’une année entière a son propre verset (normale et bissextile)', () {
    for (final (year, days) in [(2027, 365), (2028, 366)]) {
      final seen = <String>{};
      var date = DateTime(year, 1, 1);
      for (var i = 0; i < days; i++) {
        final verse = service.verseFor(date);
        expect(verse.text.trim(), isNotEmpty);
        expect(verse.reference.trim(), isNotEmpty);
        seen.add(verse.reference);
        date = date.add(const Duration(days: 1));
      }
      expect(seen.length, days, reason: 'année $year : un verset différent chaque jour');
    }
  });

  test('deux jours consécutifs ont des versets différents', () {
    var date = DateTime(2026, 12, 17);
    for (var i = 0; i < 800; i++) {
      final today = service.verseFor(date);
      final tomorrow = service.verseFor(date.add(const Duration(days: 1)));
      expect(today.reference == tomorrow.reference, isFalse, reason: 'jour $date');
      date = date.add(const Duration(days: 1));
    }
  });

  test('versets spéciaux : Nouvel An, veille de Noël, Noël, 31 décembre', () {
    expect(service.verseFor(DateTime(2027, 1, 1)).reference, 'Ésaïe 43:19');
    expect(service.verseFor(DateTime(2026, 12, 24)).reference, 'Matthieu 1:23');
    expect(service.verseFor(DateTime(2026, 12, 25)).reference, 'Luc 2:10-11');
    expect(service.verseFor(DateTime(2026, 12, 31)).reference, 'Lamentations 3:22-23');
  });

  test('les versets spéciaux ne reviennent pas dans la rotation normale', () {
    final special = {'Ésaïe 43:19', 'Matthieu 1:23', 'Luc 2:10-11', 'Lamentations 3:22-23'};
    var date = DateTime(2027, 2, 1);
    for (var i = 0; i < 360; i++) {
      final isSpecialDay = (date.month == 12 && (date.day == 24 || date.day == 25 || date.day == 31)) ||
          (date.month == 1 && date.day == 1);
      if (!isSpecialDay) {
        expect(special.contains(service.verseFor(date).reference), isFalse, reason: '$date');
      }
      date = date.add(const Duration(days: 1));
    }
  });
}
