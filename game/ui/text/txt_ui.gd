extends RefCounted
## Generic screen text (menus, setup, results, settings, handoff, dialogs).
## Use as `Txt.UI.MENU_LOCAL`, `Txt.UI.stat_label("heat_paid")`.
## Screen authors: append new strings HERE (generic) or in txt_race.gd (race
## screen); do not create other txt_* files. Keep sections tidy.

# --- Common -------------------------------------------------------------------
const APP_TITLE := "CHALEUR"
const APP_TAGLINE := "Course de bolides, cartes sur table"
const BACK := "Retour"
const CANCEL := "Annuler"
const CONFIRM := "Confirmer"
const CLOSE := "Fermer"
const CONTINUE := "Continuer"
const START := "Démarrer"
const OK := "OK"
const YES := "Oui"
const NO := "Non"
const MENU := "Menu"
const HELP := "Aide"
const JOURNAL := "Journal"
const SETTINGS := "Options"
const LOADING := "Chargement…"
const ERROR_TITLE := "Oups"

# --- Main menu ------------------------------------------------------------------
const MENU_RESUME := "Reprendre la course"
const MENU_LOCAL := "Course locale"
const MENU_ONLINE := "En ligne"
const MENU_HOW_TO := "Comment jouer"
const MENU_SETTINGS := "Options"
const MENU_QUIT := "Quitter"
const MENU_ONLINE_SOON := "Le jeu en ligne arrive bientôt."
const QUIT_GAME_TITLE := "Quitter Chaleur ?"
const QUIT_GAME_BODY := "Ta course en cours est sauvegardée."

# --- Setup ---------------------------------------------------------------------------
const SETUP_TITLE := "Course locale"
const SETUP_TRACK := "Circuit"
const SETUP_LAPS := "Tours"
const SETUP_PLAYERS := "Pilotes"
const SETUP_ADD_SEAT := "Ajouter un pilote"
const SETUP_REMOVE_SEAT := "Retirer ce pilote"
const SETUP_NAME_PLACEHOLDER := "Nom du pilote"
const SETUP_COLOR := "Couleur"
const SETUP_HANDICAP := "Handicap"
const SETUP_HANDICAP_HINT := "Retire de la Chaleur du moteur au départ, pour équilibrer les niveaux."
const SETUP_GARAGE := "Module Garage"
const SETUP_GARAGE_HINT := "Ajoute des cartes Amélioration choisies avant la course."
const GARAGE_OFF := "Sans Garage"
const GARAGE_DRAFT := "Repêchage"
const GARAGE_DRAFT_HINT := "Trois rondes : chacun choisit à tour de rôle 3 améliorations sur un marché commun."
const GARAGE_QUICK := "Départ rapide"
const GARAGE_QUICK_HINT := "Chaque voiture reçoit 3 améliorations de base au hasard."
const GARAGE_REGULAR := "Cartes de base"
const GARAGE_ADVANCED := "Cartes avancées"
const SETUP_SEED := "Graine de la course"
const SETUP_SEED_HINT := "La même graine rejoue exactement la même course."
const SETUP_SEED_RANDOM := "Aléatoire"
const SETUP_ADVANCED := "Options avancées"
const SETUP_START := "Prendre le départ"
const REPLACE_SAVE_TITLE := "Remplacer la course sauvegardée ?"
const REPLACE_SAVE_BODY := "Une course est déjà en cours. La nouvelle course effacera sa sauvegarde."
const SETUP_NEED_HUMAN_HINT := "Sans pilote humain, tu regardes les ordinateurs s'affronter."
const SEAT_HUMAN := "Humain"
const SEAT_BOT := "Ordinateur"
const SEAT_REMOTE := "En ligne"

const _DEFAULT_NAMES: Array[String] = ["Léa", "Max", "Zoé", "Hugo", "Inès", "Noah"]
const _BOT_LEVELS: Array[String] = ["Prudent", "Équilibré", "Agressif"]
const _BOT_LEVEL_HINTS: Array[String] = [
	"Garde de la Chaleur en réserve et freine tôt.",
	"Prend des risques mesurés.",
	"Pousse le moteur et vise les aspirations.",
]
const _HANDICAPS: Array[String] = ["Aucun", "−1 Chaleur", "−2 Chaleur"]

