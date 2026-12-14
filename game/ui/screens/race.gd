class_name RaceScreen
extends Control
## Race screen (DESIGN §5.2–5.4): HUD + board + director, fed by Session
## events. Flow (pump / ask humans): race_flow.gd. Demo and screenshots:
## race_demo.gd (Router params demo / shots_dir / fast / demo_humans).

const RaceHud := preload("res://presentation/race/race_hud.gd")
const Director := preload("res://presentation/race/director.gd")
const RaceBeats := preload("res://presentation/race/race_beats.gd")
const PlanController := preload("res://presentation/race/plan_controller.gd")
const ResolvePanel := preload("res://presentation/race/resolve_panel.gd")
const Narrator := preload("res://ui/screens/race_narrator.gd")
const Menus := preload("res://ui/screens/race_menus.gd")
const Flow := preload("res://ui/screens/race_flow.gd")
const Demo := preload("res://ui/screens/race_demo.gd")
const RaceOnline := preload("res://ui/screens/race_online.gd")
const OnlineRoutes := preload("res://ui/screens/online/online_routes.gd")
const R := preload("res://ui/text/txt_race.gd")

var hud: RaceHud
var director: Director
var beats: RaceBeats
var plan: PlanController
var resolve: ResolvePanel
var flow: Flow
var demo: Demo
var _names: Array[String] = []
var _colors: Array[Color] = []
var narrator: Narrator
var menus: Menus
## Online helper (race_online.gd), null offline.
var online: RaceOnline
## Tests: replaces the end-of-race navigation (results screen).
var race_over_handler: Callable


func _ready() -> void:
	var params := Router.params()
	if not Session.has_match():
		push_error("Race screen opened without a match")
		Router.go.call_deferred(&"main_menu")
		return
	demo = Demo.new()
	demo.screen = self
	add_child(demo)
	demo.prepare(params)
	_build()
	online = RaceOnline.attach(self) as RaceOnline
	_connect()
	sync_from_snapshot()
	narrator.attach_journal()
	demo.start()
	flow.advance.call_deferred()


func name_of(p: int) -> String:
	return _names[p] if p >= 0 and p < _names.size() else "?"


func color_of(p: int) -> Color:
	return _colors[p] if p >= 0 and p < _colors.size() else Look.MUSTARD


# --- ctx for the beats -----------------------------------------------------------

func cockpit_player() -> int:
	return flow.cockpit_owner


func hand_visible() -> bool:
	return flow.hand_visible()


func shot(key: String) -> void:
	await demo.shot(key)


## Plans revealed: the cockpit owner's planned cards leave the hand face down.
func on_plans_revealed() -> void:
	var cards: Array = flow.planned_cards.get(flow.cockpit_owner, [])
	if cards.is_empty() or not hand_visible() or director.instant():
		return
	for id: Variant in cards:
		hud.cockpit.hand.fly_out(str(id), hud.strip.get_global_rect().get_center())
	await director.wait(0.4)


# --- Snapshot / HUD ---------------------------------------------------------------

## Applies the public snapshot to every widget (director drained).
func sync_from_snapshot() -> void:
	var snap := Session.public_snapshot()
	beats.vm.load_snapshot(snap)
	var pos := {}
	for i in beats.vm.count():
		var st := beats.vm.player(i)
		var on_board := bool(snap["players"][i].get("on_board", true))
		if on_board:
			pos[i] = {"progress": st["progress"], "spot": st["spot"]}
		# Hall of Fame cars leave the board (DESIGN §2.5), except on the final podium.
		hud.board.set_car_visible(i, on_board or Session.is_finished())
	hud.board.place_cars(pos)
	refresh_standings()
	var q := flow.cockpit_owner
	if q >= 0:
		var st := beats.vm.player(q)
		hud.cockpit.set_counters(int(st["engine"]), int(st["deck"]), int(st["discard"]), false)
		if not plan.is_open():
			hud.cockpit.shifter.set_current(int(st["gear"]))
			hud.cockpit.clear_shift_costs()
		refresh_hand()


func refresh_standings() -> void:
	var statuses := {}
	for p in beats.vm.count():
		var st := beats.vm.player(p)
		var s: StringName = &"waiting"
		if bool(st["finished"]):
			s = &"finished"
		elif beats.vm.phase == RacePhase.RESOLVE and beats.vm.active == p:
			s = &"active"
		elif beats.vm.phase == RacePhase.PLAN and bool(st["planned"]):
			s = &"planned"
		statuses[p] = s
	hud.standings.refresh(beats.vm, _names, _colors, statuses, beats.vm.laps)


## Puts the cockpit owner's real hand in the HandView (if visible).
func refresh_hand() -> void:
	var q := flow.cockpit_owner
	if q < 0 or hud.cockpit.is_covered():
		return
	var me: Dictionary = Session.view_snapshot(q).get("me", {})
	var cards: Array = me.get("hand", [])
	var ids: Array[String] = []
	for c: Dictionary in cards:
		ids.append(str(c.get("id", "")))
	if ids != hud.cockpit.hand.card_ids():
		hud.cockpit.set_hand_cards(cards)
	hud.cockpit.set_empty_message(R.SPECTATOR_HAND if Session.local_humans().is_empty() and cards.is_empty() else "")


## Online client: a command is on its way to the host (input locked).
func input_locked() -> bool:
	return online != null and online.awaiting


