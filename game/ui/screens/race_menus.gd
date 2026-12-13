extends Node
## Race screen keys and modals: Échap pause menu, help, journal and
## recenter shortcuts. Holds the director and the flow while a modal is open.

const HelpModal := preload("res://presentation/race/help_modal.gd")
const PauseMenu := preload("res://presentation/race/pause_menu.gd")

var screen: Node
var _modal_open := false


func is_modal_open() -> bool:
	return _modal_open


func _unhandled_input(event: InputEvent) -> void:
	if _modal_open:
		return
	if event.is_action_pressed(&"ui_cancel"):
		open_pause()
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_J:
			screen.hud.journal.toggle()
		KEY_H:
			open_help()
		KEY_C:
			screen.hud.board.recenter()
		_:
			return
	get_viewport().set_input_as_handled()


func open_help() -> void:
	if _modal_open:
		return
	_modal_open = true
	screen.director.held = true
	var step: String = screen.beats.steps.active_key()
	await HelpModal.open(screen, Txt.help_page_for_step(step if step != "" else "SHIFT"))
	_modal_open = false
	screen.director.held = false


func open_pause() -> void:
	if _modal_open:
		return
	_modal_open = true
	screen.director.held = true
	screen.flow.held = true
	var can_save := not Session.local_humans().is_empty()
	var choice: StringName = await PauseMenu.open(screen, can_save)
	match choice:
		&"settings":
			if Router.can_go(&"settings") and not Router.is_busy():
				if await Router.go(&"settings", {"from": &"race"}):
					return
		&"quit":
			if await KitModal.confirm(screen, Txt.UI.QUIT_RACE_TITLE, Txt.UI.QUIT_RACE_BODY if can_save else "",
					Txt.UI.PAUSE_QUIT, Txt.UI.CANCEL):
				if await _leave(Session.end_match):
					return
		&"abandon":
			if await KitModal.confirm(screen, Txt.UI.ABANDON_TITLE, Txt.UI.ABANDON_BODY, Txt.UI.PAUSE_ABANDON,
					Txt.UI.CANCEL, true):
				if await _leave(Session.abandon):
					return
	_modal_open = false
	screen.director.held = false
	screen.flow.held = false
	screen.flow.advance()


## Ends the match ([param end]) and goes to the main menu, only when the
## Router can navigate now; false (race untouched) otherwise.
func _leave(end: Callable) -> bool:
	if Router.is_busy() or not Router.can_go(&"main_menu"):
		return false
	end.call()
	return await Router.go(&"main_menu")
