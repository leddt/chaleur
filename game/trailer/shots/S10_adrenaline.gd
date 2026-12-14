extends "res://trailer/shots/_race_kit.gd"
## S10 « En arrière ? Adrénaline ! » (storyboard bars 21-22): Orsainville,
## 6 cars. Léa is at the back of the pack; in her React step the Adrénaline
## line is offered. On b3 « Utiliser » is clicked: she gains one extra space.
## Board + the action panel only; camera on Léa, push-in. Storyboard b3 =
## the click, b5-b8 the extra space.

const LEA := 0
const SEED := 3
const ADRENALINE_COMMAND := 143


func _init() -> void:
	duration = sb_duration(8)


func setup() -> void:
	# Command 143 = Léa's adrenaline (round 6, after her 29 -> 37 reveal move).
	await open_scenario(moment("orsainville", SEED, 1, 1, 6, ADRENALINE_COMMAND))
	await wait_until(func() -> bool: return _use_button() != null, 10.0)
	hold_before("move", LEA)
	board_only()
	reveal([&"action"], 0.0)
	cam_lock(true)
	cam_follow(LEA, 2.6, 0.0, Vector2(-200, 40))


func is_ready_to_roll() -> bool:
	return _use_button() != null


## The « Utiliser » button of the Adrénaline line of the React checklist.
func _use_button() -> BaseButton:
	if race() == null:
		return null
	return find_first(func(n: Node) -> bool:
		if not (n is BaseButton and (n as BaseButton).is_visible_in_tree()):
			return false
		var row := n.get_parent()
		while row != null and row != race().hud.action:
			if find_first(func(m: Node) -> bool: return m is Label and str((m as Label).text).contains("Adrénaline"), row) != null:
				return true
			row = row.get_parent()
		return false, race().hud.action) as BaseButton


func timeline() -> void:
	cam_follow(LEA, 3.0, sb(3), Vector2(-160, 40))
	await at_sb(3)
	await click(_use_button(), 0.1)
	pace(4.0)  # the quick beats between the click and the move
	conceal([&"action"], 0.25)
	await held_at()
	await at_sb(4.6)
	cam_follow(LEA, 3.4, 1.6, Vector2(-60, 40), Tween.TRANS_CUBIC, Tween.EASE_OUT)
	await at_sb(5)
	pace(0.8)  # the extra space, a touch slower
	cue()
	await wait(0.6)
	cam_shake(4.0, 0.3)
