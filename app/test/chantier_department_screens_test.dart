// Vérifie que les écrans d'administration du chantier et des départements
// s'affichent sans erreur de mise en page sur un téléphone étroit, et que leurs
// contrôles refusent les saisies incomplètes — sans toucher à Firebase.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:christ_vainqueur_app/admin/add_department_request_screen.dart';
import 'package:christ_vainqueur_app/admin/chantier_post_screen.dart';
import 'package:christ_vainqueur_app/admin/department_edit_screen.dart';
import 'package:christ_vainqueur_app/models/department.dart';

Future<void> _pumpOnPhone(WidgetTester tester, Widget home) async {
  tester.view.physicalSize = const Size(360, 4200); // téléphone étroit, assez haut pour tout voir
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: home));
  await tester.pump();
}

void main() {
  setUpAll(() => initializeDateFormatting('fr_FR'));

  testWidgets('publication du chantier : titre obligatoire, « Terminée » met 100 %', (tester) async {
    await _pumpOnPhone(tester, const ChantierPostScreen());
    expect(find.text('Publier une mise à jour'), findsOneWidget); // titre de l'écran
    expect(find.text('Publier sur le site'), findsOneWidget);

    await tester.tap(find.text('Publier sur le site'));
    await tester.pump();
    expect(find.text('Le titre doit faire au moins 3 caractères.'), findsOneWidget);

    // État « Terminée » : le pourcentage se règle tout seul.
    await tester.tap(find.text('En cours').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terminée').last);
    await tester.pumpAndSettle();
    expect(find.text('100'), findsOneWidget);
    expect(find.textContaining('100 % s’affiche automatiquement'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('fiche de département : responsables et horaires, ajout et refus d’un nom vide', (tester) async {
    final department = Department.fromMap('francais', {
      'mission': 'Chanter la louange.',
      'responsables': [
        {'nom': 'Adolphe Bio', 'role': 'Chef de chorale', 'contact': '01 97 12 34 56', 'photo': 'https://exemple.org/photo.jpg'},
      ],
      'agenda': [
        {'type': 'Répétition', 'jour': 'Samedi', 'heure': '16:30', 'frequence': 'Chaque semaine', 'lieu': 'Salle principale'},
      ],
    });
    await _pumpOnPhone(tester, DepartmentEditScreen(department: department));

    expect(find.text('Chorale française'), findsOneWidget);
    expect(find.text('Chanter la louange.'), findsOneWidget);
    expect(find.text('Responsable 1'), findsOneWidget);
    expect(find.text('Adolphe Bio'), findsOneWidget);
    expect(find.text('Ce numéro est sur WhatsApp'), findsOneWidget);
    expect(find.text('Horaire 1'), findsOneWidget);
    expect(find.text('16 h 30'), findsOneWidget);
    expect(find.text('Copier le lien de ce département'), findsOneWidget);

    await tester.tap(find.text('Ajouter un responsable'));
    await tester.pump();
    expect(find.text('Responsable 2'), findsOneWidget);
    await tester.tap(find.text('Ajouter un horaire'));
    await tester.pump();
    expect(find.text('Horaire 2'), findsOneWidget);

    // Le nouveau responsable n'a pas de nom : l'enregistrement est refusé.
    await tester.tap(find.text('Enregistrer la fiche'));
    await tester.pump();
    expect(find.text('Indiquez le nom de chaque responsable.'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('ajout d’une inscription à la main : département et contact obligatoires', (tester) async {
    await _pumpOnPhone(tester, const AddDepartmentRequestScreen());
    await tester.tap(find.text('Ajouter à la boîte'));
    await tester.pump();
    expect(find.text('Choisissez le département.'), findsOneWidget);
    for (final day in weekDays) {
      expect(find.text(day), findsOneWidget);
    }
    expect(tester.takeException(), isNull);
  });
}
