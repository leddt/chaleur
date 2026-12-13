extends RefCounted
## Track editor screen text (modes, inspectors, status-bar hints, dialogs).
## Use as `Txt.Editor.X`. Library / validation sentences: Txt.Tracks.
##
## [codeblock]
## Txt.Editor.mode_name(TrackEditorState.Mode.TRACE)   # "Tracé"
## Txt.Editor.hint(&"trace")                          # status bar help
## Txt.Editor.summary(69, 7, 7)                       # "69 cases · 7 virages · 7 secteurs"
## [/codeblock]

const Hints := preload("res://ui/text/txt_editor_hints.gd")

const EYEBROW := "Éditeur de circuit"
const DIRTY_MARK := " ●"
const DIRTY_TOOLTIP := "Modifications non enregistrées"

# Header actions
const SAVE := "Enregistrer"
const SAVE_TOOLTIP := "Enregistrer le circuit (Ctrl+S)"
const SAVE_COPY := "Copie"
const SAVE_COPY_TOOLTIP := "Enregistrer une copie dans « Mes circuits »"
const DUPLICATE := "Dupliquer pour modifier"
const TRY := "Essayer"
const TRY_TOOLTIP := "Enregistrer puis lancer une course rapide sur ce circuit"
const UNDO := "Annuler"
const UNDO_TOOLTIP := "Annuler (Ctrl+Z)"
const REDO := "Rétablir"
const REDO_TOOLTIP := "Rétablir (Ctrl+Y)"
const FIT := "Recadrer"
const FIT_TOOLTIP := "Voir tout le circuit (F)"
const CARS := "Voitures"
const CARS_TOOLTIP := "Afficher les voitures d'aperçu"

# Disabled reasons
const READ_ONLY_REASON := "Circuit officiel : lecture seule. Duplique-le pour le modifier."
const NOTHING_TO_UNDO := "Rien à annuler"
const NOTHING_TO_REDO := "Rien à rétablir"
const SAVED_REASON := "Aucune modification à enregistrer"
const FIX_FIRST := "À corriger avant d'enregistrer : %s"

# Banners
const BANNER_READ_ONLY := "Circuit officiel — lecture seule. Tu peux tout regarder ; pour le modifier, duplique-le dans « Mes circuits »."
const BANNER_BUILTIN := "Circuit officiel — mode développeur : « Enregistrer » écrit le fichier livré avec le jeu (%s)."

# Toasts and dialogs
const SAVED := "Circuit enregistré."
const SAVED_COPY := "Copie enregistrée : « %s »."
const SAVED_BUILTIN := "Circuit officiel enregistré."
const OPEN_FAILED := "Impossible d'ouvrir ce circuit : un nouveau circuit a été créé."
const LOCKED := "Lecture seule : duplique ce circuit pour le modifier."
const TRY_FAILED := "Impossible de lancer la course : %s"
const LEAVE_TITLE := "Enregistrer avant de quitter ?"
const LEAVE_BODY := "Les modifications de « %s » seront perdues si tu quittes sans enregistrer."
const LEAVE_BODY_NEW := "« %s » n'a jamais été enregistré : tout le circuit sera perdu si tu quittes sans enregistrer."
const LEAVE_SAVE := "Enregistrer et quitter"
const LEAVE_OK := "Quitter sans enregistrer"
const LEAVE_CANCEL := "Continuer l'édition"
const COPY_READY := "Copie « %s » prête : modifie-la puis enregistre-la."
const COPY_UNSAVED := "Copie non enregistrée : « Enregistrer » la crée dans « Mes circuits »."
const TRY_DRIVER := "Pilote"
const TRY_BOTS: Array[String] = ["Max", "Inès"]

# Modes (TrackEditorState.Mode order)
const MODES: Array[String] = ["Tracé", "Cases", "Secteurs", "Décor", "Couleurs", "Réglages"]
const MODE_ICONS: Array[StringName] = [&"adjust_limit", &"deck", &"flag", &"eye", &"refresh", &"settings"]
const MODE_KEYS: Array[String] = ["F1", "F2", "F3", "F4", "F5", "F6"]
const MODE_HINT_KEYS: Array[StringName] = [&"trace", &"spaces", &"sectors", &"decor_select", &"colors", &"settings"]

