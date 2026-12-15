extends "res://ui/screens/common/screen_base.gd"
## Results (DESIGN §7): animated podium, places 4+, per-driver statistics,
## Rejouer (same setup, new seed) / Nouvelle course / Menu principal.
## Without a finished match (`--scene=results`), a headless bot race is run.

const MockMatch := preload("res://ui/screens/common/mock_match.gd")
const Podium := preload("res://ui/screens/common/podium.gd")
const StatsTable := preload("res://ui/screens/common/stats_table.gd")

var podium: Podium
var stats_table: StatsTable
var ranking: Array[int] = []
var replay_button: KitButton
var _others: VBoxContainer


func _build() -> void:
	music_context = &"podium"
	if not Session.is_finished():
		MockMatch.ensure_finished()
	music_song = ScreenMusic.race_song()  # after the mock match: its track's song
	ranking = _final_ranking()
	var cfg := Session.config()
	var laps := cfg.laps if cfg != null else 1
	var shown := Session.track_name() if Session.track_name() != "" else Ui.track_name(Session.track_id)
	set_header(Txt.UI.RESULTS_TITLE, Txt.UI.results_eyebrow(shown, laps))
	back_button.text = Txt.UI.RESULTS_MENU
	var col := Ui.vbox(16)
	body.add_child(col)
	var row := Ui.hbox(22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(row)
	row.add_child(_podium_panel())
	stats_table = StatsTable.new()
	stats_table.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats_table.setup(ranking, Session.stats())
	row.add_child(stats_table)
	col.add_child(_actions())


func _entered() -> void:
	replay_button.grab_focus()
	_celebrate()


func _celebrate() -> void:
	# One celebration sound: the music's victory stinger, or the podium
	# fanfare when no song is playing (never both on top of each other).
	var music := get_node_or_null(^"/root/Music")
	var stinger := music != null and bool(music.call(&"play_stinger", &"victory"))
	var sfx := get_node_or_null(^"/root/Sfx")
	if sfx != null and not stinger:
		sfx.call(&"play", &"podium")
	await get_tree().process_frame
	await podium.play()
	for i in _others.get_child_count():
		var c := _others.get_child(i) as Control
		create_tween().tween_property(c, ^"modulate:a", 1.0, Look.motion(Look.T_MED)).set_delay(Look.motion(0.08 * i))


func _exit_tree() -> void:
	var sfx := get_node_or_null(^"/root/Sfx")
	if sfx != null:
		sfx.call(&"stop", &"podium", 0.6)


func _final_ranking() -> Array[int]:
	var r := Session.ranking()
	if not r.is_empty():
		return r
	var out: Array[int] = []
	for p in Session.seats.size():
		out.append(p)
	return out


func _podium_panel() -> Control:
	var panel := Ui.panel(&"", 18)
	panel.custom_minimum_size = Vector2(520, 0)
	var col := Ui.vbox(12)
	panel.add_child(col)
	var winner := Session.seat(ranking[0]) if not ranking.is_empty() else null
	var head := Ui.hbox(10)
	head.add_child(Ui.icon(&"trophy", 28, Look.MUSTARD))
	var titles := Ui.vbox(0)
	titles.add_child(Ui.label(Txt.UI.RESULTS_WINNER.to_upper(), &"Eyebrow"))
	titles.add_child(Ui.label(Txt.UI.results_winner(winner.name if winner != null else ""), &"Title", Look.FS_XL))
	head.add_child(titles)
	col.add_child(head)
	podium = Podium.new()
	podium.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var entries: Array[Dictionary] = []
	for i in mini(3, ranking.size()):
		var s := Session.seat(ranking[i])
		entries.append({"name": s.name, "color": Palette.player_color(s.color_index), "rank": i + 1})
	podium.setup(entries)
	col.add_child(podium)
	_others = Ui.vbox(4)
	for i in range(3, ranking.size()):
		_others.add_child(_place_row(i + 1, Session.seat(ranking[i])))
	col.add_child(_others)
	return panel


func _place_row(rank: int, s: SeatInfo) -> Control:
	var row := Ui.hbox(10)
	row.modulate.a = 0.0
	var r := Ui.label(Txt.UI.rank_label(rank), &"Heading", Look.FS_M, Look.TEXT_MUTED)
	r.custom_minimum_size = Vector2(44, 0)
	row.add_child(r)
	var bar := ColorRect.new()
	bar.color = Palette.player_color(s.color_index)
	bar.custom_minimum_size = Vector2(6, 24)
	row.add_child(bar)
	row.add_child(Ui.label(s.name, &"", Look.FS_M))
	return row


func _actions() -> Control:
	var bar := Ui.hbox(12)
	bar.alignment = BoxContainer.ALIGNMENT_END
	var hint := Ui.label(Txt.UI.RESULTS_REPLAY_HINT, &"Muted", Look.FS_S)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	bar.add_child(hint)
	var fresh := KitButton.make(Txt.UI.RESULTS_NEW, KitButton.Variant.SECONDARY, &"settings", "N")
	fresh.pressed.connect(new_race)
	bar.add_child(fresh)
	replay_button = KitButton.make(Txt.UI.RESULTS_REPLAY, KitButton.Variant.PRIMARY, &"refresh", "R")
	replay_button.custom_minimum_size = Vector2(200, 50)
	replay_button.pressed.connect(replay)
	bar.add_child(replay_button)
	return bar


## Same drivers and track, new seed.
func replay() -> void:
	if Router.is_busy():
		return
	if Session.restart():
		Router.go(Session.entry_route(), _carry_flags())
	else:
		KitToast.show_on(self, Txt.reason(Session.last_error), &"danger")


func new_race() -> void:
	if Router.is_busy():
		return
	Session.end_match()
	Router.go(&"setup")


func _go_back() -> void:
	if Router.is_busy():
		return
	Session.end_match()
	Router.go(&"main_menu")


func _carry_flags() -> Dictionary:
	var out := Session.launch_options.duplicate()
	out.erase("shots_dir")
	return out
