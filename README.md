# CHRIST-VAINQUEUR
CENTRE INTERNATIONAL DE PRIÈRE CHRIST VAINQUEUR

## Application mobile

Le code de l'application mobile Android (Flutter) se trouve dans le dossier
[`app/`](app/README.md) — actualités, programme des événements, verset du
jour et notifications push.

## Site web

Le site du centre est publié depuis le dossier [`download/`](download/) à l'adresse
**https://christvainqueur.org/** (GitHub Pages, déploiement automatique).

- **Ne supprimez pas** `download/google5b0cb8e366211342.html` : c'est le fichier qui
  prouve à Google Search Console que le site vous appartient.
- `download/robots.txt` et `download/sitemap.xml` servent au référencement.
- Les règles de sécurité de la base (boîte de réception privée des demandes,
  annuaire des églises) sont dans [`firebase/firestore.rules`](firebase/firestore.rules) ;
  le mode d'emploi est dans [`app/README.md`](app/README.md).