# --- Garage screen --------------------------------------------------------------------
const GARAGE_TITLE := "Garage"
const GARAGE_MARKET := "Marché"
const GARAGE_PICK := "Prendre cette carte"
const GARAGE_MY_PICKS := "Mes améliorations"
const GARAGE_REVIEW_TITLE := "Vos voitures sont prêtes"
const GARAGE_READY := "Prêt pour le départ"
const GARAGE_WAITING_READY := "En attente des autres pilotes…"

# --- Handoff (hot-seat) -------------------------------------------------------------
const HANDOFF_BODY := "Passe l'appareil. Les autres pilotes ne regardent pas l'écran !"
const HANDOFF_HIDDEN := "Main cachée"

# --- Leaving a race ---------------------------------------------------------------------
const PAUSE_TITLE := "Pause"
const PAUSE_RESUME := "Reprendre"
const PAUSE_QUIT := "Quitter vers le menu"
const PAUSE_ABANDON := "Abandonner la course"
const QUIT_RACE_TITLE := "Quitter la course ?"
const QUIT_RACE_BODY := "La course est sauvegardée : tu pourras la reprendre depuis le menu."
const ABANDON_TITLE := "Abandonner la course ?"
const ABANDON_BODY := "La sauvegarde sera effacée. Cette action est définitive."

# --- Results ----------------------------------------------------------------------------
const RESULTS_TITLE := "Résultats"
const RESULTS_PODIUM := "Podium"
const RESULTS_STATS := "Statistiques"
const RESULTS_REPLAY := "Rejouer"
const RESULTS_REPLAY_HINT := "Mêmes pilotes, même circuit, nouvelle donne."
const RESULTS_NEW := "Nouvelle course"
const RESULTS_MENU := "Menu principal"
const RESULTS_WINNER := "Victoire"

const _STATS := {
	"heat_paid": ["Chaleur dépensée", "Toute la Chaleur payée : virages, changements de rapport, boosts, améliorations."],
	"heat_corner": ["Chaleur aux virages", "Payée en passant des virages au-dessus de la limite."],
	"heat_shift": ["Chaleur aux rapports", "Payée pour des changements de deux rapports."],
	"heat_boost": ["Chaleur en boosts", "Payée pour des boosts."],
	"heat_upgrade": ["Chaleur en améliorations", "Payée pour les coûts des améliorations."],
	"cooldowns": ["Refroidissements", "Cartes Chaleur renvoyées au moteur."],
	"spin_outs": ["Tête-à-queue", "Virages ratés faute de Chaleur."],
	"stress_taken": ["Stress reçu", "Cartes Stress prises lors des tête-à-queue."],
	"slipstreams": ["Aspirations", "Aspirations prises."],
	"boosts": ["Boosts", "Boosts utilisés."],
	"adrenaline": ["Adrénaline", "Fois où l'Adrénaline a servi."],
	"max_speed": ["Vitesse max", "Plus grande Vitesse en un tour."],
	"corners_passed": ["Virages passés", "Virages franchis sans tête-à-queue."],
	"corners_clean": ["Virages parfaits", "Virages franchis sans payer de Chaleur."],
	"blocked": ["Fois bloqué", "Déplacements raccourcis par les voitures devant."],
	"spaces": ["Cases parcourues", "Distance totale parcourue."],
	"symbols_used": ["Symboles utilisés", "Symboles d'amélioration utilisés (Garage)."],
}

# --- Settings -----------------------------------------------------------------------------
const SETTINGS_TITLE := "Options"
const SETTINGS_AUDIO := "Son"
const SETTINGS_VOLUME_MASTER := "Volume général"
const SETTINGS_VOLUME_MUSIC := "Musique"
const SETTINGS_VOLUME_SFX := "Effets"
const SETTINGS_VOLUME_UI := "Interface"
const SETTINGS_VOLUME_AMBIENCE := "Ambiance (foule)"
const SETTINGS_DISPLAY := "Affichage"
const SETTINGS_FULLSCREEN := "Plein écran"
const SETTINGS_ANIM_SPEED := "Vitesse des animations"
const ANIM_NORMAL := "Normale"
const ANIM_FAST := "Rapide"
const ANIM_INSTANT := "Instantanée"
## Animation speeds (Settings.anim_speed values) → labels, feminine like
## "vitesse". The single source for the settings screen and the race toggle.
const _ANIM_LABELS := {1.0: ANIM_NORMAL, 1.6: ANIM_FAST, 0.0: ANIM_INSTANT}
const SETTINGS_GAME := "Jeu"
const SETTINGS_HINTS := "Astuces contextuelles"
const SETTINGS_NETWORK := "Réseau"
const SETTINGS_NORAY := "Serveur relais"

