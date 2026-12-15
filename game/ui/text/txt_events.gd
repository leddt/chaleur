extends RefCounted
## French journal/caption sentences for engine events (DESIGN §3.6), with BBCode
## colours from Look. Every event type has a sentence; unknown types fall back
## to a neutral one (never the raw type).

const Cards := preload("res://ui/text/txt_cards.gd")
const Steps := preload("res://ui/text/txt_steps.gd")
const Reasons := preload("res://ui/text/txt_reasons.gd")

## Core-game event types handled here (Garage ones: txt_events_garage.gd).
const CORE_TYPES: Array[String] = [
	"race_started", "round_started",
	"plan_submitted", "plan_withdrawn", "plans_revealed", "turn_started", "step",
	"cards_revealed", "flip", "speed_total",
	"move", "blocked", "heat_paid", "cooldown", "adrenaline_used",
	"slipstream", "corner", "spin_out", "cluttered", "discard", "draw", "gear_set",
	"lap", "finish_crossed", "ranks", "race_finished",
]

const _HEAT_CAUSES := {
	"shift": "pour son double changement de rapport",
	"boost": "pour son boost",
	"corner": "au virage",
	"upgrade": "pour une amélioration",
}
const _FLIP_CAUSES := {
	"stress": "Stress", "boost": "Boost", "plus": "Retournement", "fallback": "Carte de remplacement",
}
## Third-person skip reasons for the journal (Reasons.text says "tu").
const _SKIP_JOURNAL := {
	"no_car_ahead": "aucune voiture juste devant ni à côté",
	"not_last": "seules les dernières voitures de la manche reçoivent l'Adrénaline",
	"hand_full": "sa main est déjà complète",
	"nothing_to_discard": "aucune carte à défausser",
	"would_cross_finish": "l'aspiration lui ferait franchir l'arrivée",
}
const _GEAR_CAUSES := {
	"spin_out": "après son tête-à-queue",
	"cluttered": "à cause de sa main encombrée",
}

var _names: Array
var _colors: Array
## Card lookup for events that reference cards by id: Dictionary id → card,
## or Callable(id: String) -> Dictionary (e.g. Session.card_face). May be null.
var _cards: Variant


func _init(names: Array, colors: Array, cards: Variant = null) -> void:
	_names = names
	_colors = colors
	_cards = cards


## True if [param type] has its own sentence.
func handles(type: String) -> bool:
	return type != "" and has_method(StringName("_ev_" + type))


## French BBCode sentence for [param ev].
func sentence(ev: Dictionary) -> String:
	var t := str(ev.get("type", ""))
	var method := StringName("_ev_" + t)
	if t != "" and has_method(method):
		return str(call(method, ev))
	return "La course se poursuit."


# --- Helpers -----------------------------------------------------------------

## Player name in their seat colour.
## French elision: "de Léa" but "d'Inès" (vowel, accent or h).
static func de(name: String) -> String:
	var first := name.substr(0, 1).to_lower()
	return ("d'%s" if first != "" and "aeiouyhàâäéèêëîïôöùûüœæ".contains(first) else "de %s") % name


## who() preceded by an elided "de": "de Léa" / "d'Inès".
func de_who(p: Variant) -> String:
	var i := int(p) if p != null else -1
	var name := str(_names[i]) if i >= 0 and i < _names.size() else "Un pilote"
	return ("d'" if de(name).begins_with("d'") else "de ") + who(p)


func who(p: Variant) -> String:
	var i := int(p) if p != null else -1
	var name := str(_names[i]) if i >= 0 and i < _names.size() else "Un pilote"
	if i >= 0 and i < _colors.size():
		return "[color=%s][b]%s[/b][/color]" % [Palette.hex(_colors[i]), name]
	return "[b]%s[/b]" % name


static func tint(text: String, color: Color) -> String:
	return "[color=%s]%s[/color]" % [Palette.hex(color), text]


static func heat(amount: int) -> String:
	return tint("%d Chaleur" % amount, Look.HEAT)


static func plural(n: int, one: String, many: String) -> String:
	return "%d %s" % [n, one if absi(n) <= 1 else many]


