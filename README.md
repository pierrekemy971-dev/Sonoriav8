# Sonoria

Ton lecteur de musique perso (Android, Flutter).

- Récupère tes sons de Samsung Music (mêmes fichiers audio du téléphone, avec pochettes, titres, chanteurs)
- Paroles automatiques pour chaque son (français, anglais, coréen…), synchronisées quand c'est possible
- Chanteurs, tri A–Z, recherche, favoris, plus écoutés, écoutés récemment
- Supprimer des sons : menu ⋮ d'un son, ou appui long pour en cocher plusieurs (Android demande ta confirmation)
- Doublons : détection automatique (même titre, même chanteur, même durée), nettoyage en un geste en gardant le meilleur fichier
- Tes playlists : création, renommage, ajout de plusieurs sons, ordre modifiable par glisser-déposer
- Playlists automatiques : favoris, plus écoutés, ajoutés récemment, à redécouvrir, humeur/activité (sport, détente, soirée, concentration), genres, sons coréens/japonais, mix par chanteur
- Convertisseur de liens YouTube / Spotify en MP3 (via ton petit serveur, dossier `server/`)
- Comptes et playlists partagées entre amis (Firebase)

## Obtenir l'APK (sans rien installer sur ton PC)

1. Crée un dépôt GitHub **privé** et envoie-y tout ce dossier.
2. Va dans l'onglet **Actions** > **Build APK Sonoria** > **Run workflow**.
3. Après quelques minutes, télécharge `Sonoria-apk` en bas de la page du run, dézippe, et installe `app-release.apk` sur ton téléphone (autorise l'installation depuis cette source).

Le premier APK marche déjà sans Firebase : bibliothèque, paroles, favoris, stats et lecteur. Les comptes et playlists partagées demandent l'étape suivante.

## Activer les comptes et playlists partagées (Firebase, gratuit)

1. Sur https://console.firebase.google.com : crée un projet.
2. Ajoute une appli **Android** avec le nom de package `com.sonoria.sonoria`, puis télécharge `google-services.json`.
3. Authentication > Méthode de connexion > active **E-mail/Mot de passe**.
4. Firestore Database > crée la base, puis onglet **Règles** : colle le contenu de `firestore.rules` et publie.
5. Sur GitHub : Settings > Secrets and variables > Actions > nouveau secret `GOOGLE_SERVICES_JSON`, avec tout le contenu du fichier `google-services.json`. Relance le workflow.

Fonctionnement : une playlist a un code à 6 caractères. Tes amis la rejoignent avec ce code, chacun ajoute ses sons et tous voient la liste. Un son n'est lisible que s'il est sur le téléphone de la personne ; sinon, si il vient du convertisseur, un bouton permet de le récupérer.

## Convertisseur

Voir `server/README.md`. Ensuite, dans l'appli : Profil > Serveur de conversion.

## Compiler soi-même (optionnel)

```bash
bash tool/setup.sh        # génère le dossier android/ et applique nos réglages
flutter pub get
flutter build apk --release
```

## Limites à connaître

- Suppression : elle efface le fichier du téléphone (il disparaît aussi de Samsung Music). Android affiche sa propre fenêtre de confirmation.
- Humeur, activité et genres : d'après le genre inscrit dans les fichiers MP3, lisible sur Android 11 ou plus. Sans genre, ces playlists n'apparaissent pas.

- Samsung Music ne partage pas sa bibliothèque : Sonoria lit les fichiers audio du téléphone (donc les mêmes sons). Les favoris et playlists faits dans Samsung Music ne sont pas repris.
- Paroles : cherchées sur LRCLIB (gratuit). Certains sons rares n'en ont pas.
- Spotify : le titre est retrouvé sur YouTube, la qualité dépend de la correspondance.
- Télécharger depuis YouTube est contraire à ses conditions d'utilisation ; à utiliser pour des contenus dont tu as le droit.
- Cette première version n'a pas pu être testée sur un téléphone avant livraison : si le build échoue ou si un écran bugue, envoie-moi le message d'erreur.
