# Présences & matériel — EMIG

Application Flutter + Firebase de pointage des présences par QR code (avec
contrôle GPS) et de gestion du prêt de matériel de laboratoire par QR code.
Projet réalisé dans le cadre du mini-projet M2 (binôme 2).

## Fonctionnalités

### Enseignant
- Création d'une séance (matière) et ouverture du pointage.
- QR code **renouvelé toutes les 30 secondes** ; seul le code affiché est
  accepté (tolérance d'un créneau pour la latence du scan).
- Liste des présents **en temps réel**.
- Clôture de la séance.
- Taux de présence par étudiant et par matière.
- Export **CSV** des présences de la séance (copie dans le presse-papiers).

### Étudiant
- Scan du QR code de la séance avec la caméra (ou saisie manuelle du contenu).
- Vérification **GPS** : le pointage n'est accepté que dans un rayon de 150 m
  autour du campus (`AppConfig.allowedRadiusMeters`).
- Un seul pointage par séance (identifiant de présence déterministe).
- Historique des présences et taux par matière.
- Dépôt d'un **justificatif d'absence** sur une présence.
- Suivi de ses prêts de matériel et alerte de retard.

### Technicien
- Enregistrement d'un équipement et génération de son **étiquette QR**
  (PDF A6 imprimable, code `EMIG-EQUIPEMENT|v1|<code>`).
- Scan de sortie : étudiant emprunteur + date de retour prévue.
- Enregistrement du retour.
- Statuts **disponible / prêté / en panne** et historique par équipement et
  par étudiant.
- Relance in-app des prêts en retard.

## Architecture

```
lib/
├── main.dart                 # bootstrap Firebase/démo + AuthGate
├── app_services.dart         # injection des services
├── core/app_config.dart      # coordonnées, rayon, slot QR, comptes démo
├── models/models.dart        # AppUser, Seance, Presence, Equipement, Pret
├── services/
│   ├── qr_service.dart       # génération/validation des QR (logique pure)
│   ├── location_service.dart  # GPS + distance Haversine
│   ├── attendance_service.dart# statistiques et CSV
│   ├── repository.dart       # interface de persistance
│   ├── auth_service.dart     # interface auth + implémentation démo
│   └── printing_service.dart # étiquette PDF
├── data/
│   ├── firestore_repository.dart
│   ├── firebase_auth_service.dart
│   └── demo_repository.dart  # données fictives en mémoire
├── widgets/app_widgets.dart  # composants partagés, formats, erreurs
└── screen/                   # écrans par rôle
```

L'interface ne dépend que de `AppRepository` et `AuthService` : le même code
fonctionne avec Firestore ou avec le dépôt en mémoire.

## Lancement

```bash
flutter pub get
flutter run
```

### Mode démonstration (aucune configuration)

Si Firebase n'est pas configuré (`Firebase.initializeApp()` échoue ou dépasse
15 s), l'application bascule automatiquement en **mode démonstration** : les
données sont fictives et conservées en mémoire. La page de connexion affiche
des boutons pour remplir les identifiants.

| Rôle        | Email                 | Mot de passe |
|-------------|-----------------------|--------------|
| Enseignant  | `enseignant@emig.ml`  | `123456`     |
| Étudiant    | `etudiant@emig.ml`    | `123456`     |
| Technicien  | `technicien@emig.ml`  | `123456`     |

Des comptes supplémentaires peuvent être créés via « Créer un compte ».

### Mode Firebase
BJtW3B86Zmj0ynyT57wgKrCEbilrILxmu69lCY89ekR7uuDAJN2wcfZwFlYpo46D23hcLc0vFcKqqGiG2UWH0M8
1. Créer un projet Firebase, activer **Authentication → Email/Mot de passe**
   et **Cloud Firestore**.
2. Installer la CLI FlutterFire puis générer la configuration :

   ```bash
   dart pub global activate flutterfire_cli
   flutterfire configure
   ```

   Cela crée `lib/firebase_options.dart` et les fichiers natifs
   (`google-services.json`, `GoogleService-Info.plist`).
