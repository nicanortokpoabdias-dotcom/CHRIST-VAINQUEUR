// Vérifie l'analyse des demandes (SMS collé), les numéros de téléphone, les
// coordonnées GPS et l'annuaire des 66 églises intégré à l'application.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:christ_vainqueur_app/admin/access_code.dart';
import 'package:christ_vainqueur_app/models/church.dart';
import 'package:christ_vainqueur_app/models/church_request.dart';

/// Texte exact produit par le site (fonction `prepareRequest`).
const _smsFromSite = '''Christ Vainqueur • Demande d’implantation
Localité — Bohicon · Zou
Repère — https://www.google.com/maps?q=7.178321,2.066789
Proposition — Lieu à mettre à disposition
Lieu — Terrain
Capacité — 30 à 100 personnes
Soutien — Prière, Matériel
Nom — Jean Dupont
Contact — 01 97 12 34 56
Mot complémentaire — Bonjour.
Merci beaucoup.''';

ChurchRequest _request({String contact = '01 97 12 34 56'}) => ChurchRequest(
      id: 'abc',
      nom: 'Jean',
      contact: contact,
      ville: 'Bohicon',
      departement: 'Zou',
    );

void main() {
  group('parseCoordinates', () {
    test('décimales avec point ou virgule', () {
      expect(parseCoordinates('7.1816, 2.0696'), (lat: 7.1816, lon: 2.0696));
      expect(parseCoordinates('7,1816 2,0696'), (lat: 7.1816, lon: 2.0696));
      expect(parseCoordinates('  7.1816;2.0696 '), (lat: 7.1816, lon: 2.0696));
    });

    test('liens Google Maps', () {
      expect(parseCoordinates('https://www.google.com/maps?q=7.178321,2.066789'), (lat: 7.178321, lon: 2.066789));
      expect(parseCoordinates('https://www.google.com/maps/@7.2012,2.0813,17z'), (lat: 7.2012, lon: 2.0813));
      expect(
        parseCoordinates('https://www.google.com/maps/place/X/data=!3d7.1851!4d2.0712'),
        (lat: 7.1851, lon: 2.0712),
      );
    });

    test('texte sans coordonnées', () {
      expect(parseCoordinates(''), isNull);
      expect(parseCoordinates('près du marché'), isNull);
    });

    test('limites du Bénin', () {
      expect(isInBenin(7.18, 2.07), isTrue);
      expect(isInBenin(48.85, 2.35), isFalse); // Paris
      expect(isInBenin(7.18, 12.0), isFalse);
    });
  });

  group('ChurchRequest.parseSms', () {
    test('lit un SMS complet envoyé par le site', () {
      final r = ChurchRequest.parseSms(_smsFromSite);
      expect(r.nom, 'Jean Dupont');
      expect(r.contact, '01 97 12 34 56');
      expect(r.ville, 'Bohicon');
      expect(r.departement, 'Zou');
      expect(r.latitude, 7.178321);
      expect(r.longitude, 2.066789);
      expect(r.lieu, 'Lieu à mettre à disposition');
      expect(r.typeLieu, 'Terrain');
      expect(r.capacite, '30 à 100');
      expect(r.soutien, 'Oui');
      expect(r.aide, 'Prière, Matériel');
      expect(r.message, 'Bonjour.\nMerci beaucoup.');
      expect(r.proposition, 'Lieu à mettre à disposition · Terrain · 30 à 100 personnes');
      expect(r.soutienResume, 'Oui : Prière, Matériel');
    });

    test('secteur souhaité sans lieu précis, soutien refusé, capacité à déterminer', () {
      final r = ChurchRequest.parseSms('''Localité — Saclo · Collines
Repère — https://www.google.com/maps?q=7.9,2.2
Proposition — Secteur souhaité
Capacité — À déterminer
Soutien — Non
Nom — Marie
Contact — marie@example.com''');
      expect(r.ville, 'Saclo');
      expect(r.departement, 'Collines');
      expect(r.lieu, 'Secteur souhaité');
      expect(r.typeLieu, '');
      expect(r.capacite, 'À déterminer');
      expect(r.soutien, 'Non');
      expect(r.aide, '');
      expect(r.contactIsEmail, isTrue);
      expect(r.emailUri?.scheme, 'mailto');
      expect(r.emailUri.toString(), startsWith('mailto:marie@example.com?subject=Votre%20demande'));
      expect(r.callUri, isNull);
      expect(r.proposition, 'Secteur souhaité · Capacité à déterminer');
    });

    test('« À discuter » et accents ignorés dans les libellés', () {
      final r = ChurchRequest.parseSms('Localite - Zakpota · Zou\nSoutien - A discuter\nNom - Paul\nContact - 0191222323');
      expect(r.ville, 'Zakpota');
      expect(r.soutien, 'À discuter');
      expect(r.aide, '');
    });

    test('un texte quelconque ne remplit rien', () {
      final r = ChurchRequest.parseSms('Bonjour, je voudrais une église chez moi.');
      expect(r.nom, '');
      expect(r.contact, '');
      expect(r.ville, '');
      expect(r.latitude, isNull);
    });
  });

  group('contact', () {
    test('numéro béninois à 10 chiffres, avec ou sans espaces', () {
      expect(_request().phoneInternational, '+2290197123456');
      expect(_request(contact: '0197123456').phoneInternational, '+2290197123456');
      expect(_request().callUri.toString(), 'tel:+2290197123456');
      expect(_request().smsUri.toString(), 'sms:+2290197123456');
      expect(_request().whatsappUri.toString(), 'https://wa.me/2290197123456');
    });

    test('ancien numéro à 8 chiffres et format international', () {
      expect(_request(contact: '97 12 34 56').phoneInternational, '+2290197123456');
      expect(_request(contact: '+229 01 97 12 34 56').phoneInternational, '+2290197123456');
      expect(_request(contact: '00229 0197123456').phoneInternational, '+2290197123456');
      expect(_request(contact: '+33 6 12 34 56 78').phoneInternational, '+33612345678');
      // Format international sans le 01 (ancienne écriture) et sans le « + »
      expect(_request(contact: '+229 97 12 34 56').phoneInternational, '+2290197123456');
      expect(_request(contact: '00229 97123456').phoneInternational, '+2290197123456');
      expect(_request(contact: '229 97 12 34 56').phoneInternational, '+2290197123456');
      expect(_request(contact: '229 01 97 12 34 56').phoneInternational, '+2290197123456');
    });

    test('contact inutilisable', () {
      expect(_request(contact: '12').phoneInternational, isNull);
      expect(_request(contact: '').callUri, isNull);
      expect(_request(contact: 'a@b.fr').phoneInternational, isNull);
    });
  });

  group('annuaire des églises', () {
    test('départements', () {
      expect(departmentCodeFromName('Zou'), 'ZO');
      expect(departmentCodeFromName('oueme'), 'OU');
      expect(departmentCodeFromName(' Ouémé '), 'OU');
      expect(departmentCodeFromName('Atlantide'), isNull);
    });

    test('fiche : lecture et écriture', () {
      final church = Church.fromMap('x', {
        'name': ' Église de Test ',
        'commune': 'Bohicon',
        'dept': 'ZO',
        'lat': 7,
        'lon': 2.07,
        'ordre': 3,
      });
      expect(church.name, 'Église de Test');
      expect(church.lat, 7.0);
      expect(church.active, isTrue);
      expect(church.departmentName, 'Zou');
      final map = church.toMap();
      expect(map['centerLat'], 7.0); // le centre reprend la position à défaut
      expect(map['ordre'], 3);
      expect(map.keys, containsAll(['name', 'commune', 'dept', 'lat', 'lon', 'repere', 'scope', 'active']));
    });

    test('fichier des 66 églises d’origine', () {
      final data = jsonDecode(File('assets/data/churches.json').readAsStringSync()) as Map<String, dynamic>;
      final items = (data['churches'] as List).cast<Map<String, dynamic>>();
      expect(items, hasLength(66));
      final ids = <String>{};
      final orders = <int>{};
      for (final item in items) {
        final church = Church.fromMap(item['id'] as String, item);
        expect(church.name, isNotEmpty, reason: '${church.id} sans nom');
        expect(church.commune, isNotEmpty, reason: '${church.id} sans commune');
        expect(beninDepartments, contains(church.dept), reason: '${church.id} : département inconnu');
        expect(isInBenin(church.lat, church.lon), isTrue, reason: '${church.id} hors du Bénin');
        expect(church.centerLat, isNotNull);
        expect(ids.add(church.id), isTrue, reason: 'identifiant en double : ${church.id}');
        expect(orders.add(church.ordre), isTrue, reason: 'ordre en double : ${church.ordre}');
        expect(RegExp(r'^[a-z0-9-]+$').hasMatch(church.id), isTrue, reason: church.id);
      }
    });
  });

  group('code de la boîte de réception', () {
    test('mise en forme tolérante', () {
      expect(normalizeAccessCode('k7tq-4mxd-9hrb'), 'K7TQ-4MXD-9HRB');
      expect(normalizeAccessCode(' K7TQ 4MXD 9HRB '), 'K7TQ-4MXD-9HRB');
      expect(normalizeAccessCode('k7tq4mxd9hrb'), 'K7TQ-4MXD-9HRB');
      expect(normalizeAccessCode('abc'), 'ABC');
      expect(normalizeAccessCode('   '), '');
    });
  });
}
