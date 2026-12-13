# `core/` — rules engine

Pure, deterministic rules engine for Heat: core game and Garage module
(advanced booklet: draft + upgrade symbols). No Node, no scene tree, no disk I/O, no dependency on
other folders. Everything crossing the boundary is a JSON-safe `Dictionary`
(commands, events, snapshots, options).

Binding contracts live in `docs/DESIGN.md` §2–§3; this file documents the exact
shapes implemented here.

## Layout

| Path | Role |
|---|---|
| `race_engine.gd` ★`RaceEngine` | Facade, the only entry point |
| `cmd_result.gd` ★`CmdResult` | `ok`, `reason`, `reason_args`, `events` |
| `race_config.gd` ★`RaceConfig` | players / laps / seed / garage options |
| `race_track.gd` ★`RaceTrack`, `corner_def.gd` ★`CornerDef` | rules view of a track |
| `card_kind.gd`, `symbol_kind.gd`, `race_phase.gd`, `race_step.gd` | string constants (`CardKind`, `SymbolKind`, `RacePhase`, `RaceStep`) |
| `cards/card_db.gd` ★`CardDb`, `cards/card_def.gd` `CardDef` | card catalog (basic, starters, 48 Garage designs) |
| `cards/garage_designs.gd` | Garage design table + Regular/Advanced manifests (data) |
| `state/` `RaceState`, `PlayerState`, `TurnState`, `piles.gd` | mutable state, deck/discard/engine operations |
| `setup/race_setup.gd` | decks, Engines, Stress reserve, random grid, first draw |
| `plan/plan_rules.gd`, `plan/plan_cmds.gd` | steps 1–2 (gear + cards), plan reveal |
| `resolve/turn_flow.gd` | step machine of the RESOLVE phase |
| `resolve/round_flow.gd` | round start (order, Adrenaline), ranking, race end |
| `resolve/*_step.gd`, `resolve/react_cmds.gd` | one file per step (3–9) |
| `resolve/movement.gd` | landing spot, blocking, corner-line bookkeeping |
| `resolve/turn_gate.gd`, `resolve/flow_directive.gd` | command preconditions, flow directives |
| `resolve/speed.gd` | card Speed values (printed / chosen), `speed_total` event |
| `garage/garage_state.gd` `GarageState`, `garage/draft.gd` | Garage draft / review / quick start |
| `garage/symbol_book.gd`, `garage/symbol_state.gd` | upgrade symbol entries of the turn and their lifecycle |
| `garage/upgrade_effects.gd` | what each symbol does (shared by reveal and Direct Play) |
| `garage/reveal_garage.gd` | Garage stages of step 3 ("+", costs, Scrap/ASL, speed choice) |
| `garage/garage_cmds.gd`, `garage/direct_play.gd`, `garage/garage_react.gd` | Garage commands and React checklist |
| `commands.gd` | command dispatch (validate / apply) |
| `view/options_builder.gd`, `view/garage_options.gd`, `view/move_preview.gd`, `view/snapshot_codec.gd`, `view/redaction.gd` | read-only views |
| `bot/bot_driver.gd` ★`BotDriver` | computer driver (see "Bots") |
| `bot/bot_view.gd`, `bot/bot_eval.gd`, `bot/bot_profile.gd` | what a bot may know, outcome scoring, per-level tuning |
| `bot/bot_plan.gd`, `bot/bot_react.gd`, `bot/bot_discard.gd`, `bot/bot_cards.gd` | plan, RESOLVE decisions, discard, card worth (draft / Salvage) |

Only the ★ types and the constant classes carry a `class_name`; internal
modules are `preload`ed.

## API