static func ordinal(n: int) -> String:
	return "1er" if n == 1 else "%de" % n


static func gear_name(g: int) -> String:
	return "1re" if g == 1 else "%de" % g


## Short French label of a card dict ("Vitesse 3", "Stress", "Freins 2").
static func card_label(card: Variant) -> String:
	if not (card is Dictionary):
		return "une carte"
	var c: Dictionary = card
	var kind := str(c.get("kind", ""))
	var title := Cards.title(str(c.get("title", c.get("def", ""))))
	var speeds: Array = c.get("speeds", [])
	if kind == "heat" or kind == "stress" or speeds.size() != 1:
		return title
	return "%s %d" % [title, int(speeds[0])]


## Card dict for a card field: the dict itself, or the id resolved through
## the lookup ({} if unknown).
func card_of(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	if value is String and value != "":
		if _cards is Dictionary:
			return (_cards as Dictionary).get(value, {})
		if _cards is Callable and (_cards as Callable).is_valid():
			var found: Variant = (_cards as Callable).call(value)
			return found if found is Dictionary else {}
	return {}


## card_label of a card field (dict or id); "une carte" when unknown.
func label_of(value: Variant) -> String:
	var card := card_of(value)
	return card_label(card) if not card.is_empty() else "une carte"


func _list_names(players: Array) -> String:
	var parts: PackedStringArray = []
	for p: Variant in players:
		parts.append(who(p))
	return ", ".join(parts)


func _spaces(ev: Dictionary) -> int:
	var from: Dictionary = ev.get("from", {})
	var to: Dictionary = ev.get("to", {})
	return int(to.get("progress", 0)) - int(from.get("progress", 0))


# --- Events (one method per type) ---------------------------------------------

func _ev_race_started(ev: Dictionary) -> String:
	var order: Array = ev.get("order", [])
	if order.is_empty():
		return "Départ de la course !"
	return "Départ de la course ! Grille : %s." % _list_names(order)


func _ev_round_started(ev: Dictionary) -> String:
	return tint("Manche %d" % int(ev.get("round", 1)), Look.MUSTARD) + " — planifiez vos rapports et vos cartes."


func _ev_plan_submitted(ev: Dictionary) -> String:
	return "%s a planifié son tour %s" % [who(ev.get("p")), tint("✓", Look.SUCCESS)]


func _ev_plan_withdrawn(ev: Dictionary) -> String:
	return "%s revoit son plan." % who(ev.get("p"))


func _ev_plans_revealed(ev: Dictionary) -> String:
	var gears: Dictionary = ev.get("gears", {})
	var parts: PackedStringArray = []
	for key: Variant in gears:
		var g: Dictionary = gears[key]
		var from := int(g.get("from", 1))
		var to := int(g.get("to", from))
		var bit: String
		if from == to:
			bit = "%s reste en %s" % [who(key), gear_name(to)]
		else:
			bit = "%s passe de %s en %s" % [who(key), gear_name(from), gear_name(to)]
		if int(g.get("heat_paid", 0)) > 0:
			bit += " (−%s)" % heat(int(g.get("heat_paid", 0)))
		parts.append(bit)
	var text := "Plans révélés."
	if not parts.is_empty():
		text += " " + "; ".join(parts) + "."
	return text


func _ev_turn_started(ev: Dictionary) -> String:
	var index := int(ev.get("index", 0)) + 1
	var count := int(ev.get("count", 0))
	if count > 0:
		return "Au tour de %s — %s à jouer sur %d." % [who(ev.get("p")), ordinal(index), count]
	return "Au tour de %s." % who(ev.get("p"))


func _ev_step(ev: Dictionary) -> String:
	var step := str(ev.get("step", ""))
	var label := "Étape %d · %s" % [Steps.number(step), Steps.name_of(step)]
	match str(ev.get("status", "")):
		"skipped":
			var reason := str(ev.get("reason", ""))
			var why: String = _SKIP_JOURNAL.get(reason, Reasons.text(reason) if reason != "" else "rien à faire")
			return tint("%s — sautée : %s" % [label, why.trim_suffix(".")], Look.TEXT_FAINT)
		"done":
			return tint("%s — terminée." % label, Look.TEXT_MUTED)
		_:
			return "%s — %s" % [label, who(ev.get("p"))]


func _ev_cards_revealed(ev: Dictionary) -> String:
	var labels: PackedStringArray = []
	for c: Variant in ev.get("cards", []):
		labels.append(card_label(c))
	if labels.is_empty():
		return "%s révèle ses cartes." % who(ev.get("p"))
	return "%s révèle : %s." % [who(ev.get("p")), ", ".join(labels)]


func _ev_flip(ev: Dictionary) -> String:
	var cause: String = _FLIP_CAUSES.get(str(ev.get("cause", "")), "Retournement")
	var discarded: Array = ev.get("discarded", [])
	var text := "%s %s : " % [tint(cause, Look.STRESS if cause == "Stress" else Look.MUSTARD), de_who(ev.get("p"))]
	if not discarded.is_empty():
		text += "%s défaussée%s, puis " % [plural(discarded.size(), "carte", "cartes"), "s" if discarded.size() > 1 else ""]
	var result: Variant = ev.get("result")
	if result is Dictionary:
		text += "%s." % tint(card_label(result), Look.SUCCESS)
	else:
		text += "aucune carte Vitesse trouvée (0)."
	if bool(ev.get("reshuffled", false)):
		text += " Défausse remélangée."
	return text


func _ev_speed_total(ev: Dictionary) -> String:
	return "Vitesse %s : %s." % [de_who(ev.get("p")), tint(str(int(ev.get("speed", 0))), Look.MUSTARD)]


func _ev_move(ev: Dictionary) -> String:
	var n := _spaces(ev)
	match str(ev.get("cause", "")):
		"spin_out":
			return "%s recule de %s." % [who(ev.get("p")), plural(absi(n), "case", "cases")]
		"boost":
			return "%s avance de %s grâce au %s." % [who(ev.get("p")), plural(n, "case", "cases"), tint("boost", Look.BOOST)]
		"adrenaline":
			return "%s avance de %s grâce à l'%s." % [who(ev.get("p")), plural(n, "case", "cases"), tint("Adrénaline", Look.ADRENALINE)]
		"slipstream":
			return "%s avance de %s dans l'%s." % [who(ev.get("p")), plural(n, "case", "cases"), tint("aspiration", Look.SLIPSTREAM)]
		"direct_play":
			return "%s avance de %s (jeu direct)." % [who(ev.get("p")), plural(n, "case", "cases")]
		"accelerate":
			return "%s avance de %s (accélération)." % [who(ev.get("p")), plural(n, "case", "cases")]
		_:
			if n <= 0:
				return "%s ne bouge pas." % who(ev.get("p"))
			return "%s avance de %s." % [who(ev.get("p")), plural(n, "case", "cases")]


func _ev_blocked(ev: Dictionary) -> String:
	var wanted: Dictionary = ev.get("wanted", {})
	var landed: Dictionary = ev.get("landed", {})
	var lost := int(wanted.get("progress", 0)) - int(landed.get("progress", 0))
	if lost > 0:
		return "%s est %s et s'arrête %s plus tôt." % [who(ev.get("p")), tint("bloqué", Look.WARNING), plural(lost, "case", "cases")]
	return "%s est %s par les voitures devant." % [who(ev.get("p")), tint("bloqué", Look.WARNING)]


func _ev_heat_paid(ev: Dictionary) -> String:
	var why: String = _HEAT_CAUSES.get(str(ev.get("cause", "")), "")
	var text := "%s paie %s" % [who(ev.get("p")), heat(int(ev.get("amount", 0)))]
	return (text + " " + why + ".") if why != "" else text + "."


func _ev_cooldown(ev: Dictionary) -> String:
	var n := int(ev.get("amount", 1))
	return "%s refroidit son moteur : %s." % [who(ev.get("p")), tint("%d Chaleur retourne%s au moteur" % [n, "nt" if n > 1 else ""], Look.COOLDOWN)]


func _ev_adrenaline_used(ev: Dictionary) -> String:
	return "%s utilise l'%s." % [who(ev.get("p")), tint("Adrénaline", Look.ADRENALINE)]


func _ev_slipstream(ev: Dictionary) -> String:
	if bool(ev.get("used", false)):
		var distance := int(ev.get("distance", 0))
		var gain := " (+%s)" % plural(distance, "case", "cases") if distance > 0 else ""
		return "%s prend l'%s%s." % [who(ev.get("p")), tint("aspiration", Look.SLIPSTREAM), gain]
	return "%s renonce à l'aspiration." % who(ev.get("p"))


func _ev_corner(ev: Dictionary) -> String:
	var head := "Virage %d (limite %d) : %s passe à %d" % [
		int(ev.get("corner_number", 0)), int(ev.get("limit", 0)), who(ev.get("p")), int(ev.get("speed", 0))]
	var paid := int(ev.get("heat_paid", 0))
	if not bool(ev.get("ok", true)):
		return head + ", " + tint("trop vite !", Look.DANGER)
	if paid > 0:
		return head + " — %s." % tint("−%d Chaleur" % paid, Look.HEAT)
	return head + " " + tint("sans frais", Look.SUCCESS) + "."


func _ev_spin_out(ev: Dictionary) -> String:
	var stress := int(ev.get("stress", 1))
	var penalty := tint("+%d Stress" % stress, Look.STRESS) if stress > 0 else "plus de Stress en réserve"
	return "%s %s au virage %d : recul, %s et retour en 1re." % [
		tint("Tête-à-queue", Look.DANGER), who(ev.get("p")), int(ev.get("corner_number", 0)), penalty]


func _ev_cluttered(ev: Dictionary) -> String:
	return "%s : %s ne bouge pas et repasse en 1re." % [tint("Main encombrée", Look.WARNING), who(ev.get("p"))]


func _ev_discard(ev: Dictionary) -> String:
	var cards: Array = ev.get("cards", [])
	if str(ev.get("cause", "")) == "replenish":
		return "Les cartes jouées %s passent à la défausse." % de_who(ev.get("p"))
	if cards.is_empty():
		return "%s garde sa main." % who(ev.get("p"))
	return "%s défausse %s." % [who(ev.get("p")), plural(cards.size(), "carte", "cartes")]


func _ev_draw(ev: Dictionary) -> String:
	var n := int(ev.get("count", 0))
	var text := "%s pioche %s." % [who(ev.get("p")), plural(n, "carte", "cartes")] if n > 0 else "%s a déjà une main complète." % who(ev.get("p"))
	if bool(ev.get("reshuffled", false)):
		text += " Défausse remélangée."
	return text


func _ev_gear_set(ev: Dictionary) -> String:
	var why: String = _GEAR_CAUSES.get(str(ev.get("cause", "")), "")
	var text := "%s passe en %s" % [who(ev.get("p")), gear_name(int(ev.get("gear", 1)))]
	return (text + " " + why + ".") if why != "" else text + "."


func _ev_lap(ev: Dictionary) -> String:
	return "%s passe au %s." % [who(ev.get("p")), tint("tour %d" % int(ev.get("lap", 1)), Look.MUSTARD)]


func _ev_finish_crossed(ev: Dictionary) -> String:
	return "%s franchit la %s !" % [who(ev.get("p")), tint("ligne d'arrivée", Look.MUSTARD)]


func _ev_ranks(ev: Dictionary) -> String:
	var parts: PackedStringArray = []
	for r: Variant in ev.get("ranks", []):
		if r is Dictionary:
			parts.append("%s %s" % [ordinal(int(r.get("rank", 0))), who(r.get("p"))])
	if parts.is_empty():
		return "Classement mis à jour."
	return "Classement : %s." % ", ".join(parts)


func _ev_race_finished(ev: Dictionary) -> String:
	var ranking: Array = ev.get("ranking", [])
	if ranking.is_empty():
		return tint("Course terminée !", Look.MUSTARD)
	return "%s Victoire %s !" % [tint("Course terminée !", Look.MUSTARD), de_who(ranking[0])]