# --- How to play ------------------------------------------------------------------------
const HOWTO_TITLE := "Comment jouer"
const HOWTO_GLOSSARY := "Lexique"


## Suggested driver name for seat [param i] ("Léa", "Max"…).
static func default_name(i: int) -> String:
	return _DEFAULT_NAMES[posmod(i, _DEFAULT_NAMES.size())]


## "Prudent" / "Équilibré" / "Agressif" (SeatInfo / BotDriver levels).
static func bot_level_name(level: int) -> String:
	return _BOT_LEVELS[clampi(level, 0, _BOT_LEVELS.size() - 1)]


static func bot_level_hint(level: int) -> String:
	return _BOT_LEVEL_HINTS[clampi(level, 0, _BOT_LEVEL_HINTS.size() - 1)]


## "Ordinateur · Agressif".
static func bot_label(level: int) -> String:
	return "%s · %s" % [SEAT_BOT, bot_level_name(level)]


static func handicap_label(n: int) -> String:
	return _HANDICAPS[clampi(n, 0, _HANDICAPS.size() - 1)]


## "Normale" / "Rapide" / "Instantanée" for a Settings.anim_speed value.
static func anim_speed_label(speed: float) -> String:
	for k: float in _ANIM_LABELS.keys():
		if is_equal_approx(k, speed):
			return _ANIM_LABELS[k]
	return ANIM_NORMAL


static func laps_label(n: int) -> String:
	return "%d tour%s" % [n, "s" if n > 1 else ""]


## "69 cases · 4 virages".
static func track_info(spaces: int, corners: int) -> String:
	return "%d cases · %d virage%s" % [spaces, corners, "s" if corners > 1 else ""]


## Results stat label for a MatchStats key ("Chaleur dépensée").
static func stat_label(key: String) -> String:
	return str(_STATS.get(key, ["Statistique", ""])[0])


## Tooltip of a results stat.
static func stat_hint(key: String) -> String:
	return str(_STATS.get(key, ["", ""])[1])


static func stat_keys() -> Array[String]:
	var out: Array[String] = []
	for k: String in _STATS:
		out.append(k)
	return out


## "Limoilou · Manche 4 · Léa, Max" for the "Reprendre" button.
static func resume_detail(track_name: String, round_number: int, names: Array) -> String:
	var who := ", ".join(PackedStringArray(names.map(func(n: Variant) -> String: return str(n))))
	var parts: PackedStringArray = [track_name]
	if round_number > 0:
		parts.append("Manche %d" % round_number)
	else:
		parts.append("Garage")
	if who != "":
		parts.append(who)
	return " · ".join(parts)


## "Au tour de Léa" (hot-seat handoff title).
static func handoff_title(name: String) -> String:
	return "Au tour %s" % preload("res://ui/text/txt_events.gd").de(name)


## Handoff button: "Je suis Léa — afficher ma main".
static func handoff_button(name: String) -> String:
	return "Je suis %s — afficher ma main" % name


## Hidden-hand cover in RESOLVE: "Main de Léa — afficher".
static func hand_cover(name: String) -> String:
	return "Main %s — afficher" % preload("res://ui/text/txt_events.gd").de(name)


## Rank for results ("1er", "2e"…; "Non classé" if 0).
static func rank_label(rank: int) -> String:
	if rank <= 0:
		return "Non classé"
	return "1er" if rank == 1 else "%de" % rank


# --- Screens: main menu, lobby, settings ----------------------------------------
const MENU_FOOTER := "Adaptation numérique non officielle de « Heat: Pedal to the Metal »"
const LOBBY_EYEBROW := "Multijoueur"
const LOBBY_SOON_TITLE := "Bientôt en ligne"
## [icon, text] lines of the online placeholder.
const LOBBY_PLANNED := [
	["network", "Héberge une course et partage un code d'invitation à tes amis."],
	["human", "Chacun pilote depuis son propre appareil, sa main reste secrète."],
	["bot", "Complète la grille avec des pilotes ordinateur."],
]
const LOBBY_MEANWHILE := "En attendant, la course locale se joue à plusieurs sur un même appareil, chacun son tour."
const SETTINGS_EYEBROW := "Réglages"
const SETTINGS_AUDIO_HINT := "Relâche un curseur pour entendre un exemple."
const SETTINGS_ANIM_HINT := "Rapide accélère les déplacements et les cartes ; Instantanée les supprime."
const SETTINGS_HINTS_HINT := "Petites bulles d'aide la première fois que tu découvres une étape."
const SETTINGS_NORAY_PLACEHOLDER := "adresse ou adresse:port"
const SETTINGS_NORAY_HINT := "Serveur qui relie les joueurs en ligne. Laisse vide si tu ne sais pas."