## Action panel while others play (or bots plan).
func show_watching() -> void:
	if online != null and online.show_watching():
		return
	var a := beats.vm.active
	if Session.phase() == RacePhase.PLAN or a < 0:
		hud.action.show_header(R.PLAN_EYEBROW, R.PLAN_TITLE, R.BOTS_THINKING, Look.MUSTARD)
		return
	var step := beats.steps.active_key()
	hud.action.show_header(R.step_eyebrow(step) if step != "" else "", R.watch_title(name_of(a)),
		Txt.step_description(step, false) if step != "" else R.WATCH_HINT, color_of(a))
	if not Session.local_humans().is_empty():
		hud.hints.offer("watch")


## End of race: results screen (demo with shots: quit).
func race_over() -> void:
	if race_over_handler.is_valid():
		race_over_handler.call()
		return
	if await demo.finish():
		return
	while Router.is_busy() and is_inside_tree():  # instant demo: race over before the fade-in ends
		await get_tree().process_frame
	if Session.is_online():
		Router.go(OnlineRoutes.entry_route())
	elif Router.can_go(&"results"):
		Router.go(&"results")
	else:
		Router.go(&"main_menu")


# --- Build & wiring ------------------------------------------------------------------

func _build() -> void:
	for s: SeatInfo in Session.seats:
		_names.append(s.name)
		_colors.append(Palette.player_color(s.color_index))
	hud = RaceHud.new()
	add_child(hud)
	narrator = Narrator.new(self)
	menus = Menus.new()
	menus.screen = self
	add_child(menus)
	hud.board.set_track(Session.track_model())
	var kinds: Array = []
	for i in Session.seats.size():
		var s: SeatInfo = Session.seats[i]
		hud.board.add_car(i, _colors[i], i + 1)
		kinds.append(&"bot" if s.kind == SeatInfo.Kind.BOT else (&"network" if s.kind == SeatInfo.Kind.REMOTE else &"human"))
	hud.standings.setup(_names, _colors, kinds)
	director = Director.new()
	director.pace = demo.pace
	add_child(director)
	flow = Flow.new()
	flow.screen = self
	add_child(flow)
	beats = RaceBeats.new()
	beats.setup(hud, director, self, _names, _colors)
	director.beats = beats
	plan = PlanController.new(hud)
	resolve = ResolvePanel.new(hud)
	var snap := Session.public_snapshot()
	beats.vm.load_snapshot(snap)
	hud.top_bar.tracker.set_round(beats.vm.round_number, beats.vm.leader_lap(), beats.vm.laps)
	if beats.vm.phase == RacePhase.PLAN:
		hud.top_bar.tracker.set_plan_mode()
	var humans := Session.local_humans()
	if humans.size() == 1:
		flow.cockpit_owner = humans[0]
		hud.cockpit.set_hand_owner(R.hand_owner(name_of(humans[0])), color_of(humans[0]))
	elif humans.size() >= 2:
		hud.cockpit.set_cover(R.HAND_HIDDEN, false)
	hud.board.fit_all()
	flow.start_music()


func _connect() -> void:
	Session.events_published.connect(_on_events)
	director.drained.connect(func() -> void: flow.advance())
	director.busy_changed.connect(_on_busy)
	director.beat_started.connect(_on_beat)
	beats.turn_began.connect(flow.on_turn_began)
	beats.round_began.connect(func(_r: int) -> void: flow.on_round_began())
	plan.submitted.connect(flow.on_planned)
	plan.withdrawn.connect(flow.on_withdrawn)
	hud.cockpit.cover_pressed.connect(flow.reveal_hand)
	hud.top_bar.menu_pressed.connect(menus.open_pause)
	hud.top_bar.help_pressed.connect(menus.open_help)
	hud.top_bar.journal_pressed.connect(hud.journal.toggle)
	hud.top_bar.skip_pressed.connect(director.skip)
	hud.top_bar.speed_changed.connect(func(_s: float) -> void: hud.board.time_scale = director.board_scale())


func _exit_tree() -> void:
	if Session.events_published.is_connected(_on_events):
		Session.events_published.disconnect(_on_events)


func _on_events(events: Array[Dictionary]) -> void:
	director.enqueue(events)


## Busy: the open panels close while beats play, except a plan still being
## built (online, other players' plans arrive meanwhile: closing it would
## reset the choices and reopen it, input_opened("plan") twice).
func _on_busy(busy: bool) -> void:
	flow.mood.on_busy(busy)
	hud.top_bar.set_busy(busy or (Session.bots_pending() and not Session.is_finished()))
	if busy:
		var keep_plan := plan.is_open() and Session.phase() == RacePhase.PLAN \
				and plan.player in Session.waiting_for_local_humans()
		if online != null:
			online.on_busy()
		hud.hints.dismiss()
		if plan.is_open() and not keep_plan:
			plan.close()
		if resolve.current_mode != "":
			resolve.close()
		if not keep_plan:
			narrator.narrate({})


## Every beat: advance the view model, write the journal, refresh standings.
func _on_beat(ev: Dictionary) -> void:
	beats.vm.apply(ev)
	# Skipped beats, and instant ones nobody local watches, never pump the music.
	var ignored := director.is_skipping() or (director.instant() and Session.local_humans().is_empty())
	flow.mood.on_beat(ev, ignored)
	narrator.journal_line(ev)
	refresh_standings()
	var type := str(ev.get("type", ""))
	if type in ["round_started", "plans_revealed", "turn_started"] or (type == "step" and str(ev.get("status", "")) == "active"):
		narrator.narrate(ev)


func names() -> Array[String]:
	return _names


func colors() -> Array[Color]:
	return _colors
