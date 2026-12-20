# Christ Vainqueur — application mobile

Application Flutter (Android) pour permettre aux membres et visiteurs du
**CENTRE DE PRIÈRE CHRIST VAINQUEUR** de rester informés : actualités,
programme des événements, prières audio, vidéos et verset du jour.

## Administration (publier du contenu)

Tout le contenu (actualités, événements + affiches, audios, vidéos, verset
du jour) se publie **directement depuis l'application**, sur le téléphone :

1. Ouvrez l'app sur l'écran d'accueil.
2. Tapotez **5 fois rapidement sur le logo** en haut à gauche (geste caché,
   volontairement discret — rien ne l'indique à l'écran).
3. Entrez le code administrateur (`CV2026` par défaut — demandez à le
   changer si besoin) : l'administration s'ouvre, avec un onglet par type de
   contenu (Actualités / Programme / Prières / Vidéos / Verset).
4. Les photos d'affiches et les fichiers mp3 se choisissent directement
   depuis le téléphone (galerie / fichiers) — aucun site, aucun ordinateur
   nécessaire. Une seule chose à activer côté Firebase (une fois) : voir
   [Configurer l'administration](#configurer-ladministration).

Une console web de secours existe aussi (même contenu, utile depuis un
ordinateur) : 👉 **https://christvainqueur.org/admin/**
— voir [Configurer l'administration](#configurer-ladministration) pour
l'activer, optionnel.

## Page de téléchargement (pour le public)

Pour partager l'application (affiche, réseaux sociaux, QR code...), utilisez
cette adresse — c'est la page à donner au public, jamais un lien
`claude.ai` :

👉 **https://christvainqueur.org/**

C'est le site web du centre : il affiche en direct les mêmes publications que
l'application (actualités, programme, prières audio, vidéos, verset du jour),
propose le téléchargement de l'app et l'affiche officielle. Comme la console
admin, il nécessite l'activation de GitHub Pages une seule fois (voir [Configurer l'administration](#configurer-ladministration)).

## Fonctionnalités

- 📰 **Fil d'actualités** — liste des annonces publiées, avec écran de détail.
- 📅 **Programme** — calendrier des cultes, veillées, jeûnes et autres
  événements à venir, avec affiche (image) optionnelle par événement.
- 🎧 **Prières & prédications** — séances de prière enregistrées (mp3),
  écoutables dans l'app (mini-lecteur persistant) et téléchargeables.
- 🎬 **Vidéos** — liste des vidéos YouTube du centre.
- ✝️ **Verset du jour automatique** — le verset change tout seul chaque jour
  de l'année, sans aucune intervention (banque de 373 versets Louis Segond
  1910 embarquée dans l'app, `assets/data/verses.json`, qui fonctionne même
  hors-ligne). Des versets spéciaux sont prévus pour le 1er janvier, le
  24 et 25 décembre et le 31 décembre. L'administration (onglet *Verset*)
  permet encore d'imposer un verset précis pour une date donnée.
- 📺 **Réseaux sociaux** — boutons YouTube, TikTok et Facebook sur l'accueil.
- 🔔 **Notifications push** — via Firebase Cloud Messaging, sur les topics
  `actualites` et `evenements`.
- ✨ **Interface dynamique et moderne** — écran de démarrage animé, navigation
  entre onglets par glissement ou appui avec transitions fluides, transitions
  de pages et d'images partagées, effets d'appui, squelettes de chargement,
  égaliseur animé pendant la lecture audio, dégradés qui ondulent.
- 🌗 **Thème clair/sombre automatique**.

L'application démarre normalement même sans configuration Firebase (contenu
de repli), pour que l'APK soit installable et utilisable immédiatement. Les
actualités en temps réel nécessitent la configuration Firebase ci-dessous.

## Stack technique