# --- Screens: how to play -----------------------------------------------------------
const HOWTO_EYEBROW := "Règles"
const HOWTO_PREV := "Précédent"
const HOWTO_NEXT := "Suivant"
const HOWTO_FIRST := "C'est la première page."
const HOWTO_LAST := "C'est la dernière page."
const HOWTO_ART_ENGINE := "Moteur"
const HOWTO_ART_DECK := "Pioche"
const HOWTO_ART_HAND := "Main"
## Checklist examples: [label, detail, button].
const HOWTO_ROWS := [
	["Adrénaline", "+1 case de déplacement", "Utiliser"],
	["Refroidissement", "+1 carte Chaleur vers le moteur", ""],
	["Refroidir", "1 restant · Chaleur de ta main → moteur", "Refroidir"],
	["Boost", "1 Chaleur : retourne jusqu'à une carte Vitesse", "Booster"],
]
const _HOWTO_GROUPS: Array[String] = ["Les bases", "Les 9 étapes", "En détail", "Lexique"]
const _HOWTO_CAPTIONS := {
	"overview": "Cartes Vitesse 1 à 4, Chaleur et Stress : ton paquet. Moteur, pioche et main à surveiller.",
	"round": "En haut de l'écran : planification (étapes 1-2), puis résolution, une voiture à la fois.",
	"step_SHIFT": "De la 2e à la 4e d'un coup : un saut de deux rapports, 1 Chaleur.",
	"step_PLAY": "En 3e : trois cartes, choisies en secret.",
	"step_REVEAL": "Vitesse 3 + Stress retourné en 2 = 5 cases.",
	"step_ADRENALINE": "Deux bonus pour la voiture en queue de peloton.",
	"step_REACT": "La liste d'actions de ton tour : refroidir, booster, symboles.",
	"step_SLIPSTREAM": "Juste derrière une voiture : 2 cases gratuites.",
	"step_CORNER": "Vitesse 6 dans un virage limité à 3 : 3 Chaleur à payer.",
	"step_DISCARD": "Chaleur et Stress restent coincés dans ta main.",
	"step_REPLENISH": "Toujours 7 cartes en main au début de ton tour.",
	"heat": "La Chaleur passe du moteur à ton paquet, puis encombre ta main.",
	"corners": "Le panneau rond donne la limite du virage.",
	"slipstream": "L'aspiration ne compte pas dans ta Vitesse aux virages.",
	"garage": "Trois améliorations par voiture, choisies au repêchage.",
	"glossary": "Case d'arrivée pleine : tu t'arrêtes juste derrière.",
}


## "Les bases", "Les 9 étapes", "En détail", "Lexique".
static func howto_group(i: int) -> String:
	return _HOWTO_GROUPS[clampi(i, 0, _HOWTO_GROUPS.size() - 1)]


## Caption under a help page illustration ("" if none).
static func howto_caption(page_id: String) -> String:
	return str(_HOWTO_CAPTIONS.get(page_id, ""))


# --- Screens: setup ---------------------------------------------------------------------
const SETUP_EYEBROW := "Nouvelle course"
const SETUP_GARAGE_OFF_HINT := "Course classique : chaque voiture part avec ses cartes de départ."
const SETUP_NAME := "Nom"
const SETUP_DRIVER := "Pilote"
const SETUP_LEVEL := "Niveau"
const SETUP_SEED_SHORT := "Graine"
const SETUP_ERROR_SEED := "La graine doit être un nombre entier positif."
const SETUP_HUMAN_NOTE := "Sur cet appareil"
const SETUP_LAST_SEAT := "Il faut au moins un pilote."
const SETUP_FULL := "La grille est complète : 6 voitures au maximum."
const SETUP_KIND_TIP := "Clique pour alterner entre un pilote humain et un pilote ordinateur."


static func seat_fallback_name(n: int) -> String:
	return "Pilote %d" % n


