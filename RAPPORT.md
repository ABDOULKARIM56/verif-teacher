# Rapport — Présences et prêt de matériel par QR code

**Projet :** mini-projet M2 — binôme 2
**École :** École des Mines, de l'Industrie et de la Géologie (EMIG)
**Stack :** Flutter / Dart, Firebase (Authentication + Cloud Firestore)

## 1. Introduction et objectif

Le projet répond à deux besoins du quotidien d'un établissement :

1. **Le pointage des présences** : éviter les feuilles d'émargement, les
   signatures falsifiées et les listes recopiées, tout en vérifiant que
   l'étudiant est réellement présent dans la salle.
2. **Le prêt de matériel de laboratoire** : savoir qui détient quel
   équipement, depuis quand, et alerter en cas de retard.

L'application mobile Flutter s'appuie sur Firebase comme backend. Trois rôles
partagent la même application avec des écrans et des droits distincts :
enseignant, étudiant et technicien.

## 2. Besoins fonctionnels

### 2.1 Présences
- L'enseignant ouvre une séance pour une matière.
- Un QR code est affiché et **renouvelé toutes les 30 secondes**.
- L'étudiant scanne le QR avec l'application.
- Le pointage n'est accepté que si l'étudiant est dans un **rayon de 150 m**
  autour du campus (contrôle GPS).
- Un étudiant ne peut pointer qu'**une seule fois** par séance.
- L'enseignant voit la **liste des présents en temps réel** et peut **clôturer**
  la séance.
- Le **taux de présence par matière** est calculé pour chaque étudiant.
- Un **export CSV** des présences est disponible.
- Un **justificatif d'absence** textuel peut être déposé.

### 2.2 Matériel
- Le technicien enregistre chaque équipement et génère une **étiquette QR
  imprimable**.
- Le scan de sortie enregistre l'étudiant emprunteur et la **date de retour
  prévue**.
- Le retour est enregistré par un second scan.
- Trois statuts : **disponible**, **prêté**, **en panne**.
- Les **retards** sont signalés dans l'application.
- L'**historique** est consultable par équipement et par étudiant.

## 3. Choix techniques

| Besoin | Solution retenue |
|---|---|
| Interface multiplateforme | Flutter 3.47 / Dart 3.13, Material 3 |
| Authentification | Firebase Authentication (email + mot de passe) |
| Base de données | Cloud Firestore (collections + temps réel) |
| Génération de QR | `qr_flutter` |
| Lecture de QR | `mobile_scanner` |
| GPS | `geolocator` |
| Étiquettes | `pdf` + `printing` (PDF A6 avec code-barres QR) |
| Dates françaises | `intl` |

**Injection simple.** Un objet `AppServices` regroupe `AuthService`,
`AppRepository` et `LocationService`, transmis aux écrans par constructeur.
Aucun package de gestion d'état n'est nécessaire : les flux Firestore
(`StreamBuilder`) suffisent pour le temps réel.

**Abstraction de la persistance.** L'interface `AppRepository` définit les
opérations (séances, présences, équipements, prêts). Deux implémentations
existent : `FirestoreRepository` et `DemoRepository` (en mémoire). Cela permet
de lancer l'application sans projet Firebase et de tester l'interface sans
réseau.

**Logique testable.** Le calcul des slots QR, le parsing des contenus, la
distance GPS, les statistiques et le CSV sont des fonctions pures, sans
dépendance à Flutter ni à Firebase, donc testables unitairement.

## 4. Modèle de données

### `users/{uid}`
| Champ | Type | Rôle |
|---|---|---|
| `nom` | string | Nom affiché |
| `matricule` | string | Identifiant étudiant |
| `email` | string | Email |
| `role` | string | `teacher`, `student` ou `technician` |

### `seances/{seanceId}`
| Champ | Type | Rôle |
|---|---|---|
| `matiere` | string | Matière |
| `teacherId` / `teacherName` | string | Enseignant propriétaire |
| `createdAt` | timestamp | Ouverture |
| `active` | bool | Pointage ouvert |
| `currentSlot` | int | Créneau QR courant (30 s) |
| `closedAt` | timestamp | Clôture |

### `presences/{seanceId}_{studentId}`
| Champ | Type | Rôle |
|---|---|---|
| `seanceId`, `matiere` | string | Séance et matière |
| `studentId`, `studentName`, `matricule` | string | Étudiant |
| `createdAt` | timestamp | Heure du pointage |
| `latitude`, `longitude` | number | Position GPS |
| `slot` | int | Créneau QR scanné |
| `justificatif` | string? | Motif d'absence |

L'identifiant déterministe `seanceId_studentId` garantit l'unicité du pointage
au niveau de la base, en plus du contrôle applicatif.

### `equipements/{equipementId}`
`nom`, `description`, `code` (QR), `statut`, `createdAt`.

### `prets/{pretId}`
`equipementId`, `equipementNom`, `studentId`, `studentName`, `matricule`,
`dateSortie`, `dateRetourPrevue`, `dateRetour?`.

## 5. Fonctionnement du QR code et anti-fraude

Le contenu du QR est :

```
EMIG-PRESENCE|v1|<seanceId>|<slot>
```

`slot` est l'index du créneau de 30 secondes :
`millisecondsSinceEpoch / 30000`. L'enseignant met à jour `currentSlot` dans le
document de séance à chaque changement de code.

