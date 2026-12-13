class_name Txt
extends RefCounted
## All player-facing French text (DESIGN §6). Static helpers only; the
## implementation is split by topic in this folder:
## txt_steps.gd, txt_reasons.gd, txt_events.gd, txt_cards.gd, txt_help.gd.
##
## [codeblock]
## Txt.step_name("SLIPSTREAM")            # "Aspiration"
## Txt.reason(&"need_heat", {"amount": 1}) # "Il faut 1 Chaleur dans ton moteur."
## Txt.event(ev, ["Léa", "Max"], colors)   # BBCode journal sentence
## Txt.card_title("upg_07_brakes")         # "Freins"
## [/codeblock]

const Steps := preload("res://ui/text/txt_steps.gd")
const Reasons := preload("res://ui/text/txt_reasons.gd")
const Events := preload("res://ui/text/txt_events.gd")
const Cards := preload("res://ui/text/txt_cards.gd")
const Help := preload("res://ui/text/txt_help.gd")

## The 9 rule steps in order (SHIFT, PLAY, REVEAL … REPLENISH).
const STEPS: Array[String] = Steps.ORDER


# --- Steps -------------------------------------------------------------------

## Short step name ("Rapport", "Aspiration"). Accepts engine step strings
## (RaceStep), "SHIFT"/"PLAY", or the 1-based number.
static func step_name(step: Variant) -> String:
	return Steps.name_of(step)


## Long step title ("Vérification des virages").
static func step_title(step: Variant) -> String:
	return Steps.long_name(step)


## One-sentence description of the step.
static func step_description(step: Variant) -> String:
	return Steps.description(step)


## 1-based rule number of a step (0 if unknown).
static func step_number(step: Variant) -> int:
	return Steps.number(step)


# --- Reasons -------------------------------------------------------------------

## French sentence for an engine reason key (never returns the key itself).
static func reason(key: Variant, args: Dictionary = {}) -> String:
	return Reasons.text(String(key), args)


## True if the reason key has a dedicated sentence.
static func has_reason(key: Variant) -> bool:
	return Reasons.has(String(key))


# --- Events --------------------------------------------------------------------

## French BBCode sentence for an engine event. [param names] = player names by
## player id; [param colors] (optional) = their seat colours.
static func event(ev: Dictionary, names: Array, colors: Array = []) -> String:
	return Events.new(names, colors).sentence(ev)


## Same as [method event] with BBCode tags removed (captions, accessibility).
static func event_plain(ev: Dictionary, names: Array) -> String:
	return strip_bbcode(event(ev, names))


## Every event type that has a sentence.
static func event_types() -> Array[String]:
	return Events.TYPES


# --- Cards & symbols -----------------------------------------------------------

## French title for a card def id ("speed_3" → "Vitesse", "upg_44_wing" → "Aileron").
static func card_title(def_id: String) -> String:
	return Cards.title(def_id)


## Short label of a card dict ("Vitesse 3", "Stress").
static func card_label(card: Dictionary) -> String:
	return Events.card_label(card)


## Full rules text generated from the card face's symbols (one sentence per line).
static func card_rules(face: Dictionary) -> String:
	return Cards.rules(face)


## Compact rules phrase for drawing on large cards.
static func card_rules_short(face: Dictionary) -> String:
	return Cards.rules_short(face)


## French name of a symbol kind ("cooldown" → "Refroidissement").
static func symbol_name(kind: String) -> String:
	return Cards.symbol_name(kind)


## French description of a symbol with its amount.
static func symbol_description(kind: String, amount: int = 1) -> String:
	return Cards.symbol_description(kind, amount)


# --- Help ------------------------------------------------------------------------

## Glossary entries [{term, definition}].
static func glossary() -> Array[Dictionary]:
	return Help.glossary()


## Every "Comment jouer" page [{id, title, body (BBCode)}].
static func help_pages() -> Array[Dictionary]:
	return Help.pages()


## One help page by id (empty if unknown).
static func help_page(id: String) -> Dictionary:
	return Help.page(id)


## Help page id for the "?" button of a step.
static func help_page_for_step(step: Variant) -> String:
	return Help.page_for_step(step)


# --- Formatting --------------------------------------------------------------------

## "1er", "2e", "3e"…
static func ordinal(n: int) -> String:
	return Events.ordinal(n)


## "1re", "2e"… for gears.
static func gear_name(gear: int) -> String:
	return Events.gear_name(gear)


## "Manche 4 · Tour 2/3".
static func round_label(round_number: int, lap: int, laps: int) -> String:
	return "Manche %d · Tour %d/%d" % [round_number, clampi(lap, 1, maxi(laps, 1)), laps]


## Removes BBCode tags from [param text].
static func strip_bbcode(text: String) -> String:
	var re := RegEx.create_from_string("\\[/?[a-z_]+(=[^\\]]*)?\\]")
	return re.sub(text, "", true)
