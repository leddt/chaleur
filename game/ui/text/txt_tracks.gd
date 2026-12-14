extends RefCounted
## Track library and track editor text: built-in vs player tracks, write
## errors (TrackLibrary.last_error), validator issues (TrackValidator) and the
## track-related Session / Net error keys. Use as `Txt.Tracks.X`.
##
## [codeblock]
## Txt.Tracks.error(TrackLibrary.last_error)     # "Un circuit porte déjà ce nom."
## Txt.Tracks.issue(issue)                       # "Le virage 2 a une limite de 9 : …"
## Txt.Tracks.kind_badge(info.is_builtin)        # "Officiel" / "Perso"
## [/codeblock]

## Picker groups and badges (every picker shows which kind a track is).
const GROUP_BUILTIN := "Circuits officiels"
const GROUP_USER := "Mes circuits"
const BADGE_BUILTIN := "Officiel"
const BADGE_USER := "Perso"
const BUILTIN_TOOLTIP := "Circuit livré avec le jeu : il ne peut pas être modifié, mais tu peux le dupliquer."
const USER_TOOLTIP := "Circuit créé avec l'éditeur, enregistré sur cet appareil."
## Online: a player track comes from the host (clients do not need the file).
const FROM_HOST_TOOLTIP := "Circuit personnel de l'hôte, reçu avec le salon."
const NO_USER_TRACKS := "Aucun circuit perso pour l'instant : crée le tien dans l'éditeur."
const UNPLAYABLE_BADGE := "Incomplet"
const UNPLAYABLE_TOOLTIP := "Ce circuit n'est pas encore jouable : ouvre-le dans l'éditeur pour voir ce qui manque."
## Suffix of TrackLibrary.unique_name for copies ("Limoilou (copie)").
const COPY_SUFFIX := "copie"
const NEW_TRACK_NAME := "Nouveau circuit"

## Session / Net keys about tracks (also used by Txt.reason and Txt.Net.error).
const TRACK_ERROR := "Ce circuit ne peut pas être chargé."
const TRACK_MISSING := "Le circuit de cette course a été supprimé : elle ne peut pas reprendre."
const TRACK_UNPLAYABLE := "Ce circuit n'est pas encore jouable : ouvre-le dans l'éditeur pour le compléter."

const SEVERITY_ERROR := "À corriger"
const SEVERITY_WARNING := "Conseil"

const _ERRORS := {
	# TrackLibrary writes
	"name_empty": "Donne un nom au circuit.",
	"name_too_long": "Ce nom est trop long.",
	"name_taken": "Un circuit porte déjà ce nom.",
	"invalid_document": "Ce circuit est incomplet : il faut au moins 3 points de tracé.",
	"write_failed": "Impossible d'enregistrer le fichier du circuit.",
	"not_found": "Ce circuit n'existe plus.",
	"builtin_readonly": "Les circuits officiels ne peuvent pas être modifiés : duplique-le pour l'éditer.",
	# Documents received from the network (TrackDocGuard)
	"doc_invalid": "Le circuit reçu est invalide.",
	"doc_too_large": "Le circuit reçu est trop volumineux.",
	"doc_too_heavy": "Le circuit reçu a trop de décor pour être affiché.",
	# Session / Net keys about tracks
	"track": TRACK_ERROR,
	"track_missing": TRACK_MISSING,
	"track_unplayable": TRACK_UNPLAYABLE,
}

const _ISSUES := {
	"invalid_document": "Le tracé doit avoir au moins 3 points.",
	"degenerate": "Le tracé est trop petit pour être découpé en cases.",
	"name_empty": "Le circuit n'a pas de nom.",
	"name_too_long": "Le nom dépasse {max} caractères.",
	"too_few_spaces": "Seulement {spaces} cases : il en faut au moins {min}.",
	"short_track": "Circuit court ({spaces} cases) : les officiels en comptent une soixantaine.",
	"start_cards": "Les cartes de départ (Chaleur et Stress) doivent aller de 0 à {max}.",
	"no_corner": "Ajoute au moins un virage.",
	"corner_limit": "Le virage {corner} a une limite de {limit} : elle doit aller de {min} à {max}.",
	"corner_out_of_range": "Un virage est placé hors du circuit (case {space}) : il sera ignoré.",
	"corner_on_grid": "Le virage {corner} coupe la grille de départ.",
	"corners_adjacent": "Les virages {corner} et {next} se suivent sans case entre eux.",
	"self_intersection": "Le tracé se croise lui-même.",
	"road_overlap": "La route se chevauche (cases {space} et {other}).",
	"too_many_points": "Trop de points de tracé : {max} au maximum.",
	"too_much_scenery": "Trop d'éléments de décor : {max} au maximum.",
	"too_many_bleachers": "Trop de gradins : {max} au maximum.",
	"crowd_too_large": "Les gradins sont trop grands ou trop nombreux : réduis-les pour que la course reste fluide.",
	"out_of_bounds": "Un point ou un décor est trop loin du centre de la carte (plus de {max} unités).",
	"track_too_long": "Le tracé est trop long : raccourcis-le.",
	"network_unsafe": "Ce circuit dépasse les limites d'une partie en ligne.",
	"music_unknown": "La musique choisie n'existe pas dans cette version : une autre jouera.",
}