À la validation, l'application étudiante :
1. vérifie le format et l'identifiant de séance ;
2. vérifie que le slot scanné est le slot courant (ou le précédent, tolérance
   d'un créneau pour la latence) ;
3. vérifie la position GPS (Haversine, rayon 150 m) ;
4. vérifie l'absence de pointage existant ;
5. écrit la présence dans Firestore.

Les règles Firestore répètent les contrôles 1, 2 et 4 **côté serveur** :
```
request.resource.data.slot == seance.currentSlot
seance.active == true
presenceId == seanceId + '_' + request.auth.uid
```
Ainsi, un client modifié, une capture d'écran du QR ou un ancien code ne
permettent pas de pointer frauduleusement. Le contrôle GPS, lui, est applicatif :
il décourage la fraude simple mais ne peut pas être considéré comme une preuve
absolue (un GPS peut être simulé sur un appareil rooté).

Les QR d'équipement utilisent un format distinct :
`EMIG-EQUIPEMENT|v1|<code>`.

## 6. Sécurité Firebase

Le fichier `firestore.rules` définit une fonction `role()` qui lit
`users/{uid}.role`. Les règles appliquent :

- **users** : lecture pour tout utilisateur connecté ; création de son propre
  document uniquement ; mise à jour sans changement de rôle ; suppression
  interdite.
- **seances** : création et mise à jour réservées à l'enseignant propriétaire ;
  seuls `currentSlot`, `active` et `closedAt` sont modifiables ; suppression
  réservée au propriétaire.
- **presences** : création par l'étudiant pour lui-même, séance active, slot
  courant ; mise à jour limitée à `justificatif` ; suppression interdite.
- **equipements / prets** : écriture réservée au technicien, lecture pour tous
  les connectés.

Les règles sont versionnées dans le dépôt (aucune clé secrète) et déployées
avec `firebase deploy --only firestore:rules`. Elles se testent avec
l'émulateur Firestore.

## 7. Gestion des erreurs et du hors-réseau

- **Firebase indisponible** : `initializeApp()` est tenté avec un délai de
  15 secondes ; en cas d'échec, l'application bascule en mode démonstration
  sans bloquer l'utilisateur.
- **Authentification** : messages distincts pour identifiants incorrects,
  compte existant, mot de passe trop court.
- **GPS** : service désactivé, permission refusée, délai dépassé et signal
  indisponible sont traités avec des messages explicites.
- **Scan** : caméra indisponible, QR illisible ou mauvais format ; une saisie
  manuelle du contenu est proposée en secours.
- **Doublon** : `DuplicatePresenceException` affichée clairement.
- **Réseau** : Firestore conserve un cache local et resynchronise ; le dépôt
  mémoire permet de démontrer l'application entièrement hors-ligne.
- **États d'écran** : chargement, liste vide et erreur avec bouton
  « Réessayer ».

## 8. Tests

Les tests s'exécutent avec `flutter test`.

| Fichier | Ce qui est vérifié |
|---|---|
| `qr_service_test.dart` | changement de slot toutes les 30 s, temps restant, parsing, QR valide, tolérance d'un créneau, expiration, mauvaise séance, QR équipement |
| `location_test.dart` | distance nulle, point dans le rayon, point hors rayon, symétrie de Haversine |
| `attendance_test.dart` | taux par matière, absences, doublons, justificatifs, en-tête CSV, échappement des `;` |
| `widget_test.dart` | affichage du formulaire et des comptes démo, refus d'un mauvais mot de passe, connexion d'un étudiant |

Le projet contient donc **plus de trois tests unitaires** et **un test de
widget**, conformément à la consigne.

## 9. Organisation du code

Le code est séparé en couches :

- `models` : objets métier et sérialisation Firestore ;
- `services` : logique métier pure et interfaces ;
- `data` : implémentations Firebase et mémoire ;
- `screen` : écrans par rôle (`teacher`, `student`, `technician`) ;
- `widgets` : composants réutilisables et formats ;
- `core` : configuration centralisée.

Cette séparation facilite les tests, le remplacement de la base et la lecture
du code.

## 10. Limites et perspectives

- Le justificatif est un texte : un upload de fichier (Firebase Storage)
  serait une évolution naturelle.
- L'export CSV est copié dans le presse-papiers ; un partage de fichier natif
  pourrait être ajouté.
- Les relances de retard sont in-app ; des notifications push via Firebase
  Cloud Messaging seraient plus efficaces.
- Le contrôle GPS est déclaratif ; une validation croisée avec le Wi-Fi du
  campus ou un Beacon renforcerait l'anti-fraude.
- Le mode démonstration ne persiste pas les données.
- Les coordonnées du campus sont fictives et doivent être ajustées.

## 11. Conclusion

Le projet couvre l'ensemble des exigences : authentification Firebase, trois
rôles aux droits différenciés, QR renouvelé toutes les 30 secondes, contrôle
GPS, unicité du pointage, temps réel, clôture, statistiques, export CSV,
justificatif, gestion complète du matériel avec étiquettes QR, statuts,
retards et historiques. Les règles de sécurité sont écrites et versionnées,
les erreurs et le hors-réseau sont gérés, et les tests unitaires et de widget
valident la logique critique.
