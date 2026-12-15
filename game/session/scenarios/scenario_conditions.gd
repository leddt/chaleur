extends RefCounted
## Target conditions of the scenarios: each helper returns a
## func(run: ScenarioRunner) -> bool (scenario_runner.gd). Stateless.

const Runner := preload("res://session/scenarios/scenario_runner.gd")


## PLAN phase, round >= [param min_round], [param p] still has to plan.
static func plans(p: int, min_round: int = 1) -> Callable:
	return func(run: Runner) -> bool:
		var s := run.engine.state
		return s.phase == RacePhase.PLAN and s.round_number >= min_round and p in run.engine.pending_players()


## Every player of [param ps] still has to plan (hot-seat), round >= [param min_round].
static func all_plan(ps: Array[int], min_round: int = 1) -> Callable:
	return func(run: Runner) -> bool:
		var s := run.engine.state
		if s.phase != RacePhase.PLAN or s.round_number < min_round:
			return false
		var pending := run.engine.pending_players()
		return ps.all(func(p: int) -> bool: return p in pending)


## RESOLVE, [param p]'s turn, waiting on them at [param step], round >= [param min_round].
static func at_step(p: int, step: String, min_round: int = 1) -> Callable:
	return func(run: Runner) -> bool:
		var s := run.engine.state
		return s.phase == RacePhase.RESOLVE and s.round_number >= min_round and s.active() == p \
				and s.step == step and s.sub_step == "" and p in run.engine.pending_players()


## Garage draft: [param p] must pick, draft round >= [param min_round].
static func drafting(p: int, min_round: int = 1) -> Callable:
	return func(run: Runner) -> bool:
		var s := run.engine.state
		if s.phase != RacePhase.DRAFT or not p in run.engine.pending_players():
			return false
		var garage: Variant = run.engine.options(p).get("garage")
		return garage is Dictionary and int(garage["draft"]["round"]) >= min_round


## The last command produced an event of [param type] for [param p]
## (-1 = anyone) for which [param pred] (func(ev) -> bool, optional) holds.
static func just(type: String, p: int = -1, pred: Callable = Callable()) -> Callable:
	return func(run: Runner) -> bool:
		for ev in run.last:
			if str(ev.get("type", "")) == type and (p < 0 or int(ev.get("p", -1)) == p) \
					and (not pred.is_valid() or bool(pred.call(ev))):
				return true
		return false


## The leading car is on the last lap and [param p] has to plan.
static func final_lap(p: int) -> Callable:
	var planning := plans(p)
	return func(run: Runner) -> bool:
		if not planning.call(run):
			return false
		var s := run.engine.state
		var best := -999
		for ps in s.players:
			best = maxi(best, ps.progress)
		return s.track.lap_of(best) >= s.track.laps


static func round_at_least(r: int) -> Callable:
	return func(run: Runner) -> bool: return run.engine.state.round_number >= r


static func finished() -> Callable:
	return func(run: Runner) -> bool: return run.engine.state.phase == RacePhase.FINISHED


## Both conditions hold.
static func both(a: Callable, b: Callable) -> Callable:
	return func(run: Runner) -> bool: return bool(a.call(run)) and bool(b.call(run))


## Never holds (tests of the failure path).
static func never() -> Callable:
	return func(_run: Runner) -> bool: return false
