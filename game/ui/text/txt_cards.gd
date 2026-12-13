extends RefCounted
## French card titles, symbol names/descriptions and rules text generated from
## the symbols of a card face (card wire format, DESIGN §3.1).

const _TITLES := {
	"speed_1": "Vitesse", "speed_2": "Vitesse", "speed_3": "Vitesse", "speed_4": "Vitesse",
	"heat": "Chaleur",
	"stress": "Stress",
	"starter_speed_0": "Départ",
	"starter_speed_5": "Départ",
	"starter_heat": "Chaleur",
}

## Upgrade families, matched on the def id suffix ("upg_07_brakes" → "brakes").
const _FAMILIES := {
	"4wd": "4 roues motrices",
	"bodywork": "Carrosserie",
	"brakes": "Freins",
	"cooling": "Refroidissement",
	"rpm": "Régime moteur",
	"heat": "Chaleur extra",
	"fuel": "Carburant",
	"gas_pedal": "Accélérateur",
	"suspension": "Suspension",
	"tyres": "Pneus",
	"tires": "Pneus",
	"turbo": "Turbo",
	"wing": "Aileron",
	"wings": "Aileron",
}

const _SYMBOL_NAMES := {
	"plus": "Retournement",
	"heat": "Chaleur",
	"scrap": "Mise au rebut",
	"adjust_limit": "Limite ajustée",
	"salvage": "Récupération",
	"cooldown": "Refroidissement",
	"slipstream": "Aspiration renforcée",
	"reduce_stress": "Anti-stress",
	"refresh": "Recyclage",
	"direct_play": "Jeu direct",
	"accelerate": "Accélération",
}

const MANDATORY: Array[String] = ["plus", "heat", "scrap", "adjust_limit"]


## French title of a card design ([param def_id] = CardDb id).
static func title(def_id: String) -> String:
	if _TITLES.has(def_id):
		return _TITLES[def_id]
	if def_id.begins_with("speed_"):
		return "Vitesse"
	for family: String in _FAMILIES:
		if def_id.ends_with("_" + family):
			return _FAMILIES[family]
	return "Amélioration" if def_id.begins_with("upg") else "Carte"


## French name of a symbol kind.
static func symbol_name(kind: String) -> String:
	return _SYMBOL_NAMES.get(kind, "Symbole")


## One-sentence French description of a symbol with [param amount].
static func symbol_description(kind: String, amount: int = 1) -> String:
	var n := amount
	match kind:
		"plus":
			if n <= 1:
				return "Retourne des cartes de ta pioche jusqu'à tomber sur une carte Vitesse et ajoute sa valeur."
			return "Fais-le %d fois : retourne des cartes jusqu'à une carte Vitesse et ajoute sa valeur." % n
		"heat":
			return "Obligatoire : paie %d Chaleur de ton moteur. Impossible de payer : la carte est défaussée sans effet et remplacée par la prochaine carte Vitesse de ta pioche." % n
		"scrap":
			return "Obligatoire : défausse %s du dessus de ta pioche." % _cards(n)
		"adjust_limit":
			if n >= 0:
				return "Obligatoire : la limite des virages franchis ce tour augmente de %d pour toi." % n
			return "Obligatoire : la limite des virages franchis ce tour baisse de %d pour toi." % absi(n)
		"salvage":
			return "Reprends jusqu'à %s de ta défausse et mélange-les dans ta pioche." % _cards(n)
		"cooldown":
			return "Remets jusqu'à %d Chaleur de ta main dans ton moteur." % n
		"slipstream":
			return "Facultatif : si tu prends l'aspiration ce tour, tu peux avancer de %d cases au lieu de 2." % (2 + n)
		"reduce_stress":
			return "Défausse jusqu'à %d carte%s Stress de ta main." % [n, "s" if n > 1 else ""]
		"refresh":
			return "Facultatif (désactivé tant que tu ne l'actives pas) : en fin de tour, replace cette carte sur ta pioche au lieu de la défausser."
		"direct_play":
			return "Tu peux jouer cette carte directement de ta main pendant la Réaction."
		"accelerate":
			return "Facultatif : +1 Vitesse pour chaque symbole « + » déjà utilisé ce tour (Stress, Boost, « + » d'amélioration)."
		_:
			return "Effet spécial de carte."


## Whether the symbol must be resolved (cannot be declined).
static func is_mandatory(kind: String) -> bool:
	return kind in MANDATORY


## Full rules text of a card face, one sentence per line.
static func rules(face: Dictionary) -> String:
	var lines: PackedStringArray = []
	var kind := str(face.get("kind", ""))
	match kind:
		"heat":
			lines.append("Ne se joue pas (sauf main encombrée) et ne se défausse pas. Refroidis-la pour la remettre au moteur.")
		"stress":
			lines.append("Une fois révélée, retourne des cartes jusqu'à une carte Vitesse : sa valeur compte. Ne se défausse pas.")
	var speeds: Array = face.get("speeds", [])
	if speeds.size() > 1:
		lines.append("Choisis sa valeur : %s." % _or_list(speeds))
	if kind == "starter" and speeds.size() == 1 and int(speeds[0]) == 0:
		lines.append("Vitesse 0 : utile pour rester lent avant un virage.")
	for sym: Dictionary in face.get("symbols", []):
		lines.append(symbol_description(str(sym.get("kind", "")), int(sym.get("amount", 1))))
	return "\n".join(lines)


## Compact rules for drawing on a large card (symbols only, short phrases).
static func rules_short(face: Dictionary) -> String:
	var bits: PackedStringArray = []
	for sym: Dictionary in face.get("symbols", []):
		bits.append(_short(str(sym.get("kind", "")), int(sym.get("amount", 1))))
	var speeds: Array = face.get("speeds", [])
	if speeds.size() > 1:
		bits.insert(0, "Valeur au choix")
	return " · ".join(bits)


static func _short(kind: String, n: int) -> String:
	match kind:
		"plus":
			return "Retourne %d" % n
		"heat":
			return "Paie %d Chaleur" % n
		"scrap":
			return "Rebut %d" % n
		"adjust_limit":
			return "Limite %+d" % n
		"salvage":
			return "Récupère %d" % n
		"cooldown":
			return "Refroidis %d" % n
		"slipstream":
			return "Aspiration +%d" % n
		"reduce_stress":
			return "−%d Stress" % n
		"refresh":
			return "Recyclage"
		"direct_play":
			return "Jeu direct"
		"accelerate":
			return "Accélération"
		_:
			return "Effet"


static func _cards(n: int) -> String:
	return "1 carte" if n == 1 else "%d cartes" % n


static func _or_list(values: Array) -> String:
	var parts: PackedStringArray = []
	for v: Variant in values:
		parts.append(str(v))
	if parts.size() <= 1:
		return "".join(parts)
	return ", ".join(parts.slice(0, parts.size() - 1)) + " ou " + parts[parts.size() - 1]
