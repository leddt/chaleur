extends RefCounted
## Input of a local human during RESOLVE (DESIGN §5.2): the action panel shows
## a checklist built from options() (ChecklistModel) with one primary button;
## Slipstream offers "Prendre l'aspiration (+N)" / "Non merci"; Discard selects
## cards in the hand. Hovering a choice previews the landing (ghost car).

signal acted(player: int, cmd: Dictionary)

const ChecklistModel := preload("res://presentation/race/checklist_model.gd")
const CardPicker := preload("res://presentation/race/card_picker.gd")
const ResolveForecast := preload("res://presentation/race/resolve_forecast.gd")
const RaceHud := preload("res://presentation/race/race_hud.gd")
const R := preload("res://ui/text/txt_race.gd")

var hud: RaceHud
var player := -1
var current_mode := ""
var _opts: Dictionary = {}
var _discardable: Array = []
var _gear := 0
var _ghost_hint: Label


func _init(p_hud: RaceHud) -> void:
	hud = p_hud
	ChecklistRow.mandatory_text = R.MANDATORY.to_upper()
	hud.cockpit.hand.selection_changed.connect(func(_ids: Array[String]) -> void:
		if current_mode == "discard":
			_sync_discard())


## Builds the panel for [param p] from its options ([param gear]: current
## gear, explains a gear without cooldown). Returns the mode ("" = nothing to do).
func open(p: int, color: Color, gear: int = 0) -> String:
	player = p
	_gear = gear
	_opts = Session.options(p)
	current_mode = ChecklistModel.mode(_opts)
	var step := str(_opts.get("step", ""))
	match current_mode:
		"react", "costs", "choice":
			_open_checklist(step, color)
		"slipstream":
			_open_slipstream(color)
		"discard":
			_open_discard(color)
	if current_mode != "":
		hud.hints.offer(current_mode)
	return current_mode


func close() -> void:
	if current_mode == "discard":
		hud.cockpit.hand.max_selection = 0
		hud.cockpit.hand.set_highlighted_ids([])
	current_mode = ""
	hud.board.hide_ghost(player)
	hud.forecast.visible = false


## True when the panel already shows [param p]'s current decision (same mode).
func is_showing(p: int) -> bool:
	return current_mode != "" and p == player and ChecklistModel.mode(Session.options(p)) == current_mode


## Submits [param cmd] exactly as the matching button would.
func perform(cmd: Dictionary) -> bool:
	hud.board.hide_ghost(player)
	var r: CmdResult = Session.submit(player, cmd)
	if not r.ok:
		KitToast.show_on(hud, Txt.reason(r.reason, r.reason_args), &"warning")
		return false
	close()
	acted.emit(player, cmd)
	return true


func _open_checklist(step: String, color: Color) -> void:
	var titles := {"react": [R.REACT_TITLE, R.REACT_HINT], "costs": [R.COSTS_TITLE, R.COSTS_HINT],
		"choice": [R.CHOICE_TITLE, R.CHOICE_HINT]}
	var t: Array = titles[current_mode]
	hud.action.show_header(R.step_eyebrow(step), str(t[0]), str(t[1]), color)
	_speed_line()
	var card_name := func(id: String) -> String: return Txt.card_label(Session.card_face(id))
	for row: Dictionary in ChecklistModel.by_priority(ChecklistModel.rows(_opts, card_name, _gear)):
		hud.action.add_body(_make_row(row, color))
	ResolveForecast.show(hud, player, _opts, current_mode)
	var prim := ChecklistModel.primary(_opts)
	if not prim.is_empty():
		var cmd: Dictionary = prim["cmd"]
		hud.action.set_primary(str(prim["text"]), func() -> void: perform(cmd), str(prim["reason"]) if not bool(prim["ok"]) else "", &"check")


## Speed line: current Speed (React, costs) or the other cards' sum (choice).
func _speed_line() -> void:
	if current_mode == "react":
		var turn: Variant = _opts.get("turn")
		if turn is Dictionary:
			hud.action.add_line(R.current_speed(int((turn as Dictionary).get("speed", 0))), Look.TEXT, Look.FS_M, &"boost")
		return
	var known := int(Session.preview_move(player, 0).get("speed", 0))
	hud.action.add_line(R.choice_known(known) if current_mode == "choice" else R.current_speed(known), Look.TEXT, Look.FS_M, &"boost")


