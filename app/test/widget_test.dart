// Tests d'interface : bandeau du verset, écran d'accueil animé, liens sociaux.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:christ_vainqueur_app/models/daily_verse.dart';
import 'package:christ_vainqueur_app/theme/app_theme.dart';
import 'package:christ_vainqueur_app/widgets/social_links_row.dart';
import 'package:christ_vainqueur_app/widgets/splash_gate.dart';
import 'package:christ_vainqueur_app/widgets/verse_banner.dart';

Widget _app(Widget child) => MaterialApp(theme: AppTheme.light, home: Scaffold(body: child));

void main() {
  setUpAll(() async {
    await initializeDateFormatting('fr_FR', null);
  });

  testWidgets('Le bandeau affiche le verset et sa référence', (tester) async {
    final verse = DailyVerse(reference: 'Jean 3:16', text: 'Car Dieu a tant aimé le monde.', date: DateTime(2027, 5, 4));

    await tester.pumpWidget(_app(VerseBanner(verse: verse)));
    await tester.pump(const Duration(milliseconds: 700));

    expect(find.text('VERSET DU JOUR'), findsOneWidget);
    expect(find.text('— Jean 3:16'), findsOneWidget);
    expect(find.textContaining('Car Dieu a tant aimé le monde.'), findsOneWidget);
    expect(find.text('mardi 4 mai'), findsOneWidget);
  });

  testWidgets('Le bandeau change de verset en douceur', (tester) async {
    final first = DailyVerse(reference: 'Jean 3:16', text: 'Premier verset.', date: DateTime(2027, 5, 4));
    final second = DailyVerse(reference: 'Psaume 23:1', text: 'Second verset.', date: DateTime(2027, 5, 5));

    await tester.pumpWidget(_app(VerseBanner(verse: first)));
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pumpWidget(_app(VerseBanner(verse: second)));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 900));

    expect(find.text('— Psaume 23:1'), findsOneWidget);
    expect(find.text('— Jean 3:16'), findsNothing);
  });

  testWidgets('Les trois réseaux sociaux sont proposés', (tester) async {
    await tester.pumpWidget(_app(const SocialLinksRow()));
    await tester.pump(const Duration(milliseconds: 900));

    expect(find.text('YouTube'), findsOneWidget);
    expect(find.text('TikTok'), findsOneWidget);
    expect(find.text('Facebook'), findsOneWidget);
  });

  testWidgets('L’écran de démarrage anime le logo puis laisse place à l’application', (tester) async {
    await tester.pumpWidget(_app(const SplashGate(child: Text('APPLICATION'))));
    // Le logo est décodé (vraie entrée/sortie) avant le démarrage de l'animation.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 600)));
    await tester.pump();

    await tester.pump(const Duration(milliseconds: 900));
    expect(find.text('CHRIST VAINQUEUR'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2000));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('CHRIST VAINQUEUR'), findsNothing);
    expect(find.text('APPLICATION'), findsOneWidget);
  });
}
