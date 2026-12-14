extends "res://trailer/trailer_shot.gd"
## A title card rendered as a shot (`--trailer-card=<id|json>`, trailer_main.gd):
## the card (title_card.gd spec) is built in the pre-roll so its flames /
## chrome are baked before frame 0, comes in after `delay` s, goes out so
## that its outro ends with the shot (`duration`, default 3 s).

var card_spec: Dictionary = {}
var _card: TitleCard


func setup() -> void:
	_card = add_card(card_spec)


func timeline() -> void:
	await wait(float(card_spec.get("delay", 0.1)))
	await _card.play_in()
	if str(card_spec.get("outro", "fade")) == "fade" and duration > 0.0:
		await at(duration - float(card_spec.get("outro_seconds", 0.35)))
		await _card.play_out()
