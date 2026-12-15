class_name GarageScreen
extends "res://ui/screens/common/screen_base.gd"
## Garage module (DRAFT, GARAGE_REVIEW): plays draft events in order, pumps
## computer picks with a readable delay, lets local humans pick (picks are
## public: a banner names the next human, no hidden handoff), then the review
## with "Prêt pour le départ" per local human. Leaves for the race on PLAN.

const MockMatch := preload("res://ui/screens/common/mock_match.gd")
const DraftView := preload("res://ui/screens/common/garage_draft_view.gd")
const GarageReview := preload("res://ui/screens/common/garage_review.gd")
const GarageIntro := preload("res://ui/screens/common/garage_intro.gd")
const GarageBeats := preload("res://ui/screens/common/garage_beats.gd")
const Draft := preload("res://ui/screens/common/garage_state.gd")
const BOT_THINK := 0.75

var draft: DraftView
var review: GarageReview
var intro: GarageIntro
## demo / shots_dir / fast flags (Session.launch_options + route params).
var flags: Dictionary = {}
var _queue: Array[Dictionary] = []
var _busy := false
var _leaving := false
var _last_human_picker := -1
var _shot_index := 0


func _build() -> void:
	set_header(Txt.UI.GARAGE_TITLE, Txt.UI.GARAGE_EYEBROW)
	music_context = &"garage"
	music_song = ScreenMusic.race_song()
	flags = Session.launch_options.duplicate()
	flags.merge(route_params(), true)
	if Session.entry_route() != &"garage":
		if Session.has_match():
			_leave.call_deferred()
			return
		MockMatch.ensure_draft()
	var help := KitButton.make(Txt.UI.GARAGE_HELP, KitButton.Variant.GHOST, &"help", "F1")
	help.pressed.connect(show_intro)
	header_actions.add_child(help)
	body.add_theme_constant_override(&"margin_top", 12)
	body.add_theme_constant_override(&"margin_bottom", 16)
	draft = DraftView.new()
	draft.pick_pressed.connect(func() -> void: pick(draft.market.selected_id))
	draft.market.selection_changed.connect(func(_id: String) -> void: _refresh_detail())
	draft.market.pick_requested.connect(func(id: String) -> void: pick(id))
	body.add_child(draft)
	review = GarageReview.new()
	review.ready_pressed.connect(func(p: int) -> void: _submit(p, {"type": "garage_ready"}))
	review.visible = false
	body.add_child(review)
	Session.events_published.connect(_on_events)
	_sync()


func _entered() -> void:
	if Session.entry_route() != &"garage":
		return
	if is_demo():
		await demo_shot("round_1", 1.0)
		_advance()
	elif Session.phase() == RacePhase.DRAFT and Draft.picks_done() == 0:
		await show_intro()
	else:
		_advance()


func _exit_tree() -> void:
	if Session.events_published.is_connected(_on_events):
		Session.events_published.disconnect(_on_events)


func is_demo() -> bool:
	return bool(flags.get("demo", false))


func show_intro() -> void:
	if intro != null:
		return
	intro = GarageIntro.new()
	add_child(intro)
	await intro.closed
	intro = null
	_advance()


func _go_back() -> void:
	if intro != null:
		intro.close()
		return
	if not Router.is_busy() and await KitModal.confirm(self, Txt.UI.QUIT_RACE_TITLE, Txt.UI.QUIT_RACE_BODY, Txt.UI.PAUSE_QUIT, Txt.UI.CANCEL):
		_leaving = true
		Session.end_match()
		Router.go(&"main_menu")


## Rebuilds everything from the public snapshot (late attach, resume).
func _sync() -> void:
	var g := Draft.view()
	if Session.phase() == RacePhase.GARAGE_REVIEW:
		_show_review(false)
		return
	draft.roster.setup(Session.seats, g.get("drafted", []))
	draft.market.set_cards(g.get("market", []), true)
	_refresh_turn()


func _human_picking() -> bool:
	var p := Draft.picker()
	return p >= 0 and p in Session.waiting_for_local_humans() and not _busy and _queue.is_empty() and intro == null


func _refresh_turn() -> void:
	var g := Draft.view()
	var picker := Draft.picker()
	set_header(Txt.UI.GARAGE_TITLE, Txt.UI.garage_round(int(g.get("round", 1)), int(g.get("rounds", 3))))
	draft.order.set_state(int(g.get("round", 1)), int(g.get("rounds", 3)), g.get("order", []), Draft.picked_this_round(), picker)
	var s := Session.seat(picker)
	var text := "" if s == null else (Txt.UI.garage_your_pick(s.name) if picker in Session.local_humans() else Txt.UI.garage_bot_picking(s.name))
	draft.roster.set_turn(picker, Draft.picked_this_round(), Txt.UI.GARAGE_PICKING)
	draft.set_picker(text, Palette.player_color(s.color_index) if s != null else Look.MUSTARD)
	draft.market.selectable = _human_picking()
	_refresh_detail()


