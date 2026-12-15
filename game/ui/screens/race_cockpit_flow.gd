extends Node
## Cockpit side of the race flow (base of race_flow.gd): whose hand, gear and
## counters the cockpit shows, the hot-seat hand cover (« Main cachée… » on
## bot turns, « À toi, Léa ! » + « Afficher ma main » on human turns).

const R := preload("res://ui/text/txt_race.gd")

var screen: RaceScreen
var cockpit_owner := -1


## Advances the flow (race_flow.gd overrides it).
func advance() -> void:
	pass


func humans() -> Array[int]:
	return Session.local_humans()


func _show_reveal_prompt(p: int) -> void:
	var step := screen.beats.steps.active_key()
	var action := screen.hud.action
	action.show_header(R.step_eyebrow(step) if step != "" else "", R.your_turn(screen.name_of(p)),
		R.REVEAL_PROMPT, screen.color_of(p))
	action.set_primary(R.SHOW_HAND, reveal_hand, "", &"eye")
	_focus_primary()


func _focus_primary() -> void:
	var b := screen.hud.action.primary_button()
	if b.is_visible_in_tree() and not b.disabled:
		KitFx.focus_later(b)


func _set_owner(p: int, covered: bool) -> void:
	var cockpit := screen.hud.cockpit
	var changed := p != cockpit_owner
	cockpit_owner = p
	cockpit.set_dimmed(false)
	if p < 0:
		cockpit.set_hand_owner("", Look.MUSTARD)
		return
	cockpit.set_hand_owner(R.hand_owner(screen.name_of(p)), screen.color_of(p))
	cockpit.set_cover(R.hand_cover(screen.name_of(p)) if covered else "", true, screen.color_of(p).lightened(0.25))
	if changed:
		_sync_cockpit(p)
	if changed or not covered:
		screen.refresh_hand()


## Hot-seat, another seat (bot, remote) plays: no human's hand can be shown
## and the cockpit counters (still the last human's) are dimmed.
func _hide_hand() -> void:
	var cockpit := screen.hud.cockpit
	if cockpit_owner < 0:
		cockpit_owner = humans()[0]
		_sync_cockpit(cockpit_owner)
	cockpit.set_cover(R.HAND_HIDDEN, false)
	cockpit.set_dimmed(true)


## Counters and gear of the new cockpit owner (never another player's).
func _sync_cockpit(p: int) -> void:
	var st: Dictionary = screen.beats.vm.player(p)
	if st.is_empty():
		return
	var cockpit := screen.hud.cockpit
	cockpit.set_counters(int(st["engine"]), int(st["deck"]), int(st["discard"]), false)
	if not screen.plan.is_open():
		cockpit.shifter.set_current(int(st["gear"]))
		cockpit.clear_shift_costs()


func reveal_hand() -> void:
	if cockpit_owner < 0:
		return
	_set_owner(cockpit_owner, false)
	advance()