- [Flutter](https://flutter.dev) 3.50 (Dart 3.14)
- [Firebase](https://firebase.google.com) : Cloud Firestore (données),
  Firebase Storage (images/audio), Firebase Cloud Messaging (notifications),
  Firebase Authentication (accès à la console d'administration)
- `just_audio` pour la lecture audio in-app (mini-lecteur persistant)
- `flutter_local_notifications` pour l'affichage des notifications en
  premier plan

## Configuration Firebase (obligatoire avant de lancer l'app)

Le projet est prêt côté code, mais il a besoin d'un **projet Firebase réel**
pour fonctionner (les actualités sont stockées dans Firestore, et les
notifications passent par FCM).

1. Créez un projet sur la [console Firebase](https://console.firebase.google.com).
2. Ajoutez une application **Android** avec l'ID de package
   `com.christvainqueur.christ_vainqueur_app` (visible dans
   `android/app/build.gradle.kts`).
3. Téléchargez le fichier `google-services.json` généré et placez-le dans
   `android/app/google-services.json`.
4. Installez la CLI FlutterFire et générez `lib/firebase_options.dart`
   (remplace le fichier factice fourni) :

   ```bash
   dart pub global activate flutterfire_cli
   cd app
   flutterfire configure
   ```

5. Dans la console Firebase, activez **Cloud Firestore** (mode production ou
   test) et **Cloud Messaging**.

Tant que `google-services.json` n'est pas ajouté, l'application compile et se
lance normalement, mais affiche un contenu de repli (verset par défaut,
aucune actualité) au lieu des vraies données. Terminez la configuration
ci-dessus pour activer les actualités en temps réel et les notifications.

## Structure des données Firestore attendue

### Collection `news` (actualités)

| Champ         | Type      | Description                          |
|---------------|-----------|---------------------------------------|
| `title`       | string    | Titre de l'actualité                  |
| `content`     | string    | Contenu / description                 |
| `imageUrl`    | string?   | URL d'image (optionnel)               |
| `category`    | string    | Ex: "Annonce", "Témoignage", "Culte"  |
| `publishedAt` | timestamp | Date de publication                   |

### Collection `events` (programme)

| Champ               | Type      | Description                          |
|---------------------|-----------|----------------------------------------|
| `title`             | string    | Nom de l'événement                    |
| `description`       | string    | Détails                               |
| `location`          | string    | Lieu                                  |
| `startAt`           | timestamp | Date et heure de début                |
| `isRecurringWeekly` | bool      | Événement hebdomadaire récurrent      |
| `posterUrl`         | string?   | URL de l'affiche de l'événement (optionnel) |

### Collection `audioMessages` (prières & prédications enregistrées)

| Champ         | Type      | Description                          |
|---------------|-----------|---------------------------------------|
| `title`       | string    | Titre de la séance (ex: "Prière du matin") |
| `description` | string    | Courte description (optionnel)        |
| `audioUrl`    | string    | URL du fichier mp3                    |
| `recordedAt`  | timestamp | Date de l'enregistrement              |

### Collection `videos`

| Champ         | Type      | Description                       |
|---------------|-----------|-------------------------------------|
| `title`       | string    | Titre de la vidéo                  |
| `youtubeUrl`  | string    | Lien YouTube (classique, short ou youtu.be) |
| `publishedAt` | timestamp | Date de publication                |

### Collection `dailyVerse` (verset du jour — facultatif)

Le verset du jour est **automatique** (banque embarquée). Cette collection ne
sert qu'à *imposer* un verset précis pour une date : si un document a sa
`date` dans la journée en cours, il remplace le verset automatique ce jour-là.

| Champ        | Type      | Description                |
|--------------|-----------|------------------------------|
| `reference`  | string    | Ex: "Philippiens 4:13"       |
| `text`       | string    | Texte du verset              |
| `meditation` | string?   | Courte méditation (optionnel)|
| `date`       | timestamp | Date associée                |

### Collection `churchRequests` (demandes d'église — privée)

Créée par le site web (« Je veux une église dans ma localité ») ou ajoutée à la
main dans l'onglet *Demandes* de l'application. **Lisible uniquement par
l'administration déverrouillée** (voir plus bas).

| Champ                          | Type      | Description                                   |
|--------------------------------|-----------|-----------------------------------------------|
| `nom`, `contact`               | string    | Nom et téléphone / e-mail de la personne      |
| `ville`, `deptName`, `dept`    | string    | Localité, département (nom et code)           |
| `latitude`, `longitude`        | number    | Repère placé sur la carte (au Bénin)          |
| `lieu`, `typeLieu`, `capacite` | string    | Secteur souhaité / lieu proposé, type, capacité |
| `soutien`, `aide`              | string    | Soutien proposé (Oui / Non / À discuter) et détail |
| `message`                      | string    | Mot complémentaire (facultatif)               |
| `statut`                       | string    | `nouvelle` ou `traitee`                       |
| `source`                       | string    | `site`, `sms` (SMS collé) ou `manuel`         |
| `createdAt`                    | timestamp | Heure du serveur                              |

### Collection `churches` (annuaire des églises)

Lecture publique ; modification depuis l'onglet *Églises* de l'application. Le
site web affiche cette liste sur sa carte ; tant qu'elle est vide, il utilise
les 66 églises d'origine (copie dans `app/assets/data/churches.json`, que
l'application peut importer d'un geste).

| Champ                    | Type    | Description                                  |
|--------------------------|---------|----------------------------------------------|
| `name`                   | string  | Nom de l'église                              |
| `commune`, `dept`        | string  | Commune et code du département (ex. `ZO`)    |
| `lat`, `lon`             | number  | Position exacte                              |
| `repere`, `scope`        | string  | Indication d'itinéraire, secteur / autre nom |
| `centerLat`, `centerLon` | number  | Centre de la commune (cadrage de la carte)   |
| `ordre`                  | int     | Rang dans la liste                           |
| `active`                 | bool    | `false` = masquée sur le site                |

### Document `chantier/journal` (grand chantier)

Lecture publique ; modification depuis l'onglet *Chantier* de l'application. Un
**seul document** contient toutes les publications du journal des travaux (champ
`posts`, 150 au maximum) : le site le lit en une seule requête.

| Champ d'une publication (`posts[]`) | Type   | Description                                        |
|-------------------------------------|--------|----------------------------------------------------|
| `id`                                | string | Identifiant unique                                 |
| `phase`                             | string | `projet`, `fondations`, `structure`, `toiture`, `amenagement` ou `equipement` |
| `jour`                              | string | Date des nouvelles, `AAAA-MM-JJ`                   |
| `etat`                              | string | `En cours`, `À venir`, `En pause` ou `Terminée`     |
| `taux`                              | int    | Avancement 0–100 (facultatif)                      |
| `titre`, `bilan`                    | string | Titre (105 car. max) et travaux réalisés (1 800)   |
| `besoins`, `soutien`                | string | Besoins (un par ligne) et modalités de soutien     |
| `image`, `legende`                  | string | Adresse de la photo (Storage) et sa description    |
| `ts`                                | int    | Heure de création (départage deux publications du même jour) |

La publication la plus récente de chaque étape donne l'état, le pourcentage et les
besoins actuels de cette étape ; les précédentes restent dans le journal.

### Collection `departments` (départements)

Lecture publique ; un document par département, identifié par son code :
`accueil`, `propre`, `francais`, `fon`, `dimanche`, `evangelisation`,
`communication`. Modification depuis l'onglet *Départements*.

| Champ          | Type   | Description                                                      |
|----------------|--------|------------------------------------------------------------------|
| `mission`      | string | Rôle du département (4 à 750 caractères)                         |
| `responsables` | list   | 12 au plus : `nom`, `role`, `contact` (téléphone ou e-mail), `whatsapp` (bool), `photo` |
| `agenda`       | list   | 21 au plus : `type`, `jour`, `heure` (`HH:MM`), `frequence`, `lieu` |
| `updatedAt`    | timestamp | Heure du serveur                                              |

### Collection `departmentRequests` (inscriptions aux départements — privée)

Créée par le site (« M'inscrire dans ce département ») ou ajoutée à la main dans
l'onglet *Départements → Inscriptions*. **Lisible uniquement par l'administration
déverrouillée**, comme `churchRequests`.

| Champ                  | Type      | Description                                        |
|------------------------|-----------|----------------------------------------------------|
| `dept`                 | string    | Code du département                                |
| `nom`, `contact`       | string    | Nom et téléphone / e-mail de la personne           |
| `localite`, `message`  | string    | Église ou localité, mot pour l'équipe (facultatifs) |
| `jours`                | list      | Jours de disponibilité (facultatif)                |
| `statut`               | string    | `nouvelle` (« à contacter ») ou `traitee` (« contact pris ») |
| `source`               | string    | `site` ou `manuel`                                 |
| `createdAt`            | timestamp | Heure du serveur                                   |

## Configurer l'administration

L'administration (dans l'app comme sur la console web de secours) a besoin
d'une seule chose côté Firebase, à faire une seule fois :

1. **Activer la connexion anonyme** : console Firebase → *Authentication* →
   onglet *Sign-in method* → activez **Anonyme**. Lien direct :
   https://console.firebase.google.com/project/christ-vainqueur/authentication/providers

   Sans cette étape, l'administration affiche une erreur de connexion
   explicite (avec un rappel de ce lien) tant qu'elle n'est pas activée.

2. **Coller les règles de sécurité** (lecture publique pour l'app, écriture
   réservée à l'administration — dans l'app ou la console web) :

   **Firestore → Rules :**
   ```
   rules_version = '2';
   service cloud.firestore {
     match /databases/{database}/documents {
       match /{document=**} {
         allow read: if true;
         allow write: if request.auth != null;
       }
     }
   }
   ```

   **Storage → Rules :**
   ```
   rules_version = '2';
   service firebase.storage {
     match /b/{bucket}/o {
       match /{allPaths=**} {
         allow read: if true;
         allow write: if request.auth != null;
       }
     }
   }
   ```

> Ces règles, très ouvertes, suffisent pour publier du contenu. Pour la
> **boîte de réception privée** des demandes d'église, collez à la place celles
> du fichier [`firebase/firestore.rules`](../firebase/firestore.rules) : elles
> gardent exactement le même fonctionnement pour les actualités, le programme,
> les prières, les vidéos et le verset, et protègent en plus les demandes (voir
> la section suivante).

C'est tout : ouvrez l'app, faites le geste caché (5 tapotements sur le
logo) décrit plus haut, entrez le code administrateur, et publiez.

> ⚠️ Le code administrateur (`CV2026`) protège l'accès à l'administration,
> mais pas les données elles-mêmes : toute personne qui l'obtient peut
> publier ou supprimer du contenu. Ne le partagez qu'avec les personnes de
> confiance qui gèrent le contenu du centre.

## Boîte de réception privée des demandes (site → application)

Sur le site, le bouton **« Je veux une église dans ma localité »** ouvre un
questionnaire en quatre étapes. La demande est enregistrée dans Firestore et
apparaît dans l'application, **Administration → onglet Demandes** (pastille
avec le nombre de nouvelles demandes). Chaque demande propose les actions
*Appeler*, *SMS*, *WhatsApp*, *E-mail* et *Carte*, et peut être marquée
« traitée » ou supprimée.

Les demandes reçues **par SMS** sur les deux numéros du Centre ne peuvent pas
être lues automatiquement par l'application (Android l'interdit sans
autorisation spéciale, et seulement sur les téléphones qui portent ces cartes
SIM). À la place : copiez le SMS, ouvrez *Demandes → Ajouter une demande reçue
par SMS*, touchez **Coller le SMS et remplir** — les champs se remplissent
tout seuls ; vérifiez puis enregistrez.

Dans l'onglet **Églises**, l'administration peut corriger ou préciser
l'emplacement de chaque église (coller les coordonnées ou le lien Google Maps
d'un point), son nom, son repère, la masquer ou en ajouter. Le site lit cette
liste. La première fois, touchez **Importer les 66 églises** pour pouvoir les
modifier.

### Mise en route (une seule fois)

1. **Choisissez un code secret** de 12 caractères au format `XXXX-XXXX-XXXX`
   (majuscules et chiffres, ex. `AB12-CD34-EF56` — prenez-en un autre !).
2. **Publiez les règles** : console Firebase → *Firestore Database* → onglet
   *Règles* → remplacez tout le texte par celui de
   [`firebase/firestore.rules`](../firebase/firestore.rules), après avoir
   remplacé `REMPLACEZ_PAR_VOTRE_CODE` (dans `secretCode`) par votre code →
   **Publier**. Ne mettez jamais le vrai code dans le dépôt GitHub : il est
   public.
3. **Dans l'application** : *Administration → Demandes* (ou *Églises*) → saisissez
   le code. Il est demandé une seule fois par téléphone ; ce téléphone devient
   « administrateur sécurisé ».

Comment ça protège : les règles laissent le site *créer* une demande (après
contrôle strict des champs et des limites du Bénin) mais seuls les téléphones
qui ont saisi le code peuvent la *lire*, la modifier ou la supprimer. Le code
n'est écrit que dans les règles publiées sur Firebase (et dans la session de
chaque téléphone déverrouillé).