func _refresh_detail() -> void:
	var id := draft.market.selected_id
	var card: Dictionary = draft.market.view_of(id).card if id != "" else {}
	var hint := Txt.UI.GARAGE_SELECT_HINT if _human_picking() else Txt.UI.GARAGE_WATCH_HINT
	draft.set_detail(card, hint)
	var s := Session.seat(Draft.picker())
	if not _human_picking():
		draft.pick_button.set_disabled_reason(Txt.UI.garage_not_your_pick(s.name) if s != null else Txt.UI.GARAGE_WAIT)
	elif id == "":
		draft.pick_button.set_disabled_reason(Txt.UI.GARAGE_PICK_FIRST)
	else:
		draft.pick_button.set_disabled_reason("")


func _unhandled_input(event: InputEvent) -> void:
	if draft == null or not draft.visible or not _human_picking():
		return
	if event.is_action_pressed(&"ui_left") or event.is_action_pressed(&"ui_right"):
		draft.market.move_selection(-1 if event.is_action_pressed(&"ui_left") else 1)
		get_viewport().set_input_as_handled()


## Submits the local picker's choice.
func pick(card_id: String) -> void:
	if card_id == "" or not _human_picking():
		return
	_submit(Draft.picker(), {"type": "draft_pick", "card": card_id})


func _submit(p: int, action: Dictionary) -> void:
	var r := Session.submit(p, action)
	if not r.ok:
		KitToast.show_on(self, Txt.reason(r.reason, r.reason_args), &"warning")
		GarageBeats.sfx(self, &"ui_error")


func _on_events(events: Array[Dictionary]) -> void:
	_queue.append_array(events)
	if not _busy:
		_drain.call_deferred()


func _drain() -> void:
	if _busy or _leaving:
		return
	_busy = true
	draft.market.selectable = false
	while not _queue.is_empty() and is_inside_tree():
		await GarageBeats.play(self, _queue.pop_front())
	_busy = false
	if is_inside_tree():
		_advance()


## Decides what happens next once every event has been shown.
func _advance() -> void:
	if _busy or _leaving or intro != null or not _queue.is_empty() or not is_inside_tree():
		return
	match Session.phase():
		RacePhase.DRAFT:
			_refresh_turn()
			if Session.bots_pending():
				await get_tree().create_timer(_think()).timeout
				if not _busy and is_inside_tree():
					Session.pump()
			else:
				await _announce_human()
		RacePhase.GARAGE_REVIEW:
			if not review.visible:
				_show_review(true)
				await demo_shot("review", 0.8)
			if Session.bots_pending():
				await get_tree().create_timer(_think()).timeout
				if is_inside_tree():
					Session.pump()
		RacePhase.PLAN, RacePhase.RESOLVE, RacePhase.FINISHED:
			_leave()


## Readable pause before a computer decides (shorter with --fast).
func _think() -> float:
	return 0.12 if bool(flags.get("fast", false)) else maxf(Settings.scaled_duration(BOT_THINK), 0.05)


func _announce_human() -> void:
	var p := Draft.picker()
	if p < 0 or p == _last_human_picker:
		return
	_last_human_picker = p
	if Session.local_humans().size() >= 2:
		GarageBeats.sfx(self, &"handoff")
		await KitBanner.play(self, Txt.UI.garage_your_pick(Session.seat(p).name), Txt.UI.GARAGE_HOTSEAT_HINT,
				Palette.player_color(Session.seat(p).color_index), 0.9)


func _show_review(animate: bool) -> void:
	set_header(Txt.UI.GARAGE_TITLE, Txt.UI.GARAGE_REVIEW_EYEBROW)
	var g := Draft.view()
	draft.visible = false
	review.visible = true
	review.setup(Session.seats, g.get("drafted", []), g.get("ready", []), Session.local_humans())
	if animate:
		review.modulate.a = 0.0
		create_tween().tween_property(review, ^"modulate:a", 1.0, Look.motion(Look.T_SLOW))
	var humans := Session.waiting_for_local_humans()
	if not humans.is_empty() and review.button_of(humans[0]) != null:
		review.button_of(humans[0]).grab_focus.call_deferred()


func _leave() -> void:
	if _leaving:
		return
	_leaving = true
	Router.go(Session.entry_route(), flags)


## Saves a numbered screenshot when running a demo with --shots.
func demo_shot(label: String, settle: float = 0.0) -> void:
	var dir := str(flags.get("shots_dir", ""))
	if dir == "" or not is_demo():
		return
	if settle > 0.0:
		await get_tree().create_timer(settle).timeout
	_shot_index += 1
	await Ui.screenshot(self, dir.path_join("garage_%02d_%s.png" % [_shot_index, label]))
