// Vérifie les modèles du grand chantier, des départements et des inscriptions :
// lecture tolérante des documents Firestore, tri du journal, validations,
// contacts (WhatsApp) et cohérence avec ce que lit le site.
import 'package:flutter_test/flutter_test.dart';

import 'package:christ_vainqueur_app/models/chantier.dart';
import 'package:christ_vainqueur_app/models/contact_info.dart';
import 'package:christ_vainqueur_app/models/department.dart';
import 'package:christ_vainqueur_app/models/department_request.dart';

Map<String, dynamic> _post({
  String id = 'a1',
  String phase = 'fondations',
  String jour = '2026-12-10',
  String etat = 'En cours',
  Object? taux = 35,
  int ts = 100,
  String? image,
}) =>
    {
      'id': id,
      'phase': phase,
      'jour': jour,
      'etat': etat,
      'taux': ?taux,
      'titre': 'Fouilles terminées',
      'bilan': 'Les fouilles sont achevées.',
      'ts': ts,
      'image': ?image,
    };

void main() {
  group('ChantierPost : lecture du document', () {
    test('publication valide', () {
      final post = ChantierPost.fromMap(_post())!;
      expect(post.id, 'a1');
      expect(post.phase, 'fondations');
      expect(post.phaseLabel, 'Fondations');
      expect(post.taux, 35);
      expect(post.date, DateTime(2026, 12, 10));
      expect(post.isDone, isFalse);
    });

    test('publications inexploitables ignorées (étape, date ou identifiant invalides)', () {
      expect(ChantierPost.fromMap(_post(phase: 'inconnue')), isNull);
      expect(ChantierPost.fromMap(_post(jour: '10/12/2026')), isNull);
      expect(ChantierPost.fromMap(_post(id: '')), isNull);
      expect(ChantierPost.fromMap('texte'), isNull);
      expect(ChantierPost.fromMap(null), isNull);
    });

    test('état inconnu → « En cours » ; pourcentage borné à 0–100', () {
      expect(ChantierPost.fromMap(_post(etat: 'Bizarre'))!.etat, 'En cours');
      expect(ChantierPost.fromMap(_post(taux: 250))!.taux, 100);
      expect(ChantierPost.fromMap(_post(taux: -4))!.taux, 0);
      expect(ChantierPost.fromMap(_post(taux: null))!.taux, isNull);
      expect(ChantierPost.fromMap(_post(taux: 12.6))!.taux, 13);
    });

    test('aller-retour : la description de la photo n’est gardée que s’il y a une photo', () {
      final withPhoto = ChantierPost.fromMap(_post(image: 'https://exemple.org/p.jpg'))!.copyWith(legende: 'Vue du terrain');
      expect(ChantierPost.fromMap(withPhoto.toMap())!.legende, 'Vue du terrain');
      final withoutPhoto = ChantierPost.fromMap(_post())!.copyWith(legende: 'Orpheline');
      expect(withoutPhoto.toMap().containsKey('legende'), isFalse);
      expect(withoutPhoto.toMap().containsKey('image'), isFalse);
    });

    test('champs du document exactement ceux que lit le site', () {
      final map = ChantierPost.fromMap(_post(image: 'https://exemple.org/p.jpg'))!
          .copyWith(legende: 'x')
          .toMap();
      expect(map.keys.toSet(), {'id', 'phase', 'jour', 'etat', 'taux', 'titre', 'bilan', 'image', 'legende', 'ts'});
    });
  });

  group('ChantierPost : tri et dernière nouvelle par étape', () {
    final posts = [
      for (final m in [
        _post(id: 'vieux', jour: '2026-11-01', ts: 5),
        _post(id: 'recent', jour: '2026-12-20', ts: 1, phase: 'structure'),
        _post(id: 'meme-jour-tard', jour: '2026-12-10', ts: 900),
        _post(id: 'meme-jour-tot', jour: '2026-12-10', ts: 100),
      ])
        ChantierPost.fromMap(m)!,
    ];

    test('du plus récent au plus ancien, puis par heure de création', () {
      expect(ChantierPost.sortNewestFirst(posts).map((p) => p.id), ['recent', 'meme-jour-tard', 'meme-jour-tot', 'vieux']);
    });

    test('dernière publication d’une étape', () {
      final sorted = ChantierPost.sortNewestFirst(posts);
      expect(ChantierPost.latestFor(sorted, 'fondations')!.id, 'meme-jour-tard');
      expect(ChantierPost.latestFor(sorted, 'structure')!.id, 'recent');
      expect(ChantierPost.latestFor(sorted, 'toiture'), isNull);
    });

    test('document complet : trié, avec les éléments cassés ignorés', () {
      final list = ChantierPost.listFromDocument({
        'posts': [_post(id: 'b', jour: '2026-01-01'), 42, {'id': 'x'}, _post(id: 'a', jour: '2026-06-01')],
        'updatedAt': 'peu importe',
      });
      expect(list.map((p) => p.id), ['a', 'b']);
      expect(ChantierPost.listFromDocument(null), isEmpty);
      expect(ChantierPost.listFromDocument({'posts': 'pas une liste'}), isEmpty);
    });
  });

  group('ChantierPost : validation', () {
    String? check({
      String phase = 'toiture',
      String etat = 'En cours',
      int? taux = 10,
      String jour = '2026-12-20',
      String titre = 'Charpente posée',
      String bilan = 'La charpente est en place.',
      String besoins = '',
      String soutien = '',
      String legende = '',
    }) =>
        ChantierPost.validate(
          jour: jour,
          phase: phase,
          etat: etat,
          taux: taux,
          titre: titre,
          bilan: bilan,
          besoins: besoins,
          soutien: soutien,
          legende: legende,
        );

    test('cas valide', () => expect(check(), isNull));

    test('limites du titre et du texte', () {
      expect(check(titre: 'ab'), contains('titre'));
      expect(check(titre: 'x' * 106), contains('trop long'));
      expect(check(bilan: 'abc'), contains('travaux'));
      expect(check(bilan: 'x' * 1801), contains('trop long'));
      expect(check(besoins: 'x' * 1101), contains('besoins'));
      expect(check(soutien: 'x' * 901), contains('soutien'));
      expect(check(legende: 'x' * 161), contains('photo'));
    });

    test('étape, état, date et pourcentage', () {
      expect(check(phase: 'ciel'), contains('étape'));
      expect(check(etat: 'Bof'), contains('état'));
      expect(check(jour: ''), contains('date'));
      expect(check(taux: 101), contains('pourcentage'));
    });

    test('pourcentage enregistré selon l’état', () {
      expect(ChantierPost.tauxFor(etatTerminee, 40), 100);
      expect(ChantierPost.tauxFor(etatAVenir, 40), isNull);
      expect(ChantierPost.tauxFor(etatEnCours, 40), 40);
      expect(ChantierPost.tauxFor(etatEnPause, 150), 99);
      expect(ChantierPost.tauxFor(etatEnCours, null), isNull);
    });
  });

  group('Départements', () {
    test('les sept départements attendus par le site', () {
      expect(departmentCatalog.map((d) => d.code), [
        'accueil',
        'propre',
        'francais',
        'fon',
        'dimanche',
        'evangelisation',
        'communication',
      ]);
      expect(departmentCatalog.every((d) => d.name.isNotEmpty && d.mission.length > 40), isTrue);
      expect(departmentName('fon'), 'Chorale fon');
    });

    test('fiche d’origine : rôle par défaut, ni responsable ni horaire', () {
      final d = Department.initial('accueil');
      expect(d.mission, departmentTemplate('accueil')!.mission);
      expect(d.leaders, isEmpty);
      expect(d.summary, 'Aucun responsable · aucun horaire');
    });

    test('lecture tolérante : responsables et horaires valides seulement, horaires triés', () {
      final d = Department.fromMap('francais', {
        'mission': 'Chanter',
        'responsables': [
          {'nom': 'Adolphe Bio', 'role': 'Chef de chorale', 'contact': '01 97 12 34 56', 'photo': 'https://x.org/a.jpg'},
          {'nom': 'A'},
          'cassé',
          {'nom': 'Marie Tokpo', 'whatsapp': false},
        ],
        'agenda': [
          {'type': 'Répétition', 'jour': 'Samedi', 'heure': '16:30'},
          {'type': 'Réunion', 'jour': 'Lundi', 'heure': '25:99', 'lieu': 'Salle'},
          {'jour': 'Funday'},
          {'type': 'Répétition', 'jour': 'Lundi', 'heure': '08:00'},
        ],
      });
      expect(d.mission, 'Chanter');
      expect(d.leaders.map((l) => l.nom), ['Adolphe Bio', 'Marie Tokpo']);
      expect(d.leaders[1].role, 'Responsable');
      expect(d.leaders[1].whatsapp, isFalse);
      expect(d.leaders[0].whatsapp, isTrue);
      expect(d.agenda.map((s) => '${s.jour} ${s.heure}'), ['Lundi ', 'Lundi 08:00', 'Samedi 16:30']);
      expect(d.summary, '2 responsables · 3 horaires');
    });

    test('rôle trop court ou absent → rôle par défaut', () {
      expect(Department.fromMap('fon', {'mission': 'ab'}).mission, departmentTemplate('fon')!.mission);
      expect(Department.fromMap('fon', null).mission, departmentTemplate('fon')!.mission);
    });

    test('enregistrement : WhatsApp seulement pour un numéro, pas pour un e-mail', () {
      expect(const Leader(nom: 'Jean Dupont', contact: '0197123456').toMap()['whatsapp'], isTrue);
      expect(const Leader(nom: 'Jean Dupont', contact: '0197123456', whatsapp: false).toMap()['whatsapp'], isFalse);
      expect(const Leader(nom: 'Jean Dupont', contact: 'jean@exemple.org').toMap().containsKey('whatsapp'), isFalse);
      expect(const Leader(nom: 'Jean Dupont').toMap().keys.toSet(), {'nom', 'role'});
    });

    test('document enregistré : clés attendues par le site', () {
      final map = Department(
        code: 'fon',
        mission: 'Louer en fon',
        leaders: const [Leader(nom: 'Jean Dupont', contact: '0197123456', photo: 'https://x.org/p.jpg')],
        agenda: const [AgendaSlot(type: 'Répétition', jour: 'Vendredi', heure: '18:00', frequence: 'Chaque semaine', lieu: 'Salle')],
      ).toMap();
      expect(map.keys.toSet(), {'mission', 'responsables', 'agenda'});
      expect((map['responsables'] as List).single, {
        'nom': 'Jean Dupont',
        'role': 'Responsable',
        'contact': '0197123456',
        'whatsapp': true,
        'photo': 'https://x.org/p.jpg',
      });
      expect((map['agenda'] as List).single, {
        'type': 'Répétition',
        'jour': 'Vendredi',
        'heure': '18:00',
        'frequence': 'Chaque semaine',
        'lieu': 'Salle',
      });
    });

    test('initiales et libellés d’horaire', () {
      expect(const Leader(nom: 'adolphe bio kossi').initials, 'AB');
      expect(const AgendaSlot(type: 'Réunion', jour: 'Samedi', heure: '16:30').title, 'Samedi · 16 h 30');
      expect(const AgendaSlot(type: 'Réunion', jour: 'Samedi').title, 'Samedi');
      expect(const AgendaSlot(type: 'Répétition', jour: 'Samedi', frequence: 'Chaque semaine', lieu: 'Salle').details,
          'Répétition · Chaque semaine · Salle');
    });

    test('validation de la fiche', () {
      Department fiche({String mission = 'Un rôle clair', List<Leader> leaders = const [], List<AgendaSlot> agenda = const []}) =>
          Department(code: 'accueil', mission: mission, leaders: leaders, agenda: agenda);
      expect(fiche().validate(), isNull);
      expect(fiche(mission: 'ab').validate(), contains('rôle'));
      expect(fiche(mission: 'x' * 751).validate(), contains('trop long'));
      expect(fiche(leaders: const [Leader(nom: 'A')]).validate(), contains('nom'));
      expect(fiche(leaders: const [Leader(nom: 'Jean Dupont', role: 'x')]).validate(), contains('fonction'));
      expect(fiche(leaders: const [Leader(nom: 'Jean Dupont', contact: 'abc')]).validate(), contains('numéro'));
      expect(fiche(leaders: const [Leader(nom: 'Jean Dupont', contact: '01 97 12 34 56')]).validate(), isNull);
      expect(fiche(leaders: [for (var i = 0; i < 13; i++) Leader(nom: 'Personne $i')]).validate(), contains('12'));
      expect(fiche(agenda: const [AgendaSlot(type: 'Réunion', jour: '')]).validate(), contains('jour'));
      expect(fiche(agenda: const [AgendaSlot(type: 'Réunion', jour: 'Lundi', heure: '7h')]).validate(), contains('heure'));
    });
  });

  group('Contacts', () {
    test('validité d’un contact saisi', () {
      for (final ok in ['01 97 12 34 56', '+229 01 97 12 34 56', '0197123456', 'jean@exemple.org', '(229) 97-12-34-56']) {
        expect(ContactInfo.isValid(ok), isTrue, reason: ok);
      }
      for (final bad in ['', 'abc', '12', '1234567890123456789', 'a@b', 'tel: 0197123456', 'jean @exemple.org']) {
        expect(ContactInfo.isValid(bad), isFalse, reason: bad);
      }
    });

    test('actions : appel, SMS, WhatsApp, e-mail', () {
      const phone = ContactInfo('01 97 12 34 56');
      expect(phone.phoneInternational, '+2290197123456');
      expect(phone.callUri.toString(), 'tel:+2290197123456');
      expect(phone.smsUri.toString(), 'sms:+2290197123456');
      expect(phone.whatsappUri.toString(), 'https://wa.me/2290197123456');
      expect(phone.emailUri(), isNull);
      const mail = ContactInfo('jean@exemple.org');
      expect(mail.callUri, isNull);
      expect(mail.whatsappUri, isNull);
      expect(mail.emailUri(subject: 'Bonjour à tous').toString(), 'mailto:jean@exemple.org?subject=Bonjour%20%C3%A0%20tous');
    });
  });

  group('Inscriptions aux départements', () {
    test('lecture : jours invalides ignorés, valeurs par défaut', () {
      final r = DepartmentRequest.fromMap('id1', {
        'dept': 'fon',
        'nom': ' Marie Tokpo ',
        'contact': '01 97 12 34 56',
        'jours': ['Lundi', 'Funday', 'Samedi', 5],
      });
      expect(r.nom, 'Marie Tokpo');
      expect(r.deptName, 'Chorale fon');
      expect(r.jours, ['Lundi', 'Samedi']);
      expect(r.isNew, isTrue);
      expect(r.sourceLabel, 'Envoyée depuis le site');
      expect(r.whatsappUri.toString(), 'https://wa.me/2290197123456');
      expect(DepartmentRequest.fromMap('id2', {'statut': 'traitee', 'source': 'manuel'}).isNew, isFalse);
      expect(DepartmentRequest.fromMap('id2', {'source': 'manuel'}).sourceLabel, 'Ajoutée à la main');
    });

    test('inscription ajoutée à la main : champs du document', () {
      final doc = const DepartmentRequest(
        id: '',
        dept: 'accueil',
        nom: 'Jean Dupont',
        contact: '0197123456',
        jours: ['Dimanche'],
      ).toNewDocument();
      expect(doc.keys.toSet(), {'dept', 'deptName', 'nom', 'contact', 'jours', 'accord', 'statut', 'source', 'createdAt'});
      expect(doc['statut'], 'nouvelle');
      expect(doc['source'], 'manuel');
      expect(doc['accord'], true);
    });

    test('validation d’une saisie à la main', () {
      String? check({String dept = 'accueil', String nom = 'Jean Dupont', String contact = '0197123456'}) =>
          DepartmentRequest.validateManual(dept: dept, nom: nom, contact: contact);
      expect(check(), isNull);
      expect(check(dept: ''), contains('département'));
      expect(check(nom: 'J'), contains('nom'));
      expect(check(contact: 'zzz'), contains('téléphone'));
    });
  });
}
