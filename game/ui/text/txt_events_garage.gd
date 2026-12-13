extends "res://ui/text/txt_events.gd"
## French sentences for the Garage-module events (draft, upgrade symbols, Heat
## costs, Direct Play, Refresh, Accelerate) on top of the core ones.
## `Txt.event` instantiates this class: it knows every engine event type.

const GARAGE_TYPES: Array[String] = [
	"draft_round", "draft_pick", "draft_discard", "draft_done", "garage_ready",
	"speed_chosen", "cost_paid", "cost_fallback", "symbol_used", "direct_play",
	"refresh", "refresh_toggled", "accelerate_set",
]

## Every engine event type (game/core/README.md "Events").
static func all_types() -> Array[String]:
	var out: Array[String] = CORE_TYPES.duplicate()
	out.append_array(GARAGE_TYPES)
	return out


func _labels(cards: Variant) -> String:
	var parts: PackedStringArray = []
	if cards is Array:
		for c: Variant in cards:
			parts.append(label_of(c))
	return ", ".join(parts)


func _card_name(ev: Dictionary) -> String:
	return tint(label_of(ev.get("card")), Look.INFO)


# --- Draft ----------------------------------------------------------------------

func _ev_draft_round(ev: Dictionary) -> String:
	var text := "Garage — ronde %d sur 3 de repêchage" % int(ev.get("round", 1))
	var market: Array = ev.get("market", [])
	if not market.is_empty():
		text += " : %s sur le marché" % plural(market.size(), "carte", "cartes")
	return text + "."


func _ev_draft_pick(ev: Dictionary) -> String:
	return "%s ajoute %s à sa voiture." % [who(ev.get("p", ev.get("picker"))), _card_name(ev)]


func _ev_draft_discard(ev: Dictionary) -> String:
	var cards: Array = ev.get("cards", [])
	if cards.is_empty():
		return "Fin de la ronde : aucune carte restante."
	return "Fin de la ronde : %s retirée%s du jeu (%s)." % [
		plural(cards.size(), "carte", "cartes"), "s" if cards.size() > 1 else "", _labels(cards)]


func _ev_draft_done(ev: Dictionary) -> String:
	if bool(ev.get("quick_start", false)):
		return "Départ rapide : chaque voiture reçoit 3 améliorations au hasard."
	return "Garage terminé : les voitures sont prêtes."


func _ev_garage_ready(ev: Dictionary) -> String:
	return "%s est prêt à prendre le départ %s" % [who(ev.get("p")), tint("✓", Look.SUCCESS)]


# --- Reveal sub-steps -------------------------------------------------------------

func _ev_speed_chosen(ev: Dictionary) -> String:
	return "%s choisit la valeur %s pour %s." % [
		who(ev.get("p")), tint(str(int(ev.get("speed", 0))), Look.MUSTARD), _card_name(ev)]


func _ev_cost_paid(ev: Dictionary) -> String:
	return "%s règle le coût de %s (%s)." % [who(ev.get("p")), _card_name(ev), heat(int(ev.get("amount", 0)))]


func _ev_cost_fallback(ev: Dictionary) -> String:
	var replacement: Variant = ev.get("replacement")
	var instead := "par %s" % label_of(replacement) if replacement is Dictionary else "sans remplaçante"
	return "%s ne peut pas payer %s : la carte est défaussée sans effet, remplacée %s." % [
		who(ev.get("p")), _card_name(ev), instead]


# --- Symbols ----------------------------------------------------------------------

func _ev_symbol_used(ev: Dictionary) -> String:
	var kind := str(ev.get("kind", ""))
	var name := tint(Cards.symbol_name(kind), Look.symbol_color(kind))
	var head := "%s utilise %s" % [who(ev.get("p")), name]
	var card := card_of(ev.get("card"))
	if not card.is_empty():
		head += " (%s)" % card_label(card)
	var detail := _symbol_detail(kind, ev)
	return head + (" : " + detail if detail != "" else "") + "."


func _symbol_detail(kind: String, ev: Dictionary) -> String:
	var cards: Array = ev.get("cards", [])
	match kind:
		"plus":
			var results: Array = ev.get("results", [])
			return ("retourne " + _labels(results)) if not results.is_empty() else "aucune carte Vitesse trouvée"
		"scrap":
			var text := "%s de la pioche à la défausse" % plural(cards.size(), "carte", "cartes")
			return text + (", défausse remélangée" if bool(ev.get("reshuffled", false)) else "")
		"adjust_limit":
			var n := int(ev.get("limit_adjust", ev.get("amount", 0)))
			var signed := ("+%d" % n) if n >= 0 else str(n)
			return "limite des virages %s ce tour" % tint(signed, Look.MUSTARD)
		"salvage":
			if cards.is_empty():
				return "ne reprend aucune carte"
			return "reprend %s de la défausse (%s)" % [plural(cards.size(), "carte", "cartes"), _labels(cards)]
		"reduce_stress":
			if cards.is_empty():
				return "ne défausse aucun Stress"
			return "défausse %s de sa main" % tint(plural(cards.size(), "Stress", "Stress"), Look.STRESS)
		"slipstream":
			return "aspiration allongée de %s" % plural(int(ev.get("distance", ev.get("amount", 0))), "case", "cases")
		"accelerate":
			return tint("+%d Vitesse" % int(ev.get("bonus", 0)), Look.BOOST)
		"cooldown":
			return "un refroidissement de plus"
		"refresh":
			return "la carte reviendra sur sa pioche"
	return ""


func _ev_direct_play(ev: Dictionary) -> String:
	return "%s joue %s directement depuis sa main." % [who(ev.get("p")), _card_name(ev)]


func _ev_refresh(ev: Dictionary) -> String:
	var cards: Array = ev.get("cards", [])
	var what := _labels(cards) if not cards.is_empty() else "sa carte Recyclage"
	return "%s replace %s sur sa pioche." % [who(ev.get("p")), tint(what, Look.INFO)]


func _ev_refresh_toggled(ev: Dictionary) -> String:
	if bool(ev.get("on", true)):
		return "%s gardera %s pour son prochain tour (Recyclage)." % [who(ev.get("p")), _card_name(ev)]
	return "%s renonce au Recyclage de %s." % [who(ev.get("p")), _card_name(ev)]


func _ev_accelerate_set(ev: Dictionary) -> String:
	if bool(ev.get("on", true)):
		return "%s active l'%s de %s." % [who(ev.get("p")), tint("Accélération", Look.BOOST), _card_name(ev)]
	return "%s désactive l'%s de %s." % [who(ev.get("p")), tint("Accélération", Look.BOOST), _card_name(ev)]