```gdscript
static func create(config: RaceConfig, track: RaceTrack) -> RaceEngine   # null if config_error() != ""
static func config_error(config: RaceConfig, track: RaceTrack) -> String # "", "player_count", "track", "garage_pool"
func setup_events() -> Array[Dictionary]       # events emitted by create() (omniscient)
func submit(player: int, cmd: Dictionary) -> CmdResult   # mutates, returns omniscient events
func check(player: int, cmd: Dictionary) -> CmdResult    # same verdict, no mutation, no events
func options(player: int) -> Dictionary
func pending_players() -> Array[int]
func snapshot(viewer: int) -> Dictionary       # viewer RaceEngine.OMNISCIENT (-1) = everything
static func from_snapshot(d: Dictionary) -> RaceEngine   # omniscient only, JSON round-trip safe
static func redact(events: Array[Dictionary], viewer: int) -> Array[Dictionary]
func preview_move(player: int, extra_speed: int, as_slipstream := false) -> Dictionary
var state: RaceState                           # read-only for callers
```

`RaceConfig.make(names, laps, seed)` is a convenience constructor. `laps = 0`
uses the track's `laps`. `players[i].handicap` (0..2) removes Heat from that
player's Engine. When `garage.enabled`, the Starting upgrades are left out of
the decks and `create` opens the draft (see "Garage module"). A draft with
neither `regular` nor `advanced` is refused (`garage_pool`); the quick start
always deals Regular cards, so it ignores the pool flags.

`RaceTrack.simple(space_count, [[corner_id, limit], …], laps)` builds a test
track (2 spots per space, corners numbered by line position).

### Progress and positions

`progress` is an absolute space counter. The grid is at −1, −2, … (2 cars per
row, `grid_position(i)`, pole = `{-1, spot 0}`). The start/finish line lies
between `k·space_count − 1` and `k·space_count`. A car has finished when
`progress ≥ finish_progress() = laps · space_count`. `space_of(progress)` is
the physical space and `lap_of(progress)` is the 1-based lap. A Corner Line
with id `c` lies between space `c` and `c + 1`. A crossing is recorded at the
progress `k` of the space before the line (`corner_between(from, to)`).
Spot 0 is on the Race Line. Positions are `{"progress": int, "spot": int}`.

## Phases and steps

`phase`: (`DRAFT` → `GARAGE_REVIEW`, Garage only) → `PLAN` → `RESOLVE` → `PLAN` …
→ `FINISHED`.

- **DRAFT**: 3 rounds. Each round opens a face-up market of `players + 3`
  cards; players pick one at a time (round 1 and 3: back to front on the grid,
  round 2: front to back). Leftovers are discarded. **GARAGE_REVIEW**: every
  player sends `garage_ready`; the last one shuffles each player's 3 upgrades
  into their deck, deals 7 and starts round 1. **Quick start**: 3 random
  Regular cards each, no DRAFT nor GARAGE_REVIEW (race starts at once).

- **PLAN**: every racing player submits a secret `plan` (gear + cards). They can
  `unplan` until the last plan arrives. The last plan triggers `plans_revealed`,
  shift Heat, the cards going face down to the play area, and RESOLVE.
- **RESOLVE**: players take turns in the order frozen at round start
  (progress desc, then Race-Line spot, then id). Each turn runs
  `RaceStep.ORDER = REVEAL, ADRENALINE, REACT, SLIPSTREAM, CORNER, DISCARD,
  REPLENISH`. The engine advances automatically and stops only when a step
  needs input (`state.awaiting`). Every step of every turn emits `step`
  events: `active` then `done`, or a single `skipped` with a `reason`.
  - Waiting steps: `REACT` (until `end_react`), `SLIPSTREAM` (one `slipstream`
    command), `DISCARD` (one `discard` command).
  - `state.sub_step` (`REVEAL_COSTS` / `REVEAL_CHOICE`): Garage sub-steps that
    wait inside REVEAL. Each emits its own `step` events (`active`, then `done`)
    nested between REVEAL `active` and REVEAL `done`; they are never `skipped`
    (no event when there is nothing to settle / choose).
- After the last turn: finishers of the round are ranked (`ranks`), join the
  Hall of Fame and leave the board. Then either `race_finished` or the next
  `round_started`.

## Commands

