extends SceneTree
## Trailer helper (debug only, not a shot): searches deterministic races where
## Léa (seat 0, the human, played by BotDriver BALANCED like every scenario)
## WINS in a photo finish: another car crosses the line in the same round,
## Léa ends at most MAX_GAP spaces ahead of it. Prints one JSON line per hit
## with what S20 / S21 need (command index of the last plan of the finish
## round, who moves when, positions). Every move is a real BotDriver command.
##
##   tools/godot.sh --headless -s res://trailer/tools/finish_search.gd -- \
##       --tracks=orsainville,limoilou --counts=4,5,6 --seeds=1-200 --laps=1

const Scenario := preload("res://session/scenarios/scenario.gd")
const Runner := preload("res://session/scenarios/scenario_runner.gd")
const MAX_GAP := 1


func _initialize() -> void:
	var opt := {"tracks": "orsainville,limoilou", "counts": "4,5,6", "seeds": "1-100", "laps": "1"}
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		if kv.size() == 2:
			opt[kv[0]] = kv[1]
	var se: PackedStringArray = str(opt["seeds"]).split("-")
	var hits := 0
	for track in str(opt["tracks"]).split(","):
		for count in str(opt["counts"]).split(","):
			for seed_value in range(int(se[0]), int(se[-1]) + 1):
				var hit := _try(track, int(count), seed_value, int(opt["laps"]))
				if not hit.is_empty():
					hits += 1
					print("HIT ", JSON.stringify(hit))
	print("SEARCH done, %d hits" % hits)
	quit(0)


func _try(track: String, count: int, seed_value: int, laps: int) -> Dictionary:
	var s := Scenario.new()
	s.setup("search", "finish search", track, seed_value, laps)
	s.with_seats(1, count)
	s.max_commands = 2000
	var r := Runner.new()
	if not r._start(s):
		return {}
	# Play until the first round in which someone finishes is over.
	var plans_of_round := {}  # round -> index of its last PLAN command
	var round_start := {}     # round -> positions at its first command
	var first_finish_round := 0
	while r.engine.state.phase != RacePhase.FINISHED and r.commands.size() < s.max_commands:
		var st := r.engine.state
		if first_finish_round > 0 and st.round_number > first_finish_round:
			break
		var pending := r.engine.pending_players()
		if pending.is_empty():
			return {}
		if not round_start.has(st.round_number):
			round_start[st.round_number] = _positions(st)
		if st.phase == RacePhase.PLAN:
			plans_of_round[st.round_number] = r.commands.size()
		if not r._play(pending[0], r._decide(pending[0])):
			return {}
		if first_finish_round == 0:
			for p in r.engine.state.players:
				if p.finished:
					first_finish_round = p.finish_round
	var st2 := r.engine.state
	var lea := st2.player(0)
	if lea.rank != 1:
		return {}
	var second: PlayerState = null
	for p in st2.players:
		if p.rank == 2 and p.finish_round == lea.finish_round:
			second = p
	if second == null or lea.progress - second.progress > MAX_GAP:
		return {}
	var fr := lea.finish_round
	return {"track": track, "count": count, "seed": seed_value, "laps": laps, "round": fr,
		"last_plan_cmd": int(plans_of_round.get(fr, -1)), "second": second.id,
		"gap": lea.progress - second.progress, "end": _positions(st2),
		"start": round_start.get(fr, {}), "hall": st2.hall_of_fame}


func _positions(st: RaceState) -> Dictionary:
	var out := {}
	for p in st.players:
		out[str(p.id)] = [p.progress, p.spot, p.rank]
	return out
