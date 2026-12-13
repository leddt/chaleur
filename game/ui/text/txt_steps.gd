extends RefCounted
## French names and short descriptions of the 9 rule steps (DESIGN §5.2).
## Steps are keyed by the engine strings (RaceStep) plus SHIFT / PLAY for the
## planning steps 1–2.

## The 9 steps in rule order.
const ORDER: Array[String] = [
	"SHIFT", "PLAY", "REVEAL", "ADRENALINE", "REACT", "SLIPSTREAM", "CORNER", "DISCARD", "REPLENISH",
]

const _NAMES := {
	"SHIFT": "Rapport",
	"PLAY": "Cartes",
	"REVEAL": "Révélation",
	"ADRENALINE": "Adrénaline",
	"REACT": "Réaction",
	"SLIPSTREAM": "Aspiration",
	"CORNER": "Virage",
	"DISCARD": "Défausse",
	"REPLENISH": "Pioche",
}

const _LONG_NAMES := {
	"SHIFT": "Changer de rapport",
	"PLAY": "Jouer ses cartes",
	"REVEAL": "Révélation et déplacement",
	"ADRENALINE": "Adrénaline",
	"REACT": "Réaction",
	"SLIPSTREAM": "Aspiration",
	"CORNER": "Vérification des virages",
	"DISCARD": "Défausse",
	"REPLENISH": "Compléter sa main",
}

const _DESCRIPTIONS := {
	"SHIFT": "Monte ou descends d'un rapport gratuitement, ou de deux en payant 1 Chaleur.",
	"PLAY": "Pose face cachée autant de cartes que ton rapport.",
	"REVEAL": "Les cartes sont révélées : le Stress se résout, puis la voiture avance de sa Vitesse.",
	"ADRENALINE": "La dernière voiture (les deux dernières si la course a commencé avec 5 voitures ou plus) gagne +1 case et +1 refroidissement à utiliser en Réaction.",
	"REACT": "Refroidis, boost, Adrénaline et symboles d'améliorations, dans l'ordre de ton choix.",
	"SLIPSTREAM": "Juste derrière ou à côté d'une voiture ? Tu peux avancer de 2 cases de plus.",
	"CORNER": "Chaque virage franchi trop vite coûte de la Chaleur ; sans assez de Chaleur, c'est le tête-à-queue.",
	"DISCARD": "Défausse les cartes de ta main dont tu ne veux plus (jamais Chaleur ni Stress).",
	"REPLENISH": "Tes cartes jouées vont à la défausse et tu complètes ta main à 7 cartes.",
}

## Third-person variants, while another seat (bot, remote) plays.
const _OTHER_DESCRIPTIONS := {
	"SHIFT": "Chaque pilote monte ou descend d'un rapport gratuitement, ou de deux en payant 1 Chaleur.",
	"PLAY": "Chaque pilote pose face cachée autant de cartes que son rapport.",
	"ADRENALINE": "La dernière voiture (les deux dernières si la course a commencé avec 5 voitures ou plus) gagne +1 case et +1 refroidissement.",
	"REACT": "Le pilote refroidit, booste ou utilise ses symboles, dans l'ordre de son choix.",
	"SLIPSTREAM": "Juste derrière ou à côté d'une voiture, le pilote peut avancer de 2 cases de plus.",
	"DISCARD": "Le pilote défausse les cartes de sa main dont il ne veut plus (jamais Chaleur ni Stress).",
	"REPLENISH": "Ses cartes jouées vont à la défausse et le pilote complète sa main à 7 cartes.",
}

const _ALIASES := {
	"REVEAL_COSTS": "REVEAL",
	"REVEAL_CHOICE": "REVEAL",
	"PLAN": "PLAY",
	"GEAR": "SHIFT",
	"CARDS": "PLAY",
}


## Normalizes a step identifier (engine string, alias or 1-based number) to an ORDER key.
static func key(step: Variant) -> String:
	if step is int:
		var i := int(step)
		return ORDER[i - 1] if i >= 1 and i <= ORDER.size() else ""
	var s := String(step).to_upper()
	if s in ORDER:
		return s
	return _ALIASES.get(s, "")


## 1-based rule number of the step (0 if unknown).
static func number(step: Variant) -> int:
	return ORDER.find(key(step)) + 1


## Short French name ("Aspiration").
static func name_of(step: Variant) -> String:
	return _NAMES.get(key(step), "Étape")


## Longer French title ("Vérification des virages").
static func long_name(step: Variant) -> String:
	return _LONG_NAMES.get(key(step), "Étape")


## One-sentence French description, addressed to the player ("tu"), or in
## the third person when [param own] is false (another seat is playing).
static func description(step: Variant, own: bool = true) -> String:
	var k := key(step)
	if not own and _OTHER_DESCRIPTIONS.has(k):
		return _OTHER_DESCRIPTIONS[k]
	return _DESCRIPTIONS.get(k, "Étape du tour.")