- **Changer de code** (téléphone perdu, code divulgué) : modifiez-le dans
  `secretCode` puis *Publier* : tous les téléphones sont aussitôt reverrouillés
  et doivent saisir le nouveau code.
- **Anti-spam** : rien n'empêche un robot d'envoyer de fausses demandes au
  formulaire (Firebase ne limite pas le débit). Elles sont simples à
  supprimer dans l'onglet *Demandes*.
- Les règles ont été vérifiées avec l'émulateur Firestore (accès du site, d'un
  téléphone verrouillé, d'un téléphone déverrouillé, changement de code).

<details>
<summary>Activer la page de téléchargement et la console web de secours (une fois)</summary>

Le site web (`download/index.html` et ses fichiers) et la console de secours
(`admin/console.html`) sont publiées automatiquement comme de vrais sites
(GitHub Pages) à chaque mise à jour. Pour les activer (une fois, active les
deux en même temps) :

1. Sur GitHub, dépôt `CHRIST-VAINQUEUR` → **Settings** → **Pages** (menu de
   gauche) → sous *Build and deployment*, choisissez **Source : GitHub
   Actions**. Chaque mise à jour se republie seule ensuite, aux adresses :
   - Téléchargement (publique) : https://christvainqueur.org/
   - Console admin (de secours) : https://christvainqueur.org/admin/
