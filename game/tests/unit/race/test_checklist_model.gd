extends GutTest
## React / costs / choice / slipstream checklist built from options().

const ChecklistModel := preload("res://presentation/race/checklist_model.gd")


func _names(id: String) -> String:
	return "Carte " + id


func _react(extra: Dictionary = {}) -> Dictionary:
	var o := {
		"phase": "RESOLVE", "step": "REACT", "sub_step": "", "waiting": true, "active": 0,
		"actions": {
			"cooldown": {"ok": true, "left": 2, "max": 3, "cards": ["h1"]},
			"boost": {"ok": false, "reason": "need_heat", "amount": 1},
			"adrenaline": {"ok": true},
			"end_react": {"ok": true},
			"slipstream": {"ok": false, "reason": "wrong_step"},
		},
		"turn": {"speed": 7, "adrenaline": true, "adrenaline_used": false, "boost_used": false},
		"garage": null,
	}
	o.merge(extra, true)
	return o


func test_modes() -> void:
	assert_eq(ChecklistModel.mode(_react()), "react")
	assert_eq(ChecklistModel.mode(_react({"waiting": false})), "")
	assert_eq(ChecklistModel.mode(_react({"sub_step": "REVEAL_COSTS", "step": "REVEAL"})), "costs")
	assert_eq(ChecklistModel.mode(_react({"sub_step": "REVEAL_CHOICE", "step": "REVEAL"})), "choice")
	assert_eq(ChecklistModel.mode(_react({"step": "SLIPSTREAM"})), "slipstream")
	assert_eq(ChecklistModel.mode(_react({"step": "DISCARD"})), "discard")
	assert_eq(ChecklistModel.mode(_react({"phase": "PLAN"})), "")


func test_react_rows_explain_disabled_actions() -> void:
	var rows := ChecklistModel.rows(_react(), _names)
	var keys: Array = rows.map(func(r: Dictionary) -> String: return r["key"])
	assert_eq(keys, ["cooldown", "boost", "adrenaline"])
	assert_eq(rows[0]["state"], "available")
	assert_eq(rows[0]["cmd"], {"type": "cooldown"})
	assert_string_contains(rows[0]["detail"], "2 sur 3")
	assert_eq(rows[1]["state"], "disabled")
	assert_eq(rows[1]["detail"], Txt.reason("need_heat", {"amount": 1}), "reason text, never the key")
	assert_eq(rows[2]["cmd"], {"type": "adrenaline"})


func test_no_adrenaline_row_for_other_cars_and_done_states() -> void:
	var o := _react()
	o["turn"] = {"speed": 7, "adrenaline": false, "boost_used": true}
	o["actions"]["cooldown"] = {"ok": false, "reason": "no_cooldown", "left": 0, "max": 1}
	var rows := ChecklistModel.rows(o, _names)
	assert_eq(rows.size(), 2)
	assert_eq(rows[0]["state"], "done", "cooldowns used up")
	assert_eq(rows[1]["state"], "done", "boost used")


func test_primary_end_react_carries_reason() -> void:
	var o := _react()
	o["actions"]["end_react"] = {"ok": false, "reason": "mandatory_left", "count": 1}
	var prim := ChecklistModel.primary(o)
	assert_false(prim["ok"])
	assert_eq(prim["text"], Txt.Race.ACTION_END_REACT)
	assert_eq(prim["reason"], Txt.reason("mandatory_left", {"count": 1}))


func test_garage_rows() -> void:
	var o := _react({"garage": {
		"symbols": [
			{"card": "u1", "symbol": 0, "kind": "salvage", "amount": 2, "state": "ready", "on": false, "ok": true},
			{"card": "u2", "symbol": 1, "kind": "refresh", "amount": 1, "state": "ready", "on": true, "ok": true},
			{"card": "u3", "symbol": 0, "kind": "heat", "amount": 1, "state": "used", "on": false, "ok": false, "reason": "symbol_unavailable"},
		],
		"accelerate": [{"card": "u4", "symbol": 0, "kind": "accelerate", "amount": 1, "state": "ready", "on": false, "ok": true}],
		"accelerate_bonus": 3,
		"direct_play": [{"card": "u5", "speeds": [2, 5], "cost": 1, "cost_payable": true, "ok": true}],
		"costs": [], "choices": [],
	}})
	var rows := ChecklistModel.rows(o, _names)
	var by_key := {}
	for r in rows:
		by_key[r["key"]] = r
	assert_true(by_key.has("sym_u1_0"))
	assert_eq(by_key["sym_u1_0"]["pick"], "salvage")
	assert_eq(by_key["sym_u1_0"]["amount"], 2)
	assert_eq(by_key["sym_u2_1"]["cmd"]["args"], {"on": false}, "refresh toggles off")
	assert_false(by_key.has("sym_u3_0"), "passive symbols are not actions")
	assert_eq(by_key["acc_u4_0"]["cmd"], {"type": "use_symbol", "card": "u4", "symbol": 0, "args": {}},
		"Accelerate is a one-shot use_symbol (DESIGN §2.11)")
	assert_eq(by_key["acc_u4_0"]["action"], Txt.Race.accelerate_button(3), "Utiliser (+3)")
	assert_eq(by_key["acc_u4_0"]["state"], "available")
	assert_true(by_key.has("direct_u5_2") and by_key.has("direct_u5_5"), "one row per value")
	assert_eq(by_key["direct_u5_5"]["speed"], 5)


