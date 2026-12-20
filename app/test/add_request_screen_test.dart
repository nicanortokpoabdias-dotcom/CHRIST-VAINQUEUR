// Vérifie que l'écran « Ajouter une demande » remplit le formulaire à partir
// d'un SMS collé, sans toucher à Firebase.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:christ_vainqueur_app/admin/add_request_screen.dart';

const _sms = '''Christ Vainqueur • Demande d’implantation
Localité — Bohicon · Zou
Repère — https://www.google.com/maps?q=7.178321,2.066789
Proposition — Lieu repéré
Lieu — Salle
Capacité — Plus de 100 personnes
Soutien — Matériel
Nom — Jean Dupont
Contact — 01 97 12 34 56
Mot complémentaire — Dieu vous bénisse.''';

void main() {
  testWidgets('le SMS collé remplit les champs du formulaire', (tester) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: AddRequestScreen()));

    await tester.enterText(find.widgetWithText(TextField, 'Texte du SMS (ou collez-le ici)'), _sms);
    await tester.tap(find.text('Remplir à partir du texte'));
    await tester.pump();

    expect(find.text('Jean Dupont'), findsOneWidget);
    expect(find.text('01 97 12 34 56'), findsOneWidget);
    expect(find.text('Bohicon'), findsOneWidget);
    expect(find.text('Dieu vous bénisse.'), findsOneWidget);
    expect(find.text('7.178321, 2.066789'), findsOneWidget);
    // Listes déroulantes : la valeur choisie est affichée.
    expect(find.text('Zou'), findsOneWidget);
    expect(find.text('Lieu repéré'), findsOneWidget);
    expect(find.text('Salle'), findsOneWidget);
    expect(find.text('Plus de 100'), findsOneWidget);
    expect(find.text('Oui'), findsOneWidget);
    expect(find.text('Matériel'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('enregistrer sans nom ni contact est refusé avec un message', (tester) async {
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const MaterialApp(home: AddRequestScreen()));
    await tester.tap(find.text('Enregistrer dans la boîte de réception'));
    await tester.pump();

    expect(find.textContaining('obligatoires'), findsOneWidget);
  });
}
