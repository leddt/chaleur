extends GutTest
## Garage screen: market / roster widgets, and a local pick going through
## Session with the computers pumped by the screen.

const SaveStore := preload("res://session/save_store.gd")
const MockMatch := preload("res://ui/screens/common/mock_match.gd")
const GarageMarket := preload("res://ui/screens/common/garage_market.gd")
const GarageRoster := preload("res://ui/screens/common/garage_roster.gd")

var _store: RefCounted


func before_all() -> void:
	_store = Session.save_store
	Session.save_store = SaveStore.new("user://test_saves/garage_screen.json")


func after_all() -> void:
	Session.abandon()
	Session.save_store = _store


func _cards(n: int) -> Array:
	var out: Array = []
	for i in n:
		var c := CardDb.face("upg_44_wing")
		c["id"] = "g_c%02d" % i
		out.append(c)
	return out


func test_market_take_and_keyboard_selection() -> void:
	var m := GarageMarket.new()
	add_child_autofree(m)
	m.selectable = true
	m.set_cards(_cards(5))
	await wait_physics_frames(2)
	assert_eq(m.free_ids().size(), 5)
	m.move_selection(1)
	assert_eq(m.selected_id, "g_c00")
	m.move_selection(-1)
	assert_eq(m.selected_id, "g_c04", "wraps around")
	var rect := m.take("g_c04", "Léa", Palette.player_color(0))
	assert_gt(rect.size.x, 0.0)
	assert_eq(m.selected_id, "", "taken card is deselected")
	assert_eq(m.free_ids().size(), 4)
	m.select("g_c04")
	assert_eq(m.selected_id, "", "a taken card cannot be selected")


func test_roster_fills_slots_in_order() -> void:
	Session.end_match()
	MockMatch.ensure_draft()
	var r := GarageRoster.new()
	add_child_autofree(r)
	r.setup(Session.seats, [])
	await wait_physics_frames(1)
	var before := r.next_slot_rect(1)
	r.add_pick(1, _cards(1)[0], false)
	await wait_physics_frames(1)
	var after := r.next_slot_rect(1)
	assert_gt(after.position.x, before.position.x, "next slot moves right")
	Session.end_match()


func test_local_pick_goes_through_session() -> void:
	Session.end_match()
	assert_true(MockMatch.ensure_draft(99))
	var screen := (load("res://ui/screens/garage.tscn") as PackedScene).instantiate()
	add_child_autofree(screen)
	await wait_physics_frames(2)
	assert_not_null(screen.get(&"intro"), "intro shown on a fresh draft")
	screen.get(&"intro").close()
	var waited := 0.0
	while not screen.call(&"_human_picking") and waited < 25.0:
		await wait_seconds(0.2)
		waited += 0.2
	assert_true(screen.call(&"_human_picking"), "Léa gets to pick after the computers ahead of her")
	var market = screen.get(&"draft").market
	var before := (Session.public_snapshot()["garage"]["drafted"][0] as Array).size()
	screen.call(&"pick", str(market.free_ids()[0]))
	assert_eq((Session.public_snapshot()["garage"]["drafted"][0] as Array).size(), before + 1)
	Session.end_match()