| type | fields | when |
|---|---|---|
| `plan` | `gear:int`, `cards:[ids]` | PLAN, not yet planned |
| `unplan` | – | PLAN, after own plan, before the last plan |
| `cooldown` | `card:String` (optional; default = plain Heat first) | REACT (and REVEAL_COSTS) — one Heat per command |
| `boost` | – | REACT, once |
| `adrenaline` | – | REACT, once, Adrenaline holders only (+1 space, +1 Speed) |
| `end_react` | – | REACT |
| `slipstream` | `use:bool`, `boost?:bool|int` (absent/false/0 = plain 2, int = one of `boost_choices`, true = largest boost; never boosted unless asked) | SLIPSTREAM |
| `discard` | `cards:[ids]` (may be empty) | DISCARD |
| `draft_pick` | `card:String` (market card id) | DRAFT, your pick |
| `garage_ready` | – | GARAGE_REVIEW, once |
| `pay_cost` | `card:String`, `symbol:int` (Heat symbol index) | REVEAL_COSTS |
| `choose_speed` | `card:String`, `speed:int` | REVEAL_CHOICE |
| `use_symbol` | `card`, `symbol`, `args` | REACT: Salvage `{"cards": [discard ids]}` (0..#), Reduce Stress `{"cards": [Stress ids in hand]}` (0..#), Refresh `{"on": bool}` |
| `direct_play` | `card:String`, `speed:int` (multi-speed cards only) | REACT |

Plan validation: the gear jump must be ≤ 2. A jump of 2 costs 1 Heat (needs ≥ 1
in the Engine). Exactly `gear` cards, no Heat. **Cluttered hand** (fewer
playable cards than the gear): the plan must contain every playable card plus
Heat fillers up to the gear. If the hand is short on Heat too, it plays fewer
(see `options.plan.gears[].cards_required`). A cluttered player does not move,
drops to gear 1 and skips straight to Replenish.

## Reason keys

`CmdResult.reason` (StringName) / `options` `reason` (String). `reason_args`
are listed in braces.

| key | meaning |
|---|---|
| `unknown_player` | player index out of range |
| `unknown_command` {type} | unsupported `type` |
| `bad_args` | missing / ill-typed fields |
| `race_finished` | race is over |
| `wrong_phase` | command not allowed in this phase |
| `not_your_turn` | another player is active |
| `wrong_step` | active player, but the engine does not wait on that step |
| `finished` | (plan) this car already finished |
| `already_planned` | plan already submitted (use `unplan`) |
| `not_planned` | `unplan` without a plan |
| `invalid_gear` {gear} | gear outside 1..4 |
| `gear_jump_too_big` {gear} | shift of 3 |
| `need_heat` {amount} | plan: shift of 2 with an empty Engine · boost: empty Engine · `direct_play`: the Engine is short of the card's Heat cost but cooldowns could cover it (cool down first) |
| `duplicate_card` {card} | same card twice |
| `card_not_in_hand` {card} | card not in hand |
| `wrong_card_count` {need, got} | plan size ≠ required |
| `heat_not_playable` {card} | Heat in a non-cluttered plan |
| `cluttered_must_play_all` {card} | cluttered plan missing a playable card |
| `no_cooldown` | no cooldown left this turn |
| `no_heat_in_hand` | nothing to cool down |
| `not_heat_card` {card} | `cooldown.card` is not a Heat card in hand |
| `boost_used` | already boosted this turn |
| `no_speed_card` | no basic Speed card in deck + discard (Heat is not paid) |
| `no_adrenaline` | not an Adrenaline car this round |
| `adrenaline_used` | +1 already used |
| `mandatory_left` {count} | `end_react` with unresolved mandatory symbols (Garage) |
| `not_discardable` {card} | Heat / Stress cannot be discarded |
| `not_your_pick` | DRAFT: another player picks now |
| `card_not_in_market` {card} | DRAFT: not in the market (or already taken) |
| `already_ready` | GARAGE_REVIEW: `garage_ready` sent twice |
| `invalid_speed` {speed, speeds} | `choose_speed` / `direct_play`: value not printed on the card (`speeds` empty: no choice pending for that card) |
| `symbol_unavailable` {card?} | not a symbol of a card in play, a symbol that applies by itself ("+", Scrap, ASL, Slipstream, Cooldown via `cooldown`, Direct Play via `direct_play`), a fallen-back card, `pay_cost` on something else than an unpaid Heat cost |
| `symbol_used` | symbol already used this turn |
| `cost_unpaid` | the card's Heat cost is not settled yet |
| `no_stress_in_hand` | Reduce Stress without Stress in hand |
| `discard_empty` | Salvage with an empty discard pile |
| `no_plus_used` | Accelerate before any "+" symbol (upgrade "+", Stress, Boost) was used this turn |
| `too_many_cards` {max} | more cards than the symbol's # |
| `not_in_discard` {card} | Salvage pick not in the discard |
| `not_stress_card` {card} | Reduce Stress pick is not a Stress card in hand |
| `not_direct_play` {card} | `direct_play` on a card without the symbol |

Step `skipped` reasons (`step` event `reason`):

| reason | steps |
|---|---|
| `cluttered` | ADRENALINE, REACT, SLIPSTREAM, CORNER, DISCARD |
| `not_last` | ADRENALINE (not an Adrenaline car) |
| `nothing_to_do` | REACT (no available action, nothing mandatory) |
| `finished` | SLIPSTREAM (already past the finish line), DISCARD (car finished) |
| `no_car_ahead` | SLIPSTREAM (no car in the same space or one space ahead) |
| `would_cross_finish` | SLIPSTREAM (+2 would reach the finish line) |
| `no_corner` | CORNER (no Corner Line still to check) |
| `nothing_to_discard` | DISCARD (no discardable card in hand) |

## `options(player)`

```
{
  "phase": String, "step": String, "sub_step": String, "round": int,
  "active": int,            # active player in RESOLVE, else -1
  "waiting": bool,          # the race waits on this player right now
  "actions": {              # always all keys; disabled ones carry "reason" (+ reason args)
    "plan":       {"ok"},                       # may submit a plan now
    "unplan":     {"ok"},
    "cooldown":   {"ok", "left": int, "max": int, "cards": [heat ids in hand]},
    "boost":      {"ok"},
    "adrenaline": {"ok"},
    "end_react":  {"ok"},
    "slipstream": {"ok", "distance": int,       # 2 + available boost (= what boost:true moves)
                   "base_distance": 2, "boost": int,   # boost: largest optional extra (0 = none)
                   "boost_choices": [int]},            # every subset sum of the ready Slipstream symbols that stays before the finish
    "discard":    {"ok"},
    "draft_pick": {"ok"}, "garage_ready": {"ok"},
  },
  "discardable": [ids],     # DISCARD step of this player, else []
  "mandatory_left": [{"card", "symbol", "kind", "amount"}],  # unpaid Heat costs (REVEAL_COSTS), else []
  "garage": null | {        # null when the Garage module is off
    "draft": {"round", "rounds": 3, "market": [cards], "order": [p], "picker": int (-1 none),
              "drafted": [[cards] per player], "ready": [p], "quick_start": bool, "deck_count": int},
    # this player's own turn only:
    "symbols": [{"card", "symbol", "kind", "amount", "state", "on", "ok", "reason"?}],  # ok = use_symbol possible now
    "accelerate": [{"card", "symbol", "kind", "amount", "state", "on", "ok", "reason"?}], # ok = use_symbol possible now (reason no_plus_used when nothing to count)
    "accelerate_bonus": int,  # "+" symbols used so far: what using an Accelerate icon now adds
    "costs": [{"card", "symbol", "amount", "ok", "reason"?, "affordable": bool}],     # REVEAL_COSTS; affordable = payable after cooldowns
    "choices": [{"card", "speeds": [ints]}],                                         # REVEAL_CHOICE
    "direct_play": [{"card", "speeds", "cost": int, "cost_payable": bool, "ok", "reason"?}],  # Direct Play cards in hand; cost_payable = Engine covers the cost now (ok && !cost_payable: fallback)
  },
  # PLAN phase, racing player only:
  "plan": {
    "current_gear": int, "planned": bool,
    "gears": [{"gear": 1..4, "ok": bool, "reason"?: String, "cost": int (Heat),
               "cards_required": int, "cluttered": bool}],
    "playable": [ids], "heat_cards": [ids],
  },
  # this player's own turn only:
  "turn": {"speed", "cluttered", "adrenaline", "adrenaline_used", "boost_used",
           "slipstream_used", "limit_adjust", "symbols_used": int},
}
```

## `preview_move(player, extra, as_slipstream = false, slip_boost = -1)` (slip_boost: extra spaces, -1 = largest)

During the player's own turn, the starting point is the current position and
the Speed already gained. Before the reveal move (sub-steps `REVEAL_COSTS` /
`REVEAL_CHOICE`) the car has not moved yet: the revealed cards' Speed (printed,
flipped or already chosen values) is added to the distance and Speed, so
`preview_move(p, v)` in `REVEAL_CHOICE` forecasts choosing value `v`. Otherwise the start is the current position with
Speed 0 (Plan screen: pass the selected card sum as `extra`). `extra` adds to the
distance and to the Speed. With `as_slipstream`, the distance is the slipstream
distance and Speed is unchanged.