2. **(Recommandé) Enregistrer une application Web** : *Paramètres du projet*
   → *Ajouter une application* → icône **</>** → donnez-lui un nom (ex.
   "Console admin") → copiez l'objet `firebaseConfig` affiché et remplacez
   `FIREBASE_WEB_CONFIG` dans `admin/console.html` (recherchez-le en haut du
   `<script>`). Sans cette étape, la console utilise une configuration
   provisoire qui fonctionne généralement, mais celle-ci est plus propre.

Cette console n'a aucune protection par mot de passe : quiconque a le lien
peut publier ou supprimer du contenu. Gardez le lien privé.

**Nom de domaine `christvainqueur.org`** (acheté chez Porkbun, DNS Porkbun) :
- DNS : quatre enregistrements `A` sur le domaine nu (`185.199.108.153`,
  `185.199.109.153`, `185.199.110.153`, `185.199.111.153`) et un `CNAME` `www`
  vers `nicanortokpoabdias-dotcom.github.io` ;
- GitHub → *Settings → Pages → Custom domain* : `christvainqueur.org`, puis
  cocher *Enforce HTTPS* (le fichier `CNAME` n'est pas utilisé : le site est
  déployé par GitHub Actions) ;
- l'ancienne adresse `github.io` et le lien court `bit.ly` redirigent vers le
  nouveau domaine ;