# Tracé
const POINT_TITLE := "Point de contrôle"
const POINT_TYPES: Array[String] = ["Auto", "Tension", "Libre"]
const POINT_TYPE_KEYS: Array[String] = ["1", "2", "3"]
const POINT_TYPE_LETTERS: Array[String] = ["A", "T", "L"]
const TENSION := "Tension"
const DELETE_POINT := "Supprimer le point"
const POINT_MIN_REASON := "Un circuit garde au moins 3 points."
const POINT_MAX_REASON := "Un circuit compte au plus %d points de tracé."
const SEGMENTATION_TITLE := "Découpage en cases"
const ALGORITHMS: Array[String] = ["Centre", "Intérieur", "Adaptatif"]
const ALGORITHM_TOOLTIPS: Array[String] = [
	"Cases de même longueur sur la ligne centrale.",
	"Cases de même longueur sur la ligne de course (intérieur).",
	"Pas variable : chaque case garde au moins une voiture de long à l'intérieur.",
]
const COUNT_MODES: Array[String] = ["Automatique", "Nombre fixe"]
const SPACE_LENGTH := "Longueur d'une case"
const SPACE_COUNT := "Nombre de cases"

# Cases
const SPACE_TITLE := "Case %d"
const NO_SPACE := "Clique une case du circuit pour la modifier."
const SET_START := "Ligne de départ après cette case"
const START_HERE := "Départ ✓"
const ADD_CORNER := "Ajouter un virage"
const REMOVE_CORNER := "Retirer le virage"
const CORNER_TITLE := "Virage %d"
const CORNER_LIMIT := "Limite de vitesse"
const BADGE_SIDE := "Panneau"
const BADGE_SIDES: Array[String] = ["Intérieur", "Extérieur"]
const RESET_BADGE := "Recentrer le panneau"
const BADGE_CENTERED := "Le panneau est déjà à sa place."
const KERBS_TITLE := "Vibreurs"
const KERB_INSIDE := "Intérieur"
const KERB_OUTSIDE := "Extérieur"
const SHOW_NUMBERS := "Numéros des cases"

# Secteurs
const SECTOR_TITLE := "Secteur %d / %d"
const SECTOR_RANGE := "Cases %d → %d (%d cases)"
const NO_SECTOR := "%d secteurs : clique une case pour choisir le sien."
const RACE_LINE := "Ligne de course"
const RACE_LINE_SIDES: Array[String] = ["Intérieure", "Extérieure"]

# Décor
const GROUND_TITLE := "Sol"
const GROUND_THEMES := {"grass": "Herbe", "dirt": "Terre", "sand": "Sable", "snow": "Neige", "rock": "Roche"}
const DECOR_TITLE := "Éléments"
const BRUSHES: Array[String] = ["Sélection", "Arbre", "Rocher", "Gradins"]
const BRUSH_KEYS: Array[String] = ["1", "2", "3", "4"]
const DECOR_SELECTED := "%d élément(s) sélectionné(s)"
const DECOR_COUNT := "%d éléments sur le circuit"
const DELETE_DECOR := "Supprimer"
const NEW_LOOK := "Autre forme"
const DECOR_MAX_REASON := "Un circuit compte au plus %d éléments de décor."
const BLEACHERS_MAX_REASON := "Un circuit compte au plus %d gradins."

# Couleurs
const COLORS_TITLE := "Couleurs du circuit"
const ASPHALT := "Asphalte"
const GRAIN_LIGHT := "Nuance claire"
const GRAIN_DARK := "Nuance foncée"
const GRAIN_LOCK := "Nuances automatiques"
const COLOR_LABELS := {
	"race_line": "Ligne de course", "kerb_a": "Vibreur (rouge)", "kerb_b": "Vibreur (blanc)",
	"centerline": "Séparation des voies", "start_line": "Ligne de départ", "corner_line": "Ligne de virage",
	"space_edge": "Bord des cases", "vegetation_a": "Feuillage clair", "vegetation_b": "Feuillage foncé",
}
const RESET_COLORS := "Couleurs par défaut"
## Label of the colour popup's hexadecimal field.
const HEX_LABEL := "Code"

# Réglages
const SETTINGS_TITLE := "Circuit"
const NAME := "Nom"
const NAME_PLACEHOLDER := "Nom du circuit"
const START_HEAT := "Chaleur au départ"
const START_STRESS := "Stress au départ"
const DEFAULT_LAPS := "Tours par défaut"
const KIND := "Type"

# Validation panel
const CHECK_TITLE := "Vérification"
const CHECK_OK := "Prêt pour la course."
const CHECK_PENDING := "Vérification…"


static func mode_name(mode: int) -> String:
	return MODES[clampi(mode, 0, MODES.size() - 1)]


## Status-bar help for a tool / situation key (see txt_editor_hints.gd).
static func hint(key: StringName) -> String:
	return Hints.text(key)


## "69 cases · 7 virages · 7 secteurs".
static func summary(spaces: int, corners: int, sectors: int) -> String:
	return "%d case%s · %d virage%s · %d secteur%s" % [
		spaces, _s(spaces), corners, _s(corners), sectors, _s(sectors)]


static func ground_name(theme_id: String) -> String:
	return str(GROUND_THEMES.get(theme_id, theme_id))


static func _s(n: int) -> String:
	return "s" if n > 1 else ""