```
{"from": pos, "to": pos, "distance": int, "speed": int, "blocked": bool, "finish": bool,
 "corners": [{"corner_number", "limit", "speed", "excess"}],   # still-to-check corners, crossing order
 "heat": int,               # Heat that would be paid (all Engine Heat on spin-out)
 "spin_out": bool, "spin_corner": int (0 if none)}
```

## Card wire format

`CardDb.face(def)` → `{"def", "kind", "speed", "speeds", "symbols", "discardable", "title"}`.
Instances add `"id"` (`RaceState.card(id)`).

- `kind`: `speed` (1–4), `heat` (Engine Heat, Starting Heat, Extra Heat
  upgrades), `stress`, `starter` (Speed 0 / Speed 5), `upgrade`.
- `speed`: the single printed value, or −1 (none, or several). `speeds`: every
  printed value (`[]` for none).
- `symbols`: `[{"kind": SymbolKind.*, "amount": int}]` in printed order,
  addressed by index. `title` = def id (UI uses `Txt.card_title`).
- Def ids: `speed_1..4`, `heat`, `stress`, `starter_speed_0`, `starter_speed_5`,
  `starter_heat`, `upg_01_4wd` … `upg_48_heat`.
- Card ids are `"<owner>_cNN"`: `p2_c07` for a player card, `r_c03` for a
  reserve Stress card, `g_c12` for a Garage upgrade (keeps its id once drafted).

