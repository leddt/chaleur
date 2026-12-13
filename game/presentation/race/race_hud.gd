extends Control
## Builds the race screen layout @1280×720 (DESIGN §5.4) and holds the widget
## references: board (full screen, HUD insets), top bar, standings, cockpit,
## action panel, "Cartes jouées" strip, forecast, captions, hints, journal,
## an fx layer for flying cards and an overlay layer for the handoff screen.

const TopBar := preload("res://presentation/race/top_bar.gd")
const Standings := preload("res://presentation/race/standings.gd")
const Cockpit := preload("res://presentation/race/cockpit.gd")
const ActionPanel := preload("res://presentation/race/action_panel.gd")
const PlayedStrip := preload("res://presentation/race/played_strip.gd")
const CaptionFeed := preload("res://presentation/race/caption_feed.gd")
const JournalDrawer := preload("res://presentation/race/journal_drawer.gd")
const ForecastPanel := preload("res://presentation/race/forecast_panel.gd")
const RaceHints := preload("res://presentation/race/race_hints.gd")
const R := preload("res://ui/text/txt_race.gd")

const LEFT := 246.0
const MARGIN := 8.0

var board: BoardView
var top_bar: TopBar
var standings: Standings
var cockpit: Cockpit
var action: ActionPanel
var strip: PlayedStrip
var captions: CaptionFeed
var journal: JournalDrawer
var forecast: ForecastPanel
var hints: RaceHints
var recenter_button: KitButton
var fx_layer: Control
var overlay: Control
var _insets := Vector4.ZERO


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(KitBackdrop.new())
	board = BoardView.new()
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(board)
	board.set_insets(LEFT, TopBar.HEIGHT, 0.0, Cockpit.HEIGHT)
	standings = Standings.new()
	_place(standings, Control.PRESET_LEFT_WIDE, Vector4(MARGIN, TopBar.HEIGHT + MARGIN, MARGIN + Standings.WIDTH, -Cockpit.HEIGHT - MARGIN))
	strip = PlayedStrip.new()
	add_child(strip)
	strip.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	strip.grow_vertical = Control.GROW_DIRECTION_BEGIN
	strip.offset_left = LEFT + 4.0
	strip.offset_bottom = -Cockpit.HEIGHT - MARGIN
	strip.offset_top = strip.offset_bottom - 10.0
	captions = CaptionFeed.new()
	_place(captions, Control.PRESET_TOP_WIDE, Vector4(LEFT, TopBar.HEIGHT + MARGIN, 0.0, TopBar.HEIGHT + 140.0))
	hints = RaceHints.new()
	add_child(hints)
	hints.position = Vector2(LEFT + 4.0, TopBar.HEIGHT + MARGIN)
	recenter_button = KitButton.make(R.RECENTER, KitButton.Variant.SECONDARY, &"car", "C")
	recenter_button.visible = false
	add_child(recenter_button)
	recenter_button.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	recenter_button.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	recenter_button.offset_right = -MARGIN - 2.0
	recenter_button.offset_top = TopBar.HEIGHT + MARGIN
	forecast = ForecastPanel.new()
	add_child(forecast)
	forecast.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	forecast.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	forecast.offset_right = -MARGIN
	forecast.offset_top = TopBar.HEIGHT + MARGIN + 44.0
	cockpit = Cockpit.new()
	_place(cockpit, Control.PRESET_BOTTOM_WIDE, Vector4(0.0, -Cockpit.HEIGHT, 0.0, 0.0))
	cockpit.grow_vertical = Control.GROW_DIRECTION_BEGIN
	top_bar = TopBar.new()
	_place(top_bar, Control.PRESET_TOP_WIDE, Vector4(0.0, 0.0, 0.0, TopBar.HEIGHT))
	action = ActionPanel.new()
	add_child(action)
	action.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	action.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	action.grow_vertical = Control.GROW_DIRECTION_BEGIN
	action.offset_right = -MARGIN
	action.offset_bottom = -MARGIN
	action.offset_left = -MARGIN - ActionPanel.WIDTH
	action.offset_top = -MARGIN - ActionPanel.MIN_HEIGHT
	journal = JournalDrawer.new()
	_place(journal, Control.PRESET_RIGHT_WIDE, Vector4(-JournalDrawer.WIDTH - MARGIN, TopBar.HEIGHT + MARGIN, -MARGIN, -Cockpit.HEIGHT - MARGIN))
	fx_layer = Control.new()
	fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(fx_layer)
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	board.view_changed.connect(func(user: bool) -> void: recenter_button.visible = user)
	action.resized.connect(update_insets)
	forecast.visibility_changed.connect(update_insets)
	forecast.resized.connect(update_insets)
	strip.visibility_changed.connect(update_insets)
	strip.resized.connect(update_insets)
	resized.connect(update_insets)
	recenter_button.pressed.connect(board.recenter)


## Board free area: the HUD frame, plus the action panel when it rises above
## the cockpit (as a bottom or a right inset, whichever leaves more board),
## and the forecast box and the "Cartes jouées" strip while they show.
func update_insets() -> void:
	var cockpit_top := size.y - Cockpit.HEIGHT
	var panel := action.get_rect()
	var insets := Vector4(LEFT, TopBar.HEIGHT, 0.0, Cockpit.HEIGHT)
	if size.x > 0.0 and panel.position.y < cockpit_top - 4.0:
		var bottom_area := (size.x - LEFT) * maxf(panel.position.y - TopBar.HEIGHT, 0.0)
		var right_area := maxf(panel.position.x - LEFT, 0.0) * (cockpit_top - TopBar.HEIGHT)
		if bottom_area >= right_area:
			insets.w = size.y - panel.position.y
		else:
			insets.z = size.x - panel.position.x
	# The forecast box never hides the corners it talks about: the camera
	# frames the board left of it.
	if forecast.visible and size.x > 0.0:
		insets.z = maxf(insets.z, size.x - forecast.get_rect().position.x + MARGIN)
	# Nor does the "Cartes jouées" strip hide the car or the corner it crosses.
	if strip.visible and size.y > 0.0:
		insets.w = maxf(insets.w, size.y - strip.get_rect().position.y + MARGIN)
	if insets != _insets:
		_insets = insets
		board.set_insets(insets.x, insets.y, insets.z, insets.w)


func _place(control: Control, preset: Control.LayoutPreset, offsets: Vector4) -> void:
	add_child(control)
	control.set_anchors_preset(preset)
	control.offset_left = offsets.x
	control.offset_top = offsets.y
	control.offset_right = offsets.z
	control.offset_bottom = offsets.w