static func setup_error_name_empty(seat: int) -> String:
	return "Donne un nom au pilote %d." % seat


static func setup_error_name_twice(name: String) -> String:
	return "Deux pilotes s'appellent « %s » : choisis des noms différents." % name


## Swatch tooltip: "Bleu — clique pour changer de couleur".
static func setup_color_tip(color_name: String) -> String:
	return "%s — clique pour changer de couleur" % color_name


static func setup_default_laps(n: int) -> String:
	return "%s par défaut" % laps_label(n)


## "Pilotes · 4/6".
static func setup_seat_count(n: int, max_seats: int) -> String:
	return "%s · %d/%d" % [SETUP_PLAYERS, n, max_seats]


## Footer status when the setup is valid.
static func setup_ready(humans: int, total: int) -> String:
	var bots := total - humans
	var parts: PackedStringArray = ["%d humain%s" % [humans, "s" if humans > 1 else ""]]
	if bots > 0:
		parts.append("%d ordinateur%s" % [bots, "s" if bots > 1 else ""])
	return "Prêt : " + " et ".join(parts) + "."


# --- Screens: garage ---------------------------------------------------------------------
const GARAGE_EYEBROW := "Préparation des voitures"
const GARAGE_REVIEW_EYEBROW := "Dernière vérification"
const GARAGE_HELP := "Le Garage"
const GARAGE_ROSTER := "Écuries"
const GARAGE_PICKED := "a choisi"
const GARAGE_PICKING := "choisit…"
const GARAGE_SELECT_HINT := "Clique sur une carte pour lire son effet, puis prends-la (double-clic ou Entrée)."
const GARAGE_WATCH_HINT := "Les choix sont publics : regarde ce que prennent tes adversaires."
const GARAGE_WAIT := "Patiente un instant…"
const GARAGE_PICK_FIRST := "Choisis d'abord une carte du marché."
const GARAGE_HOTSEAT_HINT := "Les choix sont visibles de tous : inutile de cacher l'écran."
const GARAGE_REVIEW_HINT := "Ces 3 améliorations seront mélangées dans ton paquet pour le départ."
const GARAGE_IS_READY := "Prêt"
const GARAGE_INTRO_EYEBROW := "Module Garage"
const GARAGE_INTRO_TITLE := "Construis ta voiture"
## [icon, title, text] points of the Garage introduction.
const GARAGE_INTRO_POINTS := [
	["deck", "Un marché commun", "À chaque ronde, des cartes Amélioration sont posées face visible : une par pilote, plus trois."],
	["arrow_right", "Chacun son tour", "Rondes 1 et 3 : de l'arrière vers l'avant de la grille. Ronde 2 : de l'avant vers l'arrière."],
	["check", "Trois améliorations", "Une carte par ronde. Elles rejoignent ton paquet à la place des cartes de départ."],
]
const GARAGE_INTRO_NOTE := "Tous les choix sont visibles de tous. Survole une carte pour lire son effet complet."
const GARAGE_INTRO_GO := "C'est parti"


## "Ronde 2/3".
static func garage_round(round_number: int, rounds: int) -> String:
	return "Ronde %d/%d" % [round_number, rounds]


## Pick direction of a draft round (core: rounds 1 and 3 back to front).
static func garage_order_hint(round_number: int) -> String:
	if round_number == 2:
		return "De l'avant vers l'arrière de la grille"
	return "De l'arrière vers l'avant de la grille"


## "À Léa de choisir".
static func garage_your_pick(name: String) -> String:
	return "À %s de choisir" % name


## "Max réfléchit…" (computer picking).
static func garage_bot_picking(name: String) -> String:
	return "%s réfléchit…" % name


static func garage_not_your_pick(name: String) -> String:
	return "C'est à %s de choisir." % name


## Review footer: "En attente de 2 pilotes…" / everyone ready.
static func garage_waiting(n: int) -> String:
	if n <= 0:
		return "Tout le monde est prêt : départ !"
	return "En attente de %d pilote%s…" % [n, "s" if n > 1 else ""]


# --- Screens: results ----------------------------------------------------------------------

## "Limoilou · 2 tours".
static func results_eyebrow(track_name: String, laps: int) -> String:
	return "%s · %s" % [track_name, laps_label(laps)]


## "Léa l'emporte !".
static func results_winner(name: String) -> String:
	return "%s l'emporte !" % name
const GARAGE_BOT_CHECKING := "Vérifie sa voiture…"