## Sentence for a write / network / session track error key.
static func error(key: String) -> String:
	return str(_ERRORS.get(key, _ERRORS["track"]))


static func has_error(key: String) -> bool:
	return _ERRORS.has(key)


## Sentence for a TrackValidator issue {key, severity, detail}.
static func issue(entry: Dictionary) -> String:
	var template := str(_ISSUES.get(str(entry.get("key", "")), _ISSUES["degenerate"]))
	var detail: Variant = entry.get("detail", {})
	return template.format(detail) if detail is Dictionary else template


## "À corriger" (error) / "Conseil" (warning).
static func severity(entry: Dictionary) -> String:
	return SEVERITY_ERROR if str(entry.get("severity", "")) == "error" else SEVERITY_WARNING


static func kind_badge(is_builtin: bool) -> String:
	return BADGE_BUILTIN if is_builtin else BADGE_USER


static func kind_tooltip(is_builtin: bool) -> String:
	return BUILTIN_TOOLTIP if is_builtin else USER_TOOLTIP


static func group_title(is_builtin: bool) -> String:
	return GROUP_BUILTIN if is_builtin else GROUP_USER


# --- Picker (TrackPicker, track field of the setup / lobby screens) -------------------
const PICKER_TITLE := "Choisir un circuit"
const PICKER_CHOOSE := "Choisir"
const PICKER_CHANGE := "Changer"
const PICKER_CHANGE_TOOLTIP := "Choisir un autre circuit parmi les officiels et les tiens."
const PICKER_SEARCH := "Rechercher un circuit…"
const PICKER_NO_MATCH := "Aucun circuit ne correspond à « {text} »."
const PICKER_CREATE := "Créer un circuit"
const PICKER_EMPTY := "Aucun circuit disponible."

# --- Track manager screen (route &"tracks") ---------------------------------------------
const MENU_TRACKS := "Circuits"
const MANAGER_EYEBROW := "Éditeur de circuits"
const MANAGER_NEW := "Nouveau circuit"
const MANAGER_EDIT := "Modifier"
const MANAGER_EDIT_COPY := "Dupliquer pour modifier"
const MANAGER_DUPLICATE := "Dupliquer"
const MANAGER_RENAME := "Renommer"
const MANAGER_DELETE := "Supprimer"
const MANAGER_TRY := "Essayer"
const MANAGER_TRY_TOOLTIP := "Course rapide sur ce circuit : toi contre trois ordinateurs (non sauvegardée)."
const MANAGER_EDIT_COPY_TOOLTIP := "Les circuits officiels ne se modifient pas : une copie perso sera créée et ouverte dans l'éditeur."
const MANAGER_NO_EDITOR := "L'éditeur de circuits n'est pas disponible dans cette version."
const MANAGER_NONE_SELECTED := "Choisis un circuit dans la liste."
const MANAGER_BUILTIN_DELETE := "Les circuits officiels ne peuvent pas être supprimés."
const MANAGER_STATUS_OK := "Prêt à courir : aucun problème détecté."
const MANAGER_STATUS_TITLE := "Vérification"
const MANAGER_DELETE_TITLE := "Supprimer ce circuit ?"
const MANAGER_DELETE_BODY := "« {name} » sera effacé de cet appareil. Cette action est définitive."
const MANAGER_DELETED := "« {name} » a été supprimé."
const MANAGER_DUPLICATED := "Copie créée : « {name} »."
const MANAGER_RENAMED := "Circuit renommé : « {name} »."
const RENAME_TITLE := "Renommer le circuit"
const RENAME_PLACEHOLDER := "Nom du circuit"


## "62 cases · 3 virages · 2 tours".
static func stats_line(spaces: int, corners: int, laps: int) -> String:
	return "%d cases · %d virage%s · %d tour%s" % [spaces, corners, "s" if corners > 1 else "",
			laps, "s" if laps > 1 else ""]


## Group header with its count: "Mes circuits · 3".
static func group_header(is_builtin: bool, count: int) -> String:
	return "%s · %d" % [group_title(is_builtin), count]


## "2 à corriger · 1 conseil" ("" without issues).
static func issue_summary(issues: Array) -> String:
	var errors := 0
	var warnings := 0
	for entry: Dictionary in issues:
		if str(entry.get("severity", "")) == "error":
			errors += 1
		else:
			warnings += 1
	var parts: PackedStringArray = []
	if errors > 0:
		parts.append("%d à corriger" % errors)
	if warnings > 0:
		parts.append("%d conseil%s" % [warnings, "s" if warnings > 1 else ""])
	return " · ".join(parts)
