extends RefCounted
## Generic screen text (menus, setup, results, settings, handoff, dialogs):
## base of txt_ui.gd, use as `Txt.UI.MENU_LOCAL`, never directly.

# --- Common -------------------------------------------------------------------
const APP_TITLE := "CHALEUR"
const APP_TAGLINE := "Course de bolides, cartes sur table"
const BACK := "Retour"
const CANCEL := "Annuler"
const START := "Démarrer"
const OK := "OK"
const CONFIRM := "Confirmer"
const GOT_IT := "Compris"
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
const SETUP_HANDICAP_HINT := "Handicap\n−1 ou −2 Chaleur dans le moteur au départ, pour équilibrer les niveaux."
const SETUP_GARAGE := "Module Garage"
const GARAGE_OFF := "Sans Garage"
const GARAGE_DRAFT := "Repêchage"
const GARAGE_DRAFT_HINT := "Trois rondes : chacun choisit à tour de rôle 3 améliorations sur un marché commun."
const GARAGE_QUICK := "Départ rapide"
const GARAGE_QUICK_HINT := "Chaque voiture reçoit 3 améliorations de base au hasard."
const GARAGE_REGULAR := "Cartes de base"
const GARAGE_ADVANCED := "Cartes avancées"
const SETUP_SEED_HINT := "La même graine rejoue exactement la même course."
const SETUP_SEED_RANDOM := "Aléatoire"
const SETUP_ADVANCED := "Options avancées"
const SETUP_START := "Prendre le départ"
const REPLACE_SAVE_TITLE := "Remplacer la course sauvegardée ?"
const REPLACE_SAVE_BODY := "Une course est déjà en cours. La nouvelle course effacera sa sauvegarde."
const SETUP_NEED_HUMAN_HINT := "Sans pilote humain, tu regardes les ordinateurs s'affronter."
const SEAT_HUMAN := "Humain"
const SEAT_BOT := "Ordinateur"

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
const GARAGE_PICK := "Prendre cette carte"
const GARAGE_REVIEW_TITLE := "Vos voitures sont prêtes"
const GARAGE_READY := "Prêt pour le départ"
const GARAGE_WAITING_READY := "En attente des autres pilotes…"

# --- Handoff (hot-seat) -------------------------------------------------------------
const HANDOFF_BODY := "Passe l'appareil. Les autres pilotes ne regardent pas l'écran !"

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


## Handoff button: "Je suis Léa — afficher ma main".
static func handoff_button(name: String) -> String:
	return "Je suis %s — afficher ma main" % name


## Rank for results ("1er", "2e"…; "Non classé" if 0).
static func rank_label(rank: int) -> String:
	if rank <= 0:
		return "Non classé"
	return "1er" if rank == 1 else "%de" % rank