The Garage data is complete: `CardDb.pool_designs("regular"|"advanced")`
(17 / 31 designs) and `CardDb.pool_cards(regular, advanced)` (2 copies each:
34 / 62). Each `CardDef` also has `category`, `pool` and `printed_title` (the
French title printed on the card, kept as reference data only).

## Events

Omniscient as returned by `submit`. Use `redact(events, viewer)` per viewer.
Field `p` = player id. Positions are `{progress, spot}`. Cards are in the wire
format.

| type | fields |
|---|---|
| `race_started` | `order` [p] grid, pole first · `positions` [pos] indexed by player |
| `round_started` | `round`, `order` (frozen turn order) |
| `plan_submitted` / `plan_withdrawn` | `p` |
| `plans_revealed` | `gears` {p: {from, to, heat_paid}} (int keys) · `order` · `adrenaline` [p] |
| `turn_started` | `p`, `index`, `count` |
| `step` | `p`, `step`, `status` active/skipped/done, `reason` (skipped only) |
| `cards_revealed` | `p`, `cards` |
| `cluttered` | `p` |
| `flip` | `p`, `cause` stress/boost/plus/fallback, `source` (Stress / upgrade card id or "boost"), `discarded` [cards], `result` card or null, `reshuffled` |
| `speed_total` | `p`, `speed`, `parts` [{source, value}]. Re-sent after Boost / Adrenaline. `source` = card id or "adrenaline" |
| `move` | `p`, `from`, `to`, `path` [progress…] (excl. from), `cause` reveal/boost/adrenaline/direct_play/accelerate/slipstream/spin_out |
| `blocked` | `p`, `wanted` {progress, spot 0}, `landed` |
| `lap` | `p`, `lap` (emitted when a move changes the lap, ≤ race laps; also backwards on spin-out) |
| `heat_paid` | `p`, `amount`, `cause` shift/boost/corner/upgrade |
| `cooldown` | `p`, `amount` (1), `cards` [the Heat card] |
| `adrenaline_used` | `p` |
| `slipstream` | `p`, `used`, `distance` (0 if not used) |
| `corner` | `p`, `corner_number`, `limit` (incl. adjust), `speed`, `excess`, `heat_paid`, `ok` |
| `spin_out` | `p`, `corner_number`, `back_to` pos, `stress` (actually taken), `cards` [Stress], `gear_before` — followed by `move` (cause spin_out) and `gear_set` |
| `gear_set` | `p`, `gear`, `cause` spin_out/cluttered |
| `finish_crossed` | `p` — emitted once the crossing is confirmed (after the CORNER step) |
| `discard` | `p`, `cards`, `cause` discard (step 8) / replenish (play area → discard at step 9) |
| `draw` | `p`, `count`, `cards` (**private**), `reshuffled`, `private_to` |
| `ranks` | `ranks` [{p, rank}] this round's finishers |
| `race_finished` | `ranking` [p] |
| `draft_round` | `round`, `market` [cards], `order` [p], `picker` |
| `draft_pick` | `p`, `round`, `card`, `next` (next picker, -1 at round end) |
| `draft_discard` | `round`, `cards` (leftovers, out of the game) |
| `draft_done` | `drafted` [[cards] per player], `quick_start` |
| `garage_ready` | `p` (the last one is followed by the starting `draw`s and `round_started`) |
| `symbol_used` | `p`, `card`, `symbol` (index), `kind`, `amount` + per kind: plus `results` [cards] · scrap `cards`, `reshuffled` · adjust_limit `limit_adjust` (turn total) · salvage / reduce_stress `cards` · slipstream `distance` (that symbol's extra spaces) · accelerate `bonus` · cooldown / refresh / direct_play nothing more |
| `cost_paid` | `p`, `card`, `symbol`, `amount` (after `heat_paid` cause upgrade; replaces `symbol_used` for Heat) |
| `cost_fallback` | `p`, `card`, `replacement` card or null (after the `flip` cause fallback) |
| `speed_chosen` | `p`, `card`, `speed` |
| `direct_play` | `p`, `card` (face up, leaves the hand) — then cost / fallback, symbols, `speed_total`, `move` |
| `refresh_toggled` | `p`, `card`, `symbol`, `on` |
| `refresh` | `p`, `cards` (step 9: back on top of the draw deck, before the `discard` cause replenish) |

Gear changes are announced only in `plans_revealed`. `gear_set` is used for
forced changes.

**Redaction**: events with `private_to: p` lose their `cards` key for every
viewer except `p` and `OMNISCIENT` (`count` stays). Everything else is public.
`plan_submitted` never carries the plan. Setup events contain one private
`draw` per player.

## Snapshot

`snapshot(viewer)`:

```
{
  "version": 1, "viewer": int, "omniscient": bool,
  "config": RaceConfig.to_dict(), "track": RaceTrack.to_dict(),
  "phase", "round", "step", "sub_step", "awaiting", "active",
  "turn_order": [p], "turn_index", "adrenaline": [p], "grid_order": [p],
  "started_count", "hall_of_fame": [p], "stress_reserve": int (count),
  "turn": TurnState.to_dict() or null,      # public: speed_parts, crossings, flags, limit_adjust, symbols_used, symbols, chosen_speeds…
  "garage": options().garage.draft shape or null,
  "players": [{
    "id", "name", "gear", "progress", "spot", "lap" (≤ laps), "finished", "rank", "on_board",
    "engine": int, "hand_count", "deck_count", "discard_count", "discard_top": card or null,
    "play_count", "play": [cards] (only once revealed this round), "planned", "stats",
    "secret": PlayerState.to_dict()          # omniscient only
  }],
  "me": {"id", "hand": [cards], "play": [cards], "discard": [cards] (bottom first),
         "plan": {"gear", "cards"} or null},   # viewer ≥ 0
  "secret": {"card_defs", "card_serials", "stress_reserve": [ids], "rng_seed", "rng_state",
             "garage": GarageState.to_dict() or null}   # omniscient only
}
```

`stats`: `heat_spent`, `spin_outs`, `slipstreams`, `boosts`, `max_speed`,
`cooldowns`. A viewer snapshot never contains other hands, any deck order,
plans or RNG state; its `config` has no `seed` (the race replays from it). `from_snapshot` restores an omniscient snapshot, including
after `JSON.stringify`/`parse_string`. A resumed race replays identically.

## Rules decisions implemented (DESIGN §2, rules-core §4 fixes)

- Spin-out goes back to the space before the line that caused it, on the lap
  where it was crossed (v1 #1).
- Corners before the finish line are checked on the finishing turn. Corners
  after it are ignored. `finished` is set only after the CORNER step (#2).
- No slipstream that reaches the finish line, none after it (#3).
- Hall-of-Fame cars leave the board: they neither block nor give slipstream
  (#4). Cars that finished this round still count.
- Blocked behind a Corner Line: that line is not crossed. A line crossed again
  later in the turn counts once (#5).
- Slipstream "1 space ahead" compares spaces, so it is lap-agnostic (#6, #7).
- Boost needs a Speed card in deck + discard. Otherwise it is refused and no
  Heat is paid (#8).
- Blocking applies past the finish line too. Same-round ties go by distance,
  then Race-Line spot (#9).
- Stress reserve = 37 − start_stress × players. When it is empty, the spin-out
  event reports the actual count taken (#11).
- A cluttered hand short on Heat plays fewer cards, so there is no softlock
  (#12). Cluttered status is decided by the plan (playable < gear).
- Steps 1+2 are one secret plan (#13, DESIGN §2.1).
- Discard is skipped for a finished car (#14). Cooldown may pick the Heat card (#15).
- Handicap option (#16).
- Empty deck and discard: draw fewer cards, a Stress contributes 0
  (`flip.result = null`).

## Garage module

Timing (rules-garage §5 "Recommended model", DESIGN §2.11–12). Every printed
icon is a symbol entry in `TurnState.symbols` with a lifecycle
(`garage/symbol_state.gd`): `locked` (card's Heat cost unpaid) → `pending`
(mandatory, resolved by the engine) or `ready` (optional / passive) → `used`;
`void` when the card fell back.

Step 3, REVEAL stages: reveal cards → Stress flips → **"+" flips** (one flip per
"+", cards with a Heat cost wait for payment) → **Heat costs** (sub-step
`REVEAL_COSTS`) → **Scrap and Adjust Speed Limit** → **multi-speed choice**
(sub-step `REVEAL_CHOICE`) → one move by the total.

- **Heat (D1, D10)**: settled before the move. A cost that cannot be paid even
  after every possible `cooldown` falls back at once: the upgrade goes to the
  discard with no effect at all (no "+", Scrap, ASL, Cooldown…) and a flip
  until a Speed card (cause `fallback`) replaces it. A payable cost is forced:
  the race waits for `pay_cost` (cooldown allowed first). A card's own symbols
  (e.g. its Cooldown) become available only once its cost is paid.
- **Scrap (D7)** after the "+" flips, automatically at reveal (before the move
  and before React). Accepted simplification: the advanced rules let the player
  order React symbols freely, so a Boost could in theory precede a Scrap; the
  engine always scraps first. **ASL** only once Heat is settled.
- **Cooldown symbols** raise the turn's cooldown quota (gear + Adrenaline +
  symbols, one `cooldown` per Heat card). A symbol counts as used when a
  cooldown is attributed to it (the first unused Cooldown symbol takes each
  cooldown).
- **Slipstream boost (D12, optional per symbol)**: the rules say the 2 Spaces "may be increased by #"; each Slipstream symbol in play is optional on its own. `options.actions.slipstream.boost_choices` lists the reachable extra totals (subset sums staying before the finish line); the command `{"type":"slipstream","use":true,"boost":N}` uses exactly the symbols summing to N (fewest symbols), the others stay unused. Absent `boost` or `boost:false` = plain 2 (no symbol used); `boost:true` = largest. Bots always send the int they chose.
- **Refresh**: optional and off by default (never automatic): `use_symbol {"on": true}` to choose it, `{"on": false}` to change one's mind; used at
  `end_react`; the card goes on top of the draw deck in step 9 (and is usually
  drawn right back).
- **Salvage / Reduce Stress**: `use_symbol` with 0..# cards (0 is allowed and
  still uses the symbol).
- **Direct Play (D2, D3)**: the cards stay normal step-2 cards. In React,
  `direct_play` puts the card in the play area; its Heat is paid before it moves
  the car. As in step 3, a cost payable after cooldowns is forced: while the
  Engine is short but cooldowns could cover it, `direct_play` is refused
  (`need_heat`; cool down first). Only a cost unpayable even after every
  cooldown falls back (random basic card, the car moves by that card instead);
  then "+", Scrap, ASL, its optional symbols, and the move (cause `direct_play`).
- **Accelerate**: optional, used with `use_symbol {card, symbol}` (no args)
  during React, at any moment the player chooses; the car moves at once
  (cause `accelerate`; counts for corners). It adds +1 Speed for every "+"
  symbol used so far this turn ("you must increase it for all symbols used"):
  each successful "+" flip on upgrades, each successful Stress flip, Boost.
  Nothing else counts (Heat, Scrap, ASL, Cooldown, Salvage, Refresh, Direct
  Play, Slipstream, Accelerate itself, fallback flips D14, failed flips D13).
  "+" used after an Accelerate do not add to it. Refused with `no_plus_used`
  when no "+" was used yet. Each icon is used once.
- Cluttered hand: no upgrade symbol applies; the cards are discarded in step 9.
- Extra Heat upgrades are Heat cards (never playable outside a cluttered hand,
  never discardable, can be cooled down and then pay costs).

## Bots

```gdscript
BotDriver.decide(engine: RaceEngine, player: int, level: int = BotDriver.BALANCED) -> Dictionary
```

Returns the next command for `player` (one command per call; call again
while `player` is in `pending_players()`), or `{}` when the race does not wait
on that player. Every pending decision is covered: `draft_pick`,
`garage_ready`, `plan` (cluttered hands included), `pay_cost` / `cooldown`
(REVEAL_COSTS), `choose_speed`, React (`cooldown`, `use_symbol`,
`adrenaline`, `boost`, `direct_play`, `use_symbol`, `end_react`),
`slipstream`, `discard`. Pure and deterministic; it reads only
`options(player)`, `snapshot(player)` and `preview_move(player, …)`, never
`engine.state` (no hidden information).

Levels: `PRUDENT` (0, « Prudent »), `BALANCED` (1, « Équilibré »),
`AGGRESSIVE` (2, « Agressif »); values outside 0..2 are clamped. They differ
in how much a Heat card is worth, the Heat reserve kept, the spin-out risk
accepted (0 / 5 % / 8 %), Boost eagerness, Slipstream into paid corners and
discards (`bot/bot_profile.gd`).

Heuristics: outcomes are scored in spaces gained plus the worth of the Heat
left in the Engine (each card is worth more as the Engine empties and
corners remain); a spin-out costs a fixed amount and the Engine. The plan
enumerates every legal gear and distinct card subset, takes the expectation
over Stress / "+" flips (uniform 1–4), lets multi-speed cards pick their best
value per outcome, counts Heat costs, Adjust Speed Limit, cooldowns of the
gear (Heat back to the Engine before the corners) and a next-round corner
lookahead. Plan forecasts ignore other cars (cars ahead usually move first).
In RESOLVE, each React option is compared with `preview_move` against
stopping now; Slipstream is taken when it scores better; discards drop low
cards on straights and upgrades not worth keeping; the draft picks by card
worth.

Simulation: `tests/unit/core/test_simulation.gd` runs 144 all-bot races
(both real track shapes, 1–6 players, 1–3 laps, Garage off / Regular /
Advanced / quick start) through `tests/support/bot_race.gd`, which checks the
invariants after every command, and a level benchmark.
