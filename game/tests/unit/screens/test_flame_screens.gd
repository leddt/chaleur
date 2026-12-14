extends GutTest
## Tagline and burning text on the main menu and the podium.

const SaveStore := preload("res://session/save_store.gd")
const Podium := preload("res://ui/screens/common/podium.gd")

var _store: RefCounted


func before_all() -> void:
	_store = Session.save_store
	Session.save_store = SaveStore.new("user://test_saves/flame_screens.json")
	Session.save_store.delete()


func after_all() -> void:
	Session.save_store = _store


func test_tagline_text() -> void:
	assert_eq(Txt.UI.APP_TAGLINE, "Pédale su'l'coin d'la yeule")


func test_main_menu_shows_tagline_and_burning_title() -> void:
	var screen := (load("res://ui/screens/main_menu.tscn") as PackedScene).instantiate() as Control
	add_child_autofree(screen)
	await wait_physics_frames(2)
	var tagline: KitChromeText = screen.get(&"tagline")
	assert_eq(tagline.text, Txt.UI.APP_TAGLINE)
	var span := (tagline.get_parent() as Control).size.x
	assert_true(tagline.text_size().x <= span + 0.5 and tagline.text_size().x >= span - 12.0,
		"tagline spans the logo column (%s of %s)" % [tagline.text_size().x, span])
	assert_eq(tagline.font, Look.FONT_DISPLAY)
	var title: KitFlameText = screen.get(&"title")
	assert_eq(title.text, Txt.UI.APP_TITLE)
	assert_eq(title.material_flame.get_shader_parameter(&"burn_glyph"), 1.0)
	assert_false(title.clip_contents)
	var m := title.overdraw()
	assert_gt(title.get_global_rect().position.y - m.y, -0.5, "flames stay on screen")


func test_podium_winner_burns_and_others_do_not() -> void:
	var podium: Podium = add_child_autofree(Podium.new())
	var entries: Array[Dictionary] = [
		{"name": "Maximilien-Alexandre", "color": Palette.player_color(0), "rank": 1},
		{"name": "Zoé", "color": Palette.player_color(1), "rank": 2},
		{"name": "Inès", "color": Palette.player_color(2), "rank": 3}]
	podium.setup(entries)
	var flame := podium.winner_flame()
	assert_not_null(flame)
	assert_eq(flame.text, "Maximilien-Alexandre")
	assert_lte(flame.text_size().x, Podium.WINNER_MAX_W, "long names shrink to fit")
	assert_eq(podium.find_children("*", "KitFlameText", true, false).size(), 1, "only the winner")
