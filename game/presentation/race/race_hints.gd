extends PanelContainer
## First-time contextual hints (Settings.show_hints): a small "Astuce" card
## over the board, shown once per hint key (remembered in user://).

const R := preload("res://ui/text/txt_race.gd")
const PATH := "user://race_hints.cfg"

static var _seen: Dictionary = {}
static var _loaded := false

var _label: Label
var _current := ""


func _init() -> void:
	theme_type_variation = &"Glass"
	custom_minimum_size = Vector2(300, 0)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 6)
	add_child(col)
	var head := HBoxContainer.new()
	head.add_theme_constant_override(&"separation", 6)
	col.add_child(head)
	var icon := TextureRect.new()
	icon.texture = Icons.tex(&"info", 18, Look.INFO)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	head.add_child(icon)
	var title := Label.new()
	title.text = R.HINT_TITLE.to_upper()
	title.theme_type_variation = &"Eyebrow"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(title)
	var close := KitButton.make(R.HINT_OK, KitButton.Variant.GHOST)
	close.pressed.connect(dismiss)
	head.add_child(close)
	_label = Label.new()
	_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_label.custom_minimum_size = Vector2(290, 0)
	_label.add_theme_font_size_override(&"font_size", Look.FS_S)
	col.add_child(_label)
	visible = false


## Shows hint [param key] once if hints are enabled. Returns true if shown.
func offer(key: String) -> bool:
	var text_value := R.hint(key)
	if text_value == "" or not enabled() or is_seen(key):
		return false
	_mark_seen(key)
	_current = key
	_label.text = text_value
	visible = true
	modulate.a = 0.0
	if is_inside_tree():
		create_tween().tween_property(self, ^"modulate:a", 1.0, Look.T_MED)
	return true


func dismiss() -> void:
	visible = false
	_current = ""


func current() -> String:
	return _current


static func is_seen(key: String) -> bool:
	_load()
	return _seen.has(key)


## Forgets every seen hint (tests / settings).
static func reset_seen() -> void:
	_seen.clear()
	_loaded = true
	var cfg := ConfigFile.new()
	cfg.save(PATH)


static func _mark_seen(key: String) -> void:
	_load()
	_seen[key] = true
	var cfg := ConfigFile.new()
	for k: String in _seen.keys():
		cfg.set_value("seen", k, true)
	cfg.save(PATH)


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(PATH) == OK and cfg.has_section("seen"):
		for k in cfg.get_section_keys("seen"):
			_seen[k] = true


func enabled() -> bool:
	var settings := get_node_or_null(^"/root/Settings") if is_inside_tree() else null
	return settings == null or bool(settings.get(&"show_hints"))