- référencement : `download/robots.txt` et `download/sitemap.xml` ; propriété
  « Domaine » dans Google Search Console (validation par enregistrement DNS
  `TXT`) ;
- si la console web de secours (`/admin/`) refuse la connexion sur le nouveau
  domaine : console Firebase → *Authentication → Paramètres → Domaines
  autorisés* → ajouter `christvainqueur.org`.

</details>

Pour envoyer une **notification push** en plus d'une actualité ou d'un
événement, utilisez la console Firebase → *Cloud Messaging* → *Nouvelle
campagne*, en ciblant le topic `actualites` (ou `evenements`).

<details>
<summary>Publication manuelle (sans la console), si besoin ponctuel</summary>

Tout peut aussi se publier directement depuis la
[console Firebase](https://console.firebase.google.com) → *Firestore
Database* → collection correspondante → *Ajouter un document*, en respectant
les champs listés plus haut (types **timestamp**, pas texte, pour les dates).
Pour une affiche ou un audio, uploadez d'abord le fichier dans *Storage* (un
dossier `posters/` ou `audio/`), copiez son URL de téléchargement, puis
collez-la dans le champ `posterUrl`/`audioUrl` du document.
</details>

## Grand chantier et départements (site ↔ application)

Le site a trois rubriques de plus — **Le chantier**, **Servir** (les sept
départements) et **Donner** — gérées depuis l'application, **Administration** :

