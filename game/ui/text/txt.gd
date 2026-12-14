class_name Txt
extends RefCounted
## All player-facing French text (DESIGN §6). Static helpers only; the
## implementation is split by topic in this folder:
## txt_steps.gd, txt_reasons.gd, txt_events.gd (+ txt_events_garage.gd),
## txt_captions.gd, txt_cards.gd, txt_help.gd, txt_ui.gd (screens), txt_race.gd
## (race screen). Screens append their strings to txt_ui.gd / txt_race.gd only.
##
## [codeblock]
## Txt.step_name("SLIPSTREAM")            # "Aspiration"
## Txt.reason(&"need_heat", {"amount": 1}) # "Il faut 1 Chaleur dans ton moteur."
## Txt.event(ev, ["Léa", "Max"], colors)   # BBCode journal sentence
## Txt.card_title("upg_07_brakes")         # "Freins"
## [/codeblock]

const Steps := preload("res://ui/text/txt_steps.gd")
const Reasons := preload("res://ui/text/txt_reasons.gd")
const Events := preload("res://ui/text/txt_events_garage.gd")
const Captions := preload("res://ui/text/txt_captions.gd")
## Generic screen strings: `Txt.UI.MENU_LOCAL`, `Txt.UI.stat_label(key)`…
const UI := preload("res://ui/text/txt_ui.gd")
## Race-screen strings: `Txt.Race.PLAN_SUBMIT`, `Txt.Race.turn_title(name)`…
const Race := preload("res://ui/text/txt_race.gd")
const Cards := preload("res://ui/text/txt_cards.gd")
## Online play: `Txt.Net.error(key)`, `Txt.Net.status(key)`, share hints.
const Net := preload("res://ui/text/txt_net.gd")
const Help := preload("res://ui/text/txt_help.gd")
## Track library / editor: `Txt.Tracks.error(key)`, `Txt.Tracks.issue(issue)`, badges.
const Tracks := preload("res://ui/text/txt_tracks.gd")
## Track editor screen: `Txt.Editor.mode_name(m)`, `Txt.Editor.hint(key)`, labels.
const Editor := preload("res://ui/text/txt_editor.gd")
## Songs: `Txt.Music.title(id)`, `Txt.Music.theme(id)` (ids: MusicCatalog).
const Music := preload("res://ui/text/txt_music.gd")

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


## One-sentence description of the step ([param own] false: third person,
## for a step another seat is playing).
static func step_description(step: Variant, own: bool = true) -> String:
	return Steps.description(step, own)


## 1-based rule number of a step (0 if unknown).
static func step_number(step: Variant) -> int:
	return Steps.number(step)


## Tracker tooltip of a skipped step: "Aspiration — sautée" + reason line.
static func step_skipped_tooltip(step: Variant, reason_text: String) -> String:
	var why := reason_text if reason_text != "" else reason("nothing_to_do")
	return "%s — sautée\n%s" % [step_title(step), why]


## Short reason for a skipped step in the tracker ("Personne juste devant").
static func step_skip_reason(_step: Variant, reason_key: String) -> String:
	return Race.skip_reason(reason_key)


# --- Reasons -------------------------------------------------------------------

## French sentence for an engine reason key (never returns the key itself).
static func reason(key: Variant, args: Dictionary = {}) -> String:
	return Reasons.text(String(key), args)


## True if the reason key has a dedicated sentence.
static func has_reason(key: Variant) -> bool:
	return Reasons.has(String(key))


# --- Events --------------------------------------------------------------------

## French BBCode sentence for an engine event. [param names] = player names by
## player id; [param colors] (optional) = their seat colours; [param cards]
## (optional) resolves card ids some events carry (`symbol_used.card`,
## `cost_paid.card`…): a Dictionary id → card, or a Callable such as
## `Session.card_face`. Without it those cards read "une carte".
static func event(ev: Dictionary, names: Array, colors: Array = [], cards: Variant = null) -> String:
	return Events.new(names, colors, cards).sentence(ev)


## Same as [method event] with BBCode tags removed (accessibility, logs).
static func event_plain(ev: Dictionary, names: Array, cards: Variant = null) -> String:
	return strip_bbcode(event(ev, names, [], cards))


## Short plain caption for the director's banners / popups ("Tête-à-queue !",
## "Virage 2 · Limite 3 · Vitesse 6 → −3 Chaleur"); "" for silent events.
static func caption(ev: Dictionary, names: Array, cards: Variant = null) -> String:
	return Captions.new(names, cards).caption(ev)


## Tone of a caption: &"info", &"success", &"warning", &"danger", &"heat",
## &"cooldown", &"stress", &"boost", &"adrenaline" or &"slipstream".
static func caption_tone(ev: Dictionary) -> StringName:
	return Captions.tone(ev)


## Every engine event type (all have a dedicated sentence).
static func event_types() -> Array[String]:
	return Events.all_types()


## True if the event type has a dedicated sentence (not the generic fallback).
static func has_event(type: String) -> bool:
	return Events.new([], []).handles(type)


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


## Tooltip line of a card with one fixed Speed: "Avance de 3 cases." ("" otherwise).
static func card_speed_line(face: Dictionary) -> String:
	var speeds: Array = face.get("speeds", [])
	if speeds.size() != 1 or str(face.get("kind", "")) in ["heat", "stress"]:
		return ""
	var n := int(speeds[0])
	if n <= 0:
		return ""
	return "Avance de %d case%s." % [n, "s" if n > 1 else ""]


## True for the symbols the player cannot decline ("+", Heat, Scrap, Adjust Speed Limit).
static func is_symbol_mandatory(kind: String) -> bool:
	return Cards.is_mandatory(kind)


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


## "Manche 4 · Tour de piste 2/3" ("Tour" alone means a player's turn).
static func round_label(round_number: int, lap: int, laps: int) -> String:
	return "Manche %d · Tour de piste %d/%d" % [round_number, clampi(lap, 1, maxi(laps, 1)), laps]


## Removes BBCode tags from [param text].
static func strip_bbcode(text: String) -> String:
	var re := RegEx.create_from_string("\\[/?[a-z_]+(=[^\\]]*)?\\]")
	return re.sub(text, "", true)
