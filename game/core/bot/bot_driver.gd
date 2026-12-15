class_name BotDriver
extends RefCounted
## Computer driver (DESIGN §3.8). Decides one command at a time for a player
## using only what that player may know: `options()`, `preview_move()` and its
## own redacted snapshot. Deterministic: same state, same command.
##
## Levels: `PRUDENT` keeps Heat in reserve and never risks a spin-out,
## `BALANCED` spends Heat at corners and Boosts on straights, `AGGRESSIVE`
## runs corners at the limit and accepts a small spin-out risk.

const BotView := preload("res://core/bot/bot_view.gd")
const BotProfile := preload("res://core/bot/bot_profile.gd")
const BotPlan := preload("res://core/bot/bot_plan.gd")
const BotReact := preload("res://core/bot/bot_react.gd")
const BotDiscard := preload("res://core/bot/bot_discard.gd")
const BotCards := preload("res://core/bot/bot_cards.gd")

const PRUDENT := 0
const BALANCED := 1
const AGGRESSIVE := 2


## Command for `player` at difficulty `level` (0..2), or `{}` when the race
## is not waiting on that player.
static func decide(engine: RaceEngine, player: int, level: int = BALANCED) -> Dictionary:
	var view := BotView.new(engine, player, BotProfile.new(level))
	if not view.options["waiting"]:
		return {}
	match str(view.options["phase"]):
		RacePhase.DRAFT:
			var market: Array = view.options["garage"]["draft"]["market"]
			return {"type": "draft_pick", "card": BotCards.best_pick(market, view.profile.heat_value)}
		RacePhase.GARAGE_REVIEW:
			return {"type": "garage_ready"}
		RacePhase.PLAN:
			return BotPlan.decide(view)
	match str(view.options["sub_step"]):
		RaceStep.REVEAL_COSTS:
			return BotReact.settle_costs(view)
		RaceStep.REVEAL_CHOICE:
			return BotReact.choose_speed(view)
	match str(view.options["step"]):
		RaceStep.REACT:
			return BotReact.react(view)
		RaceStep.SLIPSTREAM:
			return BotReact.slipstream(view)
		RaceStep.DISCARD:
			return BotDiscard.decide(view)
	return {}