- **Onglet Chantier** : touchez *Publier une mise à jour* (ou une étape) pour
  annoncer l'avancement : étape, état, pourcentage, ce qui a été fait, besoins,
  modalités de soutien et une **photo** (prise sur le moment ou choisie dans la
  galerie ; réduite automatiquement). La publication la plus récente de chaque
  étape donne son état sur le site. Une publication se modifie ou se retire à
  tout moment.
- **Onglet Départements → Équipes** : pour chacun des sept départements, écrivez
  son rôle, ajoutez ses **responsables** (nom, fonction, photo, numéro de
  téléphone — avec un bouton **WhatsApp** sur le site si le numéro y est) et ses
  **horaires** de réunion ou de répétition. *Copier le lien de ce département*
  donne l'adresse à partager (`…/#servir-fon`).
- **Onglet Départements → Inscriptions** : les personnes qui s'inscrivent sur le
  site arrivent ici (pastille sur l'onglet). Actions *Appeler*, *SMS*, *WhatsApp*,
  *E-mail* ; marquer **« contact pris »** ; supprimer. *Ajouter une inscription*
  permet de recopier une inscription reçue par SMS ou par téléphone (si l'envoi
  en ligne échoue, le site propose au visiteur de l'envoyer par SMS).
- **Donner** : les trois comptes Mobile Money (MTN, Celtiis, Moov Africa) sont
  écrits dans la page du site, volontairement **non modifiables à distance**
  (personne ne peut détourner les dons) ; pour les changer, il faut republier le
  site.

**Mise à jour des règles Firestore (une seule fois)** : ces rubriques utilisent de
nouvelles règles de sécurité (chantier et départements : lecture publique,
modification réservée à l'administration déverrouillée ; inscriptions : privées).
Republiez [`firebase/firestore.rules`](../firebase/firestore.rules) en suivant la
*Mise en route* ci-dessus **avant** de recevoir des inscriptions — avec les
anciennes règles, les inscriptions ajoutées dans l'application seraient lisibles
par tous.

## Lancer le projet

```bash
cd app
flutter pub get
flutter run
```

## Construire l'APK Android

```bash
cd app
flutter build apk --release
```

L'APK signé se trouve ensuite dans `build/app/outputs/flutter-apk/`.

### Compiler via GitHub Actions

Le workflow `.github/workflows/build-apk.yml` compile automatiquement l'APK
**et** l'AAB (nécessaire pour Google Play) à chaque push sur cette branche
(ou manuellement via l'onglet *Actions* → *Build Android APK* → *Run
workflow*). Les fichiers sont ensuite téléchargeables dans les *Artifacts*
du run, et aussi poussés sur la branche `apk-build` (`dist/`).

## Publier sur Google Play

Cette étape nécessite un **compte développeur Google Play à votre nom**
(inscription unique à 25 $US, carte bancaire) — personne ne peut la faire
gratuitement à votre place, ni créer ce compte pour vous. Tout le reste est
prêt ; il vous reste environ 15–20 minutes de clics.

1. **Créer le compte** : https://play.google.com/console/signup
2. **Créer l'application** dans Play Console → *Créer une application* →
   nom "Christ Vainqueur", catégorie **Style de vie** (ou *Éducation*),
   gratuite, visibilité ciblée "Tous publics".
3. **Fiche Store** (textes prêts à coller ci-dessous).
4. **Politique de confidentialité** : collez ce lien dans le champ dédié :
   **https://claude.ai/artifact/MNuqVJeiM137qAhSxrsxEg**
   (pensez à la partager en "lecture pour tous" via son menu *Partager*, et
   à compléter l'adresse e-mail de contact dedans avant de la rendre
   publique).
5. **Classification du contenu** : répondez au questionnaire en indiquant
   qu'il n'y a aucun contenu sensible → classification "Tous publics"
   attendue.
6. **Sécurité des données** (Data safety) : déclarez la collecte d'un
   "identifiant d'appareil" (jeton de notification Firebase), finalité
   "Fonctionnalité de l'application", non partagé avec des tiers, non vendu.
   Le détail est dans la politique de confidentialité ci-dessus.
7. **Version** → *Production* → *Créer une version* → laissez Google gérer
   la signature (*Play App Signing*, proposé par défaut) → téléversez le
   fichier **`.aab`** (pas l'APK) récupéré sur la branche `apk-build` ou dans
   les Artifacts GitHub Actions.
8. **Envoyer en validation**. Google répond généralement sous 1 à 3 jours
   pour une première publication.

### Textes de fiche Store (à copier-coller)

**Description courte** (80 caractères max) :
```
Actualités, programme, prières audio et vidéos du Centre Christ Vainqueur
```

**Description complète** :
```
L'application officielle du CENTRE DE PRIÈRE CHRIST VAINQUEUR pour rester
connecté à la vie du centre où que vous soyez.

✝️ Verset du jour
Un verset et une courte méditation chaque jour, dès l'ouverture de l'app.

📰 Actualités
Toutes les annonces et actualités du centre, avec notifications pour ne rien
manquer.

📅 Programme
Le calendrier des cultes, veillées, jeûnes et événements spéciaux — avec
l'affiche de chaque événement.

🎧 Prières & prédications
Écoutez ou téléchargez les séances de prière enregistrées, pour les
emporter partout avec vous.

🎬 Vidéos
Retrouvez les dernières vidéos du centre.

Suivez-nous aussi sur YouTube et TikTok directement depuis l'application.
```

**Note** : avant la soumission, remplacez l'icône dans `assets/icon/icon.png`
par une version encore plus haute résolution si vous en avez une (1024×1024
minimum requis par Google Play), et préparez 2 à 8 captures d'écran du
téléphone (faites-les depuis l'app installée : Accueil, Programme, Prières).

### Alternative gratuite, sans Google Play

Si vous voulez distribuer l'app immédiatement sans attendre la validation
Google, l'APK compilé par GitHub Actions (voir ci-dessus) s'installe
directement sur n'importe quel téléphone Android — c'est ce qui vous a déjà
été envoyé dans cette conversation. Seul inconvénient : chaque personne doit
autoriser "installer des applications inconnues" une fois, et il n'y a pas
de mise à jour automatique.
