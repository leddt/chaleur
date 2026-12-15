# `session/scenarios/` — open the game at a precise race moment

For screenshots and visual checks: instead of playing a multi-minute demo
race, `--scenario=<name>` opens the real screen at one moment in ~2 s.

```bash
tools/shot.sh "" -- --scenario-list                                # names + one-line docs
tools/shot.sh "" -- --scenario=spin_out --shots=/abs/dir           # /abs/dir/spin_out.png, quit
tools/shot.sh "" -- --scenario=plan_2p,podium --shots=/abs/dir     # several, one launch
tools/shot.sh "" -- --scenario=spin_out --shots=/abs/dir --hold    # shoot, then stay open
tools/godot.sh -- --scenario=discard_step                          # windowed, play on from there
```

Exit code 0 when every shot was written, 1 on any failure (unknown name,
condition not reached, screen not opened, 30 s timeout) with a clear
`Scenario: …` line on stderr. First-time hints are hidden for the run
(`--hints` keeps them; never saved). Reference renders: `docs/shots/scenarios/`.

## How it works

1. **Fast-forward** (`scenario_runner.gd`, pure, no Node): builds the
   `RaceEngine` exactly like `Session.start_local` (MatchSetup), then plays
   commands until the scenario's condition holds: bots with `BotDriver` at
   their seat level (= `Session.pump`), human seats with the scenario's
   `policy` or `BotDriver` BALANCED. Deterministic for a seed; at most
   `max_commands` (error: `condition not reached after N commands (phase …)`,
   or `race finished before the condition held`).
2. **Open** through the resume path: the runner returns save contents
   (`SaveCodec.encode`, JSON round-tripped like a file) and
   `Session.open_save_data(data, persist = false)` opens them (the same code
   as `Session.resume()`, minus the disk: the player's save is never read,
   written or deleted). Then `Router.go(Session.entry_route())`.
3. **Live** scenarios (`live = true`) open one command *before* the condition
   and that command is played on screen, so the director animates the
   moment: a bot plays it itself (deterministic), a human's is submitted by
   the driver once the screen has settled. The shot is taken `shot_delay`
   seconds after the `shot_beat` event's beat starts.
4. **Shot** (`ui/screens/boot_scenario.gd`): waits until no scene change, no
   beat and no pending bot for `settle` seconds (or the live beat), saves
   `DIR/<name>.png`, then the next scenario or quit.

## Scenarios

| Name | Shows |
|---|---|
| `plan_2p` | Limoilou, Léa vs 1 bot, round 2: Léa's plan screen |
| `reveal_2p` | 2 cars, round 2: last plan in, plans revealed, cards flip (live) |
| `react_slipstream` | 4 cars: Léa offered a slipstream (Aspiration buttons, ghost) |
| `discard_step` | 2 cars, round 2+: Léa's discard step |
| `corner_penalty` | Léa overshoots a corner and pays Heat (corner badge, live) |
| `spin_out` | reckless Léa spins out (banner, Stress to hand, live) |
| `garage_draft` | Garage draft round 2: Léa picks an upgrade |
| `hotseat_handoff` | Léa + Max + 1 bot: « Au tour de Léa de planifier » handoff |
| `six_cars_midrace` | Orsainville, 6 cars, round 5+: Léa's React checklist |
| `final_lap` | 2 laps: leader on the last lap, Léa to plan |
| `podium` | 1 lap, 4 cars: results screen (podium + stats) |
| `user_track` | player track « Piste d'essai » (snowy Orsainville copy), Léa to plan |

`user_track` embeds its document in the scenario's save (track id
`user:piste_d_essai`), as a real save does: no file is written to
`user://tracks`.

## Adding a scenario

In `scenario_catalog.gd`: `_new(name, doc, track, seed, laps)`,
`with_seats(humans, count)`, `garage`, `until` (helpers in
`scenario_conditions.gd`: `plans`, `all_plan`, `at_step`, `drafting`,
`just(type, p, pred)`, `final_lap`, `finished`, `both`), optionally `live`
+ `shot_beat`, `settle`, `policy` (`scenario_policies.gd`: `reckless` plans
max speed so corners cost Heat / spin out). If bots do not reach the moment,
script the humans with a policy rather than hunting seeds. Then
`tools/test.sh scenarios` (reached, < 1.5 s, deterministic, opens on the
expected route) and look at the render.

| File | Role |
|---|---|
| `scenario.gd` | one scenario (setup + condition + shot options) |
| `scenario_catalog.gd` | every scenario (`all`, `find`, `names`) |
| `scenario_conditions.gd` | condition helpers |
| `scenario_policies.gd` | scripted human choices |
| `scenario_runner.gd` | fast-forward → save contents (+ live command) |
| `ui/screens/boot_scenario.gd` | opens, plays the live command, shoots |

Tests: `game/tests/unit/scenarios/test_scenarios.gd`.
