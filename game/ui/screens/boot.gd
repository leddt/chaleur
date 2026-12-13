extends Control
## First scene: reads the command-line user args (session/README.md "Command
## line"), starts a demo race / resume / direct screen / QA scenario
## (boot_scenario.gd) if asked, else opens the main menu. Shows the title while routing.

const LaunchArgs := preload("res://session/launch_args.gd")
const BootScenario := preload("res://ui/screens/boot_scenario.gd")
const DEFAULT_TRACK := "limoilou"


func _ready() -> void:
	_build()
	var opts := LaunchArgs.parse(OS.get_cmdline_user_args())
	for err: String in opts["errors"]:
		push_warning("Boot: " + err)
	_route.call_deferred(opts)


func _route(opts: Dictionary) -> void:
	var flags := {"shots_dir": str(opts["shots_dir"]), "fast": bool(opts["fast"]), "demo_humans": int(opts.get("demo_humans", 0))}
	match str(opts["mode"]):
		"scenario_list":
			BootScenario.print_list()
			get_tree().quit(0)
			return
		"scenario":
			var driver := BootScenario.new()
			driver.name = "BootScenario"
			driver.shots_dir = str(opts["shots_dir"])
			driver.hold = bool(opts["hold"])
			driver.hints = bool(opts["hints"])
			get_tree().root.add_child(driver)
			driver.run(opts["scenarios"])
			return
		"demo":
			if _start_demo(opts):
				flags["demo"] = true
				Session.launch_options = flags
				if await Router.go(Session.entry_route(), flags):
					return
		"resume":
			Session.launch_options = flags
			if Session.resume():
				if await Router.go(Session.entry_route(), flags):
					return
			else:
				push_warning("Boot: resume failed (%s)" % Session.last_error)
		"scene":
			flags["mock"] = true
			Session.launch_options = flags
			if await Router.go(opts["scene"], flags):
				return
	if await Router.go(&"main_menu"):
		return
	if str(opts["mode"]) != "menu":
		push_error("Boot: no screen could be opened, quitting")
		get_tree().quit(1)


func _start_demo(opts: Dictionary) -> bool:
	var track_id := str(opts["track"])
	if track_id == "":
		track_id = DEFAULT_TRACK
	var seats: Array[SeatInfo] = []
	var levels := [SeatInfo.BALANCED, SeatInfo.AGGRESSIVE, SeatInfo.PRUDENT]
	for i in int(opts["bots"]):
		seats.append(SeatInfo.bot(Txt.UI.default_name(i), i, levels[i % levels.size()]))
	var seed_value: int = opts["seed"] if int(opts["seed"]) >= 0 else randi() % 100000
	var config := RaceConfig.make([], int(opts["laps"]), seed_value)
	config.garage = LaunchArgs.garage_options(str(opts["garage"]))
	# Demos never touch the player's saved race (persist = false).
	if not Session.start_local(config, track_id, seats, false):
		push_error("Boot: demo race refused (%s)" % Session.last_error)
		return false
	print("Boot: demo race seed=%d track=%s bots=%d garage=%s" % [seed_value, track_id, seats.size(), opts["garage"]])
	return true


func _build() -> void:
	add_child(KitBackdrop.new())
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	box.grow_vertical = Control.GROW_DIRECTION_BOTH
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 14)
	add_child(box)
	var title := Label.new()
	title.text = Txt.UI.APP_TITLE
	title.theme_type_variation = &"Title"
	title.add_theme_font_size_override(&"font_size", Look.FS_HUGE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	var kerb := KitKerb.new()
	kerb.custom_minimum_size = Vector2(320, 10)
	kerb.scroll_speed = 40.0
	box.add_child(kerb)
	var loading := Label.new()
	loading.text = Txt.UI.LOADING
	loading.theme_type_variation = &"Eyebrow"
	loading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(loading)