func test_costs_and_choices() -> void:
	var g := {"symbols": [], "accelerate": [], "direct_play": [], "accelerate_bonus": 0,
		"costs": [{"card": "u1", "symbol": 1, "amount": 2, "ok": true, "affordable": true}],
		"choices": [{"card": "u2", "speeds": [1, 4]}]}
	var costs := ChecklistModel.rows(_react({"sub_step": "REVEAL_COSTS", "step": "REVEAL", "garage": g}), _names)
	assert_eq(costs[0]["state"], "required")
	assert_true(costs[0]["mandatory"])
	assert_eq(costs[0]["cmd"], {"type": "pay_cost", "card": "u1", "symbol": 1})
	assert_eq(costs[1]["key"], "cooldown", "cooling down is allowed before paying")
	var choice := ChecklistModel.rows(_react({"sub_step": "REVEAL_CHOICE", "step": "REVEAL", "garage": g}), _names)
	assert_eq(choice.size(), 2)
	assert_eq(choice[1]["cmd"], {"type": "choose_speed", "card": "u2", "speed": 4})
	assert_false(ChecklistModel.primary(_react({"sub_step": "REVEAL_COSTS", "step": "REVEAL", "garage": g}))["ok"])


func test_slipstream_choices() -> void:
	var o := _react({"step": "SLIPSTREAM"})
	o["actions"]["slipstream"] = {"ok": true, "distance": 4, "base_distance": 2, "boost": 2, "boost_choices": [0, 1, 2]}
	var ch := ChecklistModel.slipstream_choices(o)
	assert_eq(ch.size(), 3)
	assert_eq(ch[0]["distance"], 4)
	assert_eq(ch[0]["cmd"], {"type": "slipstream", "use": true, "boost": 2})
	assert_eq(ch[2]["cmd"], {"type": "slipstream", "use": true, "boost": false}, "plain +2 last")
	assert_eq(ch[2]["text"], Txt.Race.slipstream_button(2))
	o["actions"]["slipstream"] = {"ok": false, "reason": "wrong_step"}
	assert_true(ChecklistModel.slipstream_choices(o).is_empty())


func test_accelerate_used_and_refused_rows() -> void:
	var g := {"symbols": [], "direct_play": [], "costs": [], "choices": [], "accelerate_bonus": 0,
		"accelerate": [
			{"card": "u4", "symbol": 0, "kind": "accelerate", "amount": 1, "state": "used", "on": false, "ok": false, "reason": "symbol_used"},
			{"card": "u5", "symbol": 1, "kind": "accelerate", "amount": 1, "state": "ready", "on": false, "ok": false, "reason": "no_plus_used"},
		]}
	var rows := ChecklistModel.rows(_react({"garage": g}), _names)
	var used: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r["key"] == "acc_u4_0")[0]
	var refused: Dictionary = rows.filter(func(r: Dictionary) -> bool: return r["key"] == "acc_u5_1")[0]
	assert_eq(used["state"], "done", "used once: shown done, never a toggle")
	assert_eq(used["detail"], Txt.Race.ACCELERATE_DONE)
	assert_eq(refused["state"], "disabled")
	assert_eq(refused["detail"], Txt.reason("no_plus_used", {}))


func test_cooldown_row_explains_gears_without_cooldown() -> void:
	var o := _react()
	o["turn"] = {"speed": 7, "adrenaline": false, "boost_used": false}
	o["actions"]["cooldown"] = {"ok": false, "reason": "no_cooldown", "left": 0, "max": 0}
	var row: Dictionary = ChecklistModel.rows(o, _names, 3)[0]
	assert_eq(row["state"], "disabled")
	assert_eq(row["detail"], Txt.Race.cooldown_none("3e"))
	assert_false(str(row["detail"]).begins_with("Plus de"), "never 'no more' when none was available")
	o["actions"]["cooldown"] = {"ok": false, "reason": "no_cooldown", "left": 0, "max": 1}
	assert_eq(ChecklistModel.rows(o, _names, 2)[0]["detail"], Txt.Race.COOLDOWN_DONE, "quota used up")
