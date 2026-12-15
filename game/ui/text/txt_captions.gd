extends RefCounted
## Short plain-text captions for the race director (banners, popups). An
## empty caption means "silent": the event is shown by its animation / the
## HUD only. Full sentences for the journal live in txt_events*.gd.

const EventsText := preload("res://ui/text/txt_events_garage.gd")
const Cards := preload("res://ui/text/txt_cards.gd")

const _FLIP := {"stress": "Stress", "boost": "Boost", "plus": "Retournement", "fallback": "Remplacement"}
## Symbols captioned by their name alone (single naming source: Cards.symbol_name).
const _NAMED_SYMBOLS: Array[String] = ["plus", "scrap", "salvage", "reduce_stress", "adjust_limit", "accelerate"]
## Tone of each captioned event: info, success, warning, danger, heat,
## cooldown, stress, boost, adrenaline, slipstream (Look colour to use).
const _TONES := {
	"race_started": &"success", "round_started": &"info", "plans_revealed": &"info",
	"turn_started": &"info", "blocked": &"warning", "heat_paid": &"heat", "cooldown": &"cooldown",
	"adrenaline_used": &"adrenaline", "slipstream": &"slipstream", "spin_out": &"danger",
	"cluttered": &"warning", "lap": &"info", "finish_crossed": &"success", "race_finished": &"success",
	"cost_paid": &"heat", "cost_fallback": &"warning", "direct_play": &"info", "draft_done": &"success",
}

var _ev: EventsText
var _names: Array


func _init(names: Array, cards: Variant = null) -> void:
	_names = names
	_ev = EventsText.new(names, [], cards)


## Short caption, "" for silent events.
func caption(ev: Dictionary) -> String:
	var name := _name(ev.get("p", -1))
	match str(ev.get("type", "")):
		"race_started":
			return "Départ !"
		"draft_round":
			return "Repêchage — ronde %d sur 3" % int(ev.get("round", 1))
		"draft_pick":
			return "%s prend %s" % [name, _ev.label_of(ev.get("card"))]
		"draft_done":
			return "Départ rapide !" if bool(ev.get("quick_start", false)) else "Les voitures sont prêtes"
		"round_started":
			return "Manche %d" % int(ev.get("round", 1))
		"plans_revealed":
			return "Plans révélés"
		"turn_started":
			return "Tour %s" % EventsText.de(name)
		"flip":
			var result: Variant = ev.get("result")
			var got := _ev.label_of(result) if result is Dictionary else "rien (0)"
			return "%s → %s" % [_FLIP.get(str(ev.get("cause", "")), "Retournement"), got]
		"speed_total":
			return "Vitesse %d" % int(ev.get("speed", 0))
		"blocked":
			return "Bloqué !"
		"heat_paid":
			return "−%d Chaleur" % int(ev.get("amount", 0))
		"cooldown":
			return "Refroidissement"
		"adrenaline_used":
			return "Adrénaline +1"
		"slipstream":
			return ("Aspiration +%d" % int(ev.get("distance", 2))) if bool(ev.get("used", false)) else ""
		"corner":
			return corner(ev)
		"spin_out":
			return "Tête-à-queue !"
		"cluttered":
			return "Main encombrée"
		"lap":
			return "Tour de piste %d" % int(ev.get("lap", 1))
		"finish_crossed":
			return "%s franchit l'arrivée !" % name
		"race_finished":
			return "Course terminée"
		"speed_chosen":
			return "Valeur %d" % int(ev.get("speed", 0))
		"cost_paid":
			return "Coût réglé : −%d Chaleur" % int(ev.get("amount", 0))
		"cost_fallback":
			return "Coût impayable : carte remplacée"
		"direct_play":
			return "Jeu direct : %s" % _ev.label_of(ev.get("card"))
		"symbol_used":
			return _symbol(ev)
	return ""


## "Virage 2 · Limite 3 · Vitesse 6 → −3 Chaleur" (corner badge popup).
func corner(ev: Dictionary) -> String:
	var head := "Virage %d · Limite %d · Vitesse %d" % [
		int(ev.get("corner_number", 0)), int(ev.get("limit", 0)), int(ev.get("speed", 0))]
	if not bool(ev.get("ok", true)):
		return head + " → trop vite !"
	var paid := int(ev.get("heat_paid", 0))
	return head + (" → −%d Chaleur" % paid if paid > 0 else " ✓")


static func tone(ev: Dictionary) -> StringName:
	var t := str(ev.get("type", ""))
	if t == "corner":
		if not bool(ev.get("ok", true)):
			return &"danger"
		return &"heat" if int(ev.get("heat_paid", 0)) > 0 else &"success"
	if t == "flip":
		return &"stress" if str(ev.get("cause", "")) == "stress" else &"boost"
	if t == "symbol_used":
		return &"boost" if str(ev.get("kind", "")) == "accelerate" else &"info"
	return _TONES.get(t, &"info")


func _symbol(ev: Dictionary) -> String:
	var kind := str(ev.get("kind", ""))
	match kind:
		"scrap":
			return "Mise au rebut ×%d" % (ev.get("cards", []) as Array).size()
		"adjust_limit":
			var n := int(ev.get("limit_adjust", ev.get("amount", 0)))
			return "Limite %s%d" % ["+" if n >= 0 else "", n]
		"accelerate":
			return "Accélération +%d" % int(ev.get("bonus", 0))
	return Cards.symbol_name(kind) if kind in _NAMED_SYMBOLS else ""


func _name(p: Variant) -> String:
	var i := int(p) if p != null else -1
	return str(_names[i]) if i >= 0 and i < _names.size() else "Un pilote"
