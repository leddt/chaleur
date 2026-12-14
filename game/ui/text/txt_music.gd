extends RefCounted
## Song titles and one-line themes (`Txt.Music`), keyed by MusicCatalog ids.
## The track editor lists them in « Réglages »; « Circuits » shows the title.

const LABEL := "Musique"
const DETAIL_LINE := "Musique : %s"
const UNKNOWN_TITLE := "Musique inconnue"
const EDITOR_HINT := "Joue pendant les courses sur ce circuit."

const _TITLES := {
	"ligne_droite": "Ligne droite",
	"paddock_74": "Paddock 74",
	"reel_du_pilote": "Reel du pilote",
	"grille_de_depart": "Grille de départ",
	"coop": "Coop",
}

const _THEMES := {
	"ligne_droite": "Une autoroute de nuit sous les néons, pied au plancher jusqu'à l'horizon.",
	"paddock_74": "Funk-rock de film de rallye des années 70 : clavinet, cuivres et wah-wah sur le gravier.",
	"reel_du_pilote": "Un reel de violoneux qui tape du pied sur un beat de course électro.",
	"grille_de_depart": "Du big-beat électro-rock pour l'adrénaline de la grille de départ.",
	"coop": "Rhodes feutré et pad rêveur sur un groove électro tranquille.",
}


static func title(id: StringName) -> String:
	return str(_TITLES.get(String(id), UNKNOWN_TITLE))


static func theme(id: StringName) -> String:
	return str(_THEMES.get(String(id), ""))


## « Musique : Paddock 74 » (« Circuits » detail panel).
static func detail_line(id: StringName) -> String:
	return DETAIL_LINE % title(id)
