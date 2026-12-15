# Chaleur - Pédale su'l'coin d'la yeule

Adaptation numérique **non officielle**, en français, du jeu de société
**Heat: Pedal to the Metal** (règles de base et module Garage). Version 2, réécrite de zéro avec Godot 4.7.

> *Heat: Pedal to the Metal* est un jeu d'Asger Harding Granerud et Daniel
> Skjold Pedersen, publié par Days of Wonder. Chaleur est un projet de fans,
> gratuit, sans lien avec les auteurs ni avec l'éditeur. Il ne reproduit pas le
> livret de règles : procurez-vous le jeu, il en vaut la peine.

## Fonctionnalités

- **Course locale** de 1 à 6 voitures sur un même écran (*hot-seat*) : chaque
  humain planifie en secret derrière un écran de passation.
- **Bots** à trois niveaux : Prudent, Équilibré, Agressif.
- **Module Garage** : repêchage des cartes Amélioration (complet ou départ
  rapide) et symboles avancés (Accélération, Recyclage, Récupération, Jeu
  direct…). Chaque effet facultatif reste un choix explicite du joueur.
- **Jeu en ligne** : l'hôte fait autorité ; connexion directe par IP (UPnP si
  possible) ou par serveur relais [noray](https://github.com/foxssake/noray)
  avec un code à partager. Reconnexion après une coupure ; un bot peut reprendre
  un siège abandonné.
- Deux circuits (Limoilou, Orsainville), nombre de tours réglable, handicap de
  Chaleur par joueur.
- Suivi des 9 étapes du tour, journal de course, aide contextuelle et écran
  « Comment jouer ».
- Sauvegarde automatique de la course locale (« Reprendre la course » au menu).
- Musique dynamique originale : un thème principal pour les menus et une chanson
  par circuit (choisie dans l'éditeur), calme pendant les décisions et plus
  intense pendant la résolution du tour ; effets sonores, vitesse d'animation
  réglable.

## Jouer rapidement

1. Téléchargez l'archive de votre plateforme dans les
   [*Releases*](../../releases) (Linux ou Windows, x86_64), décompressez-la et
   lancez `Chaleur.x86_64` ou `Chaleur.exe`.
2. Menu principal → **Course locale** : choisissez le circuit, les sièges
   (Humain ou Bot + niveau), éventuellement le module Garage, puis **Entrée**.
3. À chaque manche, choisissez votre rapport et vos cartes, puis validez.
   Pendant la résolution, le panneau d'action liste ce que vous pouvez faire
   (Boost, Refroidissement, Aspiration, symboles des Améliorations…) ; les
   actions impossibles indiquent pourquoi.

En ligne : **En ligne** → *Héberger une partie* (partagez le code ou votre
adresse IP) ou *Rejoindre une partie*. Le mode relais demande l'adresse d'un
serveur noray (**Options** → *Serveur relais*).

## Contrôles

| Touche | Action |
|---|---|
| Entrée | Action principale (valider le plan, terminer la réaction…) |
| Échap | Retour ; menu pause pendant la course |
| ↑ / ↓ ou 1–4 (sélecteur de rapport) | Changer de rapport |
| ← / → puis Espace (main) | Parcourir la main, (dé)sélectionner une carte |
| 1–9 (main) | (Dé)sélectionner directement la n-ième carte |
| Espace | Passer l'animation en cours |
| J | Ouvrir / fermer le journal |
| H | Aide sur l'étape en cours |
| C | Recentrer la caméra |
| R (résultats) | Rejouer |
| F11 ou Alt+Entrée | Plein écran |
| Tab | Passer du sélecteur de rapport à la main, puis au bouton principal |
| Molette, glisser, double-clic | Zoom, déplacement et recentrage du plateau |

Les raccourcis sont rappelés en petites touches sur les boutons.

## Lancer depuis les sources

Prérequis : [Godot 4.7.2](https://godotengine.org/download/archive/4.7.2-stable/)
(version standard, pas .NET) accessible comme `godot` (ou via
`GODOT=/chemin/vers/godot`), plus `bash` et `flock` (Linux).

```bash
tools/godot.sh --headless --import     # premier lancement : import des ressources
tools/godot.sh                         # lance le jeu (sans le son, par défaut)
CHALEUR_AUDIO=1 tools/godot.sh         # avec le son
tools/godot.sh -- --demo-race --fast   # course de démonstration entre bots
```

On peut aussi ouvrir `game/project.godot` dans l'éditeur Godot.

## Tests

```bash
tools/test.sh          # toute la suite GUT (game/tests/unit)
tools/test.sh core     # un seul dossier : core, session, net, race, ui…
```

La CI GitHub (`.github/workflows/ci.yml`) exécute la même commande à chaque
*push* et *pull request*.

## Compiler une version

```bash
tools/export.sh --zip  # build/linux/, build/windows/ et build/dist/*.zip
tools/smoke.sh         # lance la version Linux exportée, sans écran ni son
```

Il faut les modèles d'exportation de Godot 4.7.2. Pousser une étiquette `v*`
déclenche `.github/workflows/release.yml`, qui publie les archives Linux et
Windows dans une *Release* GitHub. Détails : [docs/BUILD.md](docs/BUILD.md).

## Structure du projet

| Dossier | Contenu |
|---|---|
| `game/core/` | Moteur de règles pur et déterministe (aucun nœud, aucun disque), bots |
| `game/track/` | Géométrie des circuits (spline, cases, virages), chargement JSON |
| `game/session/` | Partie en cours (autoload `Session`), sauvegarde, réglages, options de lancement |
| `game/net/` | Jeu en ligne : ENet, noray, UPnP, protocole |
| `game/presentation/` | Plateau, cartes, effets, écran de course (réalisateur d'animations, HUD) |
| `game/ui/` | Écrans, kit de composants, thème et **tous les textes français** (`ui/text/`) |
| `game/audio/` | Effets sonores et musique dynamique |
| `game/assets/` | Circuits, polices, sons, musique |
| `game/tests/` | Tests GUT (`tests/unit/<domaine>/`) |
| `tools/` | Scripts : lancement de Godot, tests, export, génération des sons |
| `docs/` | Conception, audits, captures d'écran |

## Documentation

- [docs/DESIGN.md](docs/DESIGN.md) : architecture, décisions de règles, contrats entre modules.
- [docs/BUILD.md](docs/BUILD.md) : outils de développement, captures, export, CI.
- `docs/audit/` : spécification des règles (`rules-core.md`, `rules-garage.md`) et audits de la v1.
- READMEs des modules : [core](game/core/README.md), [session](game/session/README.md),
  [net](game/net/README.md), [track](game/track/README.md),
  [plateau](game/presentation/board/README.md), [kit d'interface](game/ui/kit/README.md),
  [audio](game/audio/README.md).

## Remerciements

- Polices Archivo Black et Barlow Condensed (SIL Open Font License).
- Musique : chansons originales synthétisées par nos outils (`tools/music/`),
  certaines parties rendues avec la SoundFont FluidR3_GM de Frank Wen (licence
  MIT) ; chanson « Coop » faite des boucles d'Antronical (Looperman). Détails :
  [game/assets/music/SOURCES.md](game/assets/music/SOURCES.md).
- Effets sonores : surtout synthétisés (`tools/sfx/`), plus trois
  enregistrements Pixabay repris de la v1 (auteurs : DRAGON-STUDIO,
  freesound_community, PeekabooLabCreative, StudioKolomna, Tunetank,
  Universfield).
- Tests : [GUT](https://github.com/bitwes/Gut). Réseau : addon netfox.noray.
