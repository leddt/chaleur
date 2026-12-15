extends "res://ui/text/txt_ui_common.gd"
## Screen text: generic strings in the base (txt_ui_common.gd), per-screen
## ones here (menu footer, how to play, setup, garage, results).
## Use as `Txt.UI.MENU_LOCAL`, `Txt.UI.stat_label("heat_paid")`.
## Screen authors: append new strings to one of these two (or to txt_race.gd
## for the race screen); keep sections tidy.

# --- Screens: main menu, lobby, settings ----------------------------------------
const MENU_FOOTER := "Adaptation numérique non officielle de « Heat: Pedal to the Metal »"
const LOBBY_EYEBROW := "Multijoueur"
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


## Garage help legend entry: "Retournement (obligatoire)".
static func howto_symbol_label(symbol_name: String, mandatory: bool) -> String:
	return "%s (obligatoire)" % symbol_name if mandatory else symbol_name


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
const SETUP_LAST_SEAT := "Il faut au moins un pilote."
const SETUP_FULL := "La grille est complète : 6 voitures au maximum."
const SETUP_ADD_HUMAN_TIP := "Ajouter un pilote humain, qui joue sur cet appareil."
const SETUP_ADD_BOT_TIP := "Ajouter un pilote ordinateur."


## Seat kind button tooltip (says what a click does).
static func setup_kind_tip(bot: bool) -> String:
	if bot:
		return "Pilote ordinateur\nClique pour le confier à un humain."
	return "Pilote humain (sur cet appareil)\nClique pour le confier à l'ordinateur."


static func seat_fallback_name(n: int) -> String:
	return "Pilote %d" % n


static func setup_error_name_empty(seat: int) -> String:
	return "Donne un nom au pilote %d." % seat


static func setup_error_name_twice(name: String) -> String:
	return "Deux pilotes s'appellent « %s » : choisis des noms différents." % name


## Swatch tooltip: "Bleu — clique pour changer de couleur".
static func setup_color_tip(color_name: String) -> String:
	return "%s — clique pour changer de couleur" % color_name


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
