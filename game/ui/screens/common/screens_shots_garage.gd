extends RefCounted
## Garage part of the screenshot driver (see screens_shots.gd): intro, the
## local human choosing, a pick in flight, mid-draft, then the review.

const MockMatch := preload("res://ui/screens/common/mock_match.gd")


static func run(driver: Node) -> void:
	Session.end_match()
	MockMatch.ensure_draft()
	await driver.call(&"open", &"garage", 1.2, {"mock": true})
	await driver.call(&"shot", "08_garage_intro")
	var screen := driver.get_tree().current_scene
	if screen.get(&"intro") != null:
		screen.get(&"intro").close()
	if not await _until(driver, func() -> bool: return screen.call(&"_human_picking")):
		push_error("screens_shots: the human never got to pick")
		return
	var market = screen.get(&"draft").market
	market.select(market.free_ids()[mini(1, market.free_ids().size() - 1)])
	await driver.call(&"wait", 0.4)
	await driver.call(&"shot", "09_garage_pick")
	screen.call(&"pick", screen.draft.market.selected_id)
	await driver.call(&"wait", 0.3)
	await driver.call(&"shot", "10_garage_flight")
	var mid_done := false
	while Session.phase() == RacePhase.DRAFT:
		if screen.call(&"_human_picking"):
			if not mid_done and int(Session.public_snapshot()["garage"]["round"]) == 2:
				await driver.call(&"wait", 0.2)
				await driver.call(&"shot", "11_garage_round2")
				mid_done = true
			var ids: Array = market.free_ids()
			screen.call(&"pick", str(ids[0]))
		await driver.call(&"wait", 0.2)
	await _until(driver, func() -> bool: return screen.get(&"review").visible)
	await driver.call(&"wait", 1.6)
	await driver.call(&"shot", "12_garage_review")


static func _until(driver: Node, cond: Callable, timeout: float = 30.0) -> bool:
	var t := 0.0
	while t < timeout:
		if cond.call():
			return true
		await driver.call(&"wait", 0.1)
		t += 0.1
	return false