3. Dans `lib/main.dart`, remplacer `Firebase.initializeApp()` par
   `Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform)`
   (import de `firebase_options.dart`).
4. Déployer les règles de sécurité :

   ```bash
   firebase deploy --only firestore:rules
   ```

5. Créer les comptes. L'inscription écrit `users/{uid}` avec le rôle choisi ;
   les règles autorisent un utilisateur à créer son propre profil uniquement.
   Pour un premier enseignant/technicien, créer le compte via l'application,
   puis ajuster le champ `role` dans la console Firestore si nécessaire.

> Aucun secret n'est versionné : la configuration Firebase est générée
> localement et doit rester hors du dépôt. Le fichier `firestore.rules` ne
> contient aucune clé.

## Sécurité (Firestore)

Les règles (`firestore.rules`) appliquent les droits côté serveur :

- `users` : lecture pour tout utilisateur connecté, écriture limitée à son
  propre document, rôle non modifiable.
- `seances` : création/mise à jour/clôture réservées à l'enseignant
  propriétaire ; seuls `currentSlot`, `active`, `closedAt` sont modifiables.
- `presences` : un étudiant ne crée que sa propre présence, uniquement si la
  séance est active et si `slot == seance.currentSlot`. Seul le champ
  `justificatif` est ensuite modifiable. La suppression est interdite.
- `equipements` et `prets` : écriture réservée au technicien, lecture pour
  tous les utilisateurs connectés.

L'anti-fraude repose sur le fait que le slot QR est écrit par l'enseignant
dans le document de séance : recopier une capture d'écran ou fabriquer un QR
avec un ancien slot est refusé par les règles.

### Tester les règles

Avec l'émulateur Firestore :

```bash
firebase emulators:start --only firestore
```

Puis vérifier manuellement avec deux comptes (étudiant et enseignant) :
- un étudiant ne peut pas écrire dans `equipements` ;
- un pointage avec un slot périmé est rejeté ;
- un second pointage sur la même séance est rejeté ;
- un étudiant ne peut pas modifier une présence d'un autre étudiant.

## Tests

```bash
flutter analyze
flutter test
```

Couverture actuelle :
- `test/qr_service_test.dart` : slots de 30 s, parsing, expiration, tolérance,
  QR d'une autre séance, QR équipement.
- `test/location_test.dart` : distance Haversine, rayon de 150 m, symétrie.
- `test/attendance_test.dart` : taux par matière, doublons, justificatifs,
  export CSV et échappement.
- `test/widget_test.dart` : page de connexion, erreur d'identifiants,
  connexion d'un étudiant de démonstration.

## Gestion des erreurs et hors-réseau

- Bascule automatique en mode démo si Firebase est indisponible.
- Écrans avec états de chargement, `ErrorState` avec bouton « Réessayer » et
  messages explicites (FlutterFire, GPS refusé/désactivé, doublon).
- Dépôt mémoire : l'application reste utilisable sans réseau.
- Les flux Firestore sont écoutés en temps réel ; en cas de coupure, Firestore
  conserve son cache local et resynchronise au retour du réseau.
- Scan : caméra indisponible ou QR illisible → message et saisie manuelle.

## Permissions

- Android : `INTERNET`, `CAMERA`, `ACCESS_FINE_LOCATION`,
  `ACCESS_COARSE_LOCATION` (voir `AndroidManifest.xml`).
- iOS : `NSCameraUsageDescription`, `NSLocationWhenInUseUsageDescription`
  (voir `Info.plist`).

## Limites connues

- Le justificatif est un texte libre (pas d'upload de fichier).
- L'export CSV est copié dans le presse-papiers, pas partagé comme fichier.
- Les relances de retard sont des alertes dans l'application (pas de push).
- Le mode démonstration ne persiste pas les données après redémarrage.
- L'impression d'étiquettes nécessite un service d'impression disponible sur
  l'appareil.
- Les coordonnées du campus sont fictives et doivent être ajustées dans
  `lib/core/app_config.dart` avant une démonstration réelle.

## Rapport 

Le rapport détaillé (conception, sécurité, tests, limites) est disponible dans
[`RAPPORT.md`](RAPPORT.md).