func _make_row(row: Dictionary, _color: Color) -> ChecklistRow:
	var accent := _tone(StringName(row["tone"]))
	var speed := int(row["speed"])
	var detail := str(row["detail"])
	var preview := {}
	if speed >= 0:
		preview = Session.preview_move(player, speed)
		if current_mode == "choice":
			detail = R.choice_total(int(preview.get("speed", 0)))
	var item := ChecklistRow.make(StringName(row["icon"]), str(row["label"]), detail, str(row["action"]),
		bool(row["mandatory"]), accent)
	item.set_state(StringName(row["state"]), str(row["detail"]) if row["state"] == "disabled" else "")
	var cmd: Dictionary = row["cmd"]
	var pick := str(row["pick"])
	var amount := int(row["amount"])
	item.action_pressed.connect(func() -> void:
		if pick != "":
			_pick_then(cmd, pick, amount)
		elif not cmd.is_empty():
			perform(cmd))
	if speed >= 0:
		item.mouse_entered.connect(func() -> void: _ghost(preview))
		item.mouse_exited.connect(func() -> void: hud.board.hide_ghost(player))
	return item


func _pick_then(cmd: Dictionary, pick: String, amount: int) -> void:
	var me: Dictionary = Session.view_snapshot(player).get("me", {})
	var cards: Array = []
	if pick == "salvage":
		cards = me.get("discard", [])
	else:
		for c: Dictionary in me.get("hand", []):
			if str(c.get("kind", "")) == "stress":
				cards.append(c)
	var title := Txt.symbol_name(pick)
	var ids: Variant = await CardPicker.pick(hud, title, Txt.symbol_description(pick, amount), cards, amount)
	if ids == null:
		return
	var full := cmd.duplicate(true)
	full["args"] = {"cards": ids}
	perform(full)


func _open_slipstream(color: Color) -> void:
	hud.action.show_header(R.step_eyebrow("SLIPSTREAM"), R.SLIPSTREAM_TITLE, R.SLIPSTREAM_HINT, color)
	var choices := ChecklistModel.slipstream_choices(_opts)
	for i in choices.size():
		var ch: Dictionary = choices[i]
		var cmd: Dictionary = ch["cmd"]
		var button: KitButton
		if i == 0:
			hud.action.set_primary(str(ch["text"]), func() -> void: perform(cmd), "", &"slipstream")
			button = hud.action.primary_button()
		else:
			button = KitButton.make(str(ch["text"]), KitButton.Variant.SECONDARY, &"slipstream")
			button.pressed.connect(func() -> void: perform(cmd))
			hud.action.add_body(button)
		_hover_slip(button, int(ch["boost"]), int(ch["distance"]))
	_ghost_hint = hud.action.add_line(R.ghost_hint(int(choices[0]["distance"]) if not choices.is_empty() else 2), Look.SLIPSTREAM, Look.FS_S, &"eye")
	hud.action.set_secondary(R.ACTION_SLIPSTREAM_NO, func() -> void: perform({"type": "slipstream", "use": false}), &"cross")
	if not choices.is_empty():
		_show_slip(int(choices[0]["boost"]), int(choices[0]["distance"]))


func _hover_slip(button: Control, boost: int, distance: int) -> void:
	button.mouse_entered.connect(func() -> void:
		if current_mode == "slipstream":
			_show_slip(boost, distance))


func _show_slip(boost: int, distance: int) -> void:
	if is_instance_valid(_ghost_hint):
		_ghost_hint.text = R.ghost_hint(distance)
	_ghost(ResolveForecast.slipstream(hud, player, boost, distance))


func _open_discard(color: Color) -> void:
	hud.action.show_header(R.step_eyebrow("DISCARD"), R.DISCARD_TITLE, R.DISCARD_HINT, color)
	_discardable = _opts.get("discardable", [])
	var hand: HandView = hud.cockpit.hand
	hand.max_selection = -1
	var blocked: Array[String] = []
	for id in hand.card_ids():
		if not (id in _discardable):
			blocked.append(id)
	hand.set_disabled_ids(blocked, Txt.reason(&"not_discardable", {}))
	hand.set_highlighted_ids(_discardable)
	hand.clear_selection()
	_sync_discard()


func _sync_discard() -> void:
	var ids: Array[String] = hud.cockpit.hand.selected_ids()
	hud.action.set_primary(R.discard_button(ids.size()), func() -> void:
		perform({"type": "discard", "cards": hud.cockpit.hand.selected_ids()}), "", &"discard" if ids.size() > 0 else &"check")


func _ghost(preview: Dictionary) -> void:
	var to: Variant = preview.get("to")
	if to is Dictionary:
		hud.board.show_ghost(player, float((to as Dictionary).get("progress", 0)), float((to as Dictionary).get("spot", 0)))


static func _tone(tone: StringName) -> Color:
	match tone:
		&"cooldown":
			return Look.COOLDOWN
		&"boost":
			return Look.BOOST
		&"adrenaline":
			return Look.ADRENALINE
		&"heat":
			return Look.HEAT
	return Look.INFO
