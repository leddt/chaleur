# Heat: Pedal to the Metal — Core Rules Spec (authoritative, for the Chaleur rewrite)

Source of truth: `/home/david/code/heat/ht_rules_EN.pdf` (8 pages, printed page numbers = PDF page numbers).
Code audited: `/home/david/code/heat/game/rules/*.gd`, `game/data/cards/*.tres`, `game/data/card_*.gd`, `game/data/race_options.gd`, `game/tests/unit/test_core_rules.gd`, `game/tests/support/heat_test_helpers.gd`, `docs/rules-clarifications.md`.
Scope: **core game only** (Garage / Legends / Weather / Championship live in the advanced booklet and are out of scope here, except where the core text mentions them).

Notation: **[pN]** = rulebook page N. **RULE** = stated by the PDF. **IMPL-DECISION** = the PDF is silent/ambiguous; a decision the new engine must make explicitly (our recommendation given).

---

## 0. Existing test suite (run 2026-12-12, on a scratch copy)

`godot --headless --path . -s addons/gut/gut_cmdln.gd -gdir=res://tests/unit -gexit`

| Scripts | Tests | Passing | Failing | Asserts |
|---|---|---|---|---|
| 15 | 126 | **126** | 0 | 1389 |

`test_core_rules.gd`: 25/25 pass. Exit code 0 (22 leaked ObjectDB instances warning at exit — cosmetic).
All 126 pass, **but none of the bugs in §4 is covered** (I reproduced them with an ad-hoc GUT script in the scratchpad; see §4 "Verified" column).

---

## 1. Setup [p2–p3]

### 1.1 Components per player [p2, p3]
| Item | Count | Notes |
|---|---|---|
| Speed cards | 12 | 3 × each of values 1, 2, 3, 4 (72 total for 6 players) [p2] |
| Starting Upgrade cards | 3 | One **Speed 0**, one **Speed 5**, one **Heat** (upgrade) card. Used only in the core game (put back in box for Garage/Championship — advanced booklet p.4 / championship setup). |
| Stress cards in deck | per track board, "typically 3" [p3] | |
| Heat cards in Engine | per track board, "typically 6" [p3] | Placed **face up on the Engine** spot, NOT in the deck. |
| Gear pawn | starts in **1st gear** [p3] | |
| Car | 1 | |

Box totals: 37 Stress, 48 Heat [p2]. **Stress reserve** = 37 − (stress per player × players) (e.g. 37 − 18 = 19 at 6 players, 3 stress each). The reserve is face up near the board [p3]. Physically finite (see IMPL-DECISION D1).

### 1.2 Track parameters [p3 board legend]
Each board shows: **Corners per lap**, **Spaces per lap**, **Laps per race** (regular = 2 laps on the 4 printed tracks), Heat & Stress per player, **Hall of Fame** area.
- First game suggestion: USA track and **1 lap** as a learning race [p3].
- Corners: each has a **Corner Line** and a **Speed Limit**; spaces show "number of spaces to next corner" [p4 legend]. Each Space has **Spots** (usually 2); the Spot closest to the **Race Line** is "ahead" [p4/p5].
- Existing tracks (`game/tracks/limoilou.json`, `orsainville.json`): `start_heat 6`, `start_stress 3`, `default_laps 2`.

### 1.3 Procedure [p3]
1. Each player: shuffle **12 Speed + 3 Starting Upgrades + N Stress (3)** = **18 cards** → face-down **draw deck**.
2. Put **M Heat (6)** face up on the **Engine**.
3. Gear pawn in **1st gear**.
4. Remaining Stress → reserve.
5. **Randomly** place cars on the starting grid, one at a time, filling grid spots **in ascending order** (grid spot 1 = pole). This determines player order for round 1.
6. Each player **draws 7** cards. Hand size = **7**.
7. Optional handicap: an experienced driver may remove **1 or 2 Heat** from their own Engine [p3 sidebar]. (Not implemented in old code; recommend an optional per-player setting.)

Grid geometry: starting grid lies **behind the Start/Finish line**; 2 cars per grid row (2 spots per space). Laps are counted as complete crossings of the line *after* the start (old code: grid at progress −1, −2…, finish at `laps × spaces`; this is correct).

---

## 2. Round structure [p4–p7]

Every round, ALL players ALWAYS do steps **1 (Shift), 2 (Play), 3 (Reveal & Move), 9 (Replenish)** — the mandatory steps. Steps 4–8 are situational [p4].

- **Steps 1–2: simultaneous.** "All players complete steps 1 and 2 at the same time (do them in order, but without waiting for each other)" [p4].
- **Steps 3–9: sequential, one player at a time**, starting with the **frontmost car** (closest to/furthest along, Race Line spot breaks ties) and proceeding **back through the positions** [p4]. A player does all of 3→9 before the next player starts [p6 "then the next player can proceed with steps 3-9"].
- Repeat rounds until **all** cars have finished [p4, p7].

### Step 1 — Shift Gears [p4, p7]
- Gear range 1–4. Options: stay, **±1** (free), **±2** (costs **1 Heat**, paid immediately: Engine → discard) [p4 note, p7 "Shifting up/down 2 positions"].
- ±3 (1↔4) is illegal.
- ±2 requires at least 1 Heat in Engine (you must be able to pay). Gears are public: "just announce you are doing it" [p7].
- IMPL-DECISION: the old code hides choices until everyone locks, then reveals simultaneously. Acceptable UX (no rule impact) — keep or drop; rules don't require secrecy for gears.

### Step 2 — Play Cards [p4, p7]
- Play **exactly gear-number** cards (1st = 1 card … 4th = 4 cards) face down into your Play Area.
- **Heat cards can never be played** (nor discarded) from hand [p7]. Stress cards and Starting Upgrade Speed 0/5 ARE playable.
- **Cluttered Hand** [p7]: if you have fewer playable cards than your gear requires, play **all playable cards** and **cover the difference with Heat cards** from hand. Then at your Step 3: your car **does not move**; move gear pawn to **1st gear**; put Play Area cards (incl. those Heat) into your **discard pile**; **skip straight to step 9** (no adrenaline, react, slipstream, corner, discard). The Heat used as filler goes to discard, not to the Engine.
- Step 3 starts once everyone finished steps 1 & 2 [p4].

### Turn order for steps 3–9 [p4, p5]
- Order: frontmost car first, then backwards. "If there are 2 cars next to each other, the car closest to the Race Line is considered ahead **for all purposes**" [p5].
- IMPL-DECISION (consistent with PDF and old code): order is computed **from positions at the start of step 3** (nothing moves during steps 1–2), and is frozen for the round; a car that is overtaken mid-round does not re-queue.

### Step 3 — Reveal & Move [p5]
1. Reveal Play Area cards.
2. **Stress resolution** (for each Stress card played): flip the top card of your draw deck; if it is a **Speed card** (value 1–4 basic Speed card) add it to your played cards (put it on top of the Stress card); otherwise **discard it** and keep flipping. Starting Upgrades (0/5), Heat, Stress, are NOT Speed cards and are discarded (PDF example: "discards 2 Heat cards, a Stress card and a Starting Upgrade card and ends up with a Speed of 8") [p5]. Repeat per Stress card. **Finished before the Adrenaline step.**
3. **Speed** = sum of all revealed values (incl. Stress-resolved cards; Speed 0 counts as 0).
4. Move forward **exactly** Speed spaces. Land on the **free spot closest to the Race Line**.
5. **Passing**: cars never block movement *through* a space.
6. **Blocked**: if the destination space has cars on **all** spots, you are blocked and must go to the **first space behind** the blocking cars that has a free spot (as close to the Race Line as possible) [p5]. (Repeat backward until a free spot is found.)

### Step 4 — Adrenaline [p5, p7]
- Only for the **last car to move this round**, or the **last two** cars if the race **started** with **5+ cars** [p5]. Count is based on cars that **started** the race, not those still racing [p7].
- Grants, usable during React: **+1 Speed** (move 1 extra space, before or after Boost), and **+1 Cooldown** [p5]. Cannot be saved [p5]. Both optional.
- +1 Adrenaline speed is "extra speed" → counts toward Speed for Check Corner (IMPL-DECISION, matches PDF wording "add 1 extra speed"; old code does this).
- Solo (1 player) race: the single car is last → gets Adrenaline (IMPL-DECISION, literal reading).
- A cluttered-hand player skips to step 9 and so cannot use Adrenaline.

### Step 5 — React [p5, p6]
- Activate available symbols **in any order** [p5]. Core-game symbols: **Cooldown** and **Boost** (from current gear / Adrenaline). Garage card symbols are advanced only.
- **Cooldown** [p6]: move up to N Heat cards **from hand back to the Engine**. N by current gear (after this round's shift): **1st = 3, 2nd = 1, 3rd = 0, 4th = 0**; +1 with Adrenaline. Each cooldown is optional; unused cooldown is lost. A Heat *upgrade* card in hand is a Heat card and may be cooled down (IMPL-DECISION; follows "take a Heat card from your hand").
- **Boost** [p6]: **once per turn**, in **any gear** (text: "You may boost once per turn"; no gear restriction). Pay **1 Heat** (Engine → discard); if Engine has no Heat you **cannot** boost [p7]. Then flip from draw deck until a Speed card (discard others, like Stress), add it to played cards, move that many spaces (blocking rules apply). **Boost increases Speed for Check Corner** [p6].
- Adrenaline +1 may be used before or after Boost [p5].

### Step 6 — Slipstream [p6, p7]
- Optional. Available if, at the end of your movement (after React), you are **next to another car** (same space, other spot) or **in the space directly behind** a car (1 space behind) [p6 text + icon showing both cases].
- Effect: move **exactly 2 spaces** forward (blocking applies to the landing space).
- **Does NOT increase Speed** for Check Corner [p6]. If the 2 spaces cross a Corner Line, that corner IS checked (with the unchanged Speed) — IMPL-DECISION consistent with "crossed a Corner Line this round".
- Only once per turn (rule offers a single move).
- **Finish line** [p7]: once you have crossed the Finish Line on the last lap you cannot slipstream, **and you cannot slipstream across the Finish Line either** → slipstream is unavailable if the +2 would reach/cross the finish line on the final lap.
- IMPL-DECISION: which cars count as "another car"? Any car physically on the board, including cars that already finished **this round** (they stay on the board until round end) but not cars already in the Hall of Fame. Lap-agnostic (a lapped car physically there counts).

### Step 7 — Check Corner [p6]
- Applies if you crossed one or more **Corner Lines** during your turn (any movement: reveal, boost, adrenaline, slipstream).
- For each corner crossed, **in the order crossed**: if **Speed ≤ Speed Limit** nothing; else pay **Heat = Speed − Limit**.
- **Speed** = revealed cards (after Stress) + Boost card + Adrenaline +1. **Not** slipstream.
- **Spin out** [p6, p7] if Engine Heat < excess: pay **all** remaining Heat, then:
  - Move the car back to the **first available space before the corner** that caused the spin out (blocked rule: if full, further back; free spot closest to Race Line).
  - Take **1 Stress** card from the reserve **into your hand** if you were in **1st/2nd gear**, **2 Stress** if in **3rd/4th** (gear at the moment of spin-out = this round's gear).
  - Gear pawn → **1st gear**.
  - Remaining (later) corners of this turn are not checked (you are now before them).
- **Finish line** [p7]: disregard speed limits of corners **after** the Finish Line on the last lap. Corners crossed **before** the line in the same turn **are still checked** (and can still spin you out — in which case you have not finished).
- IMPL-DECISION (blocked behind a corner): if blocking pushes you back so you end *before* a Corner Line you passed over, you did not "drive through" it — recommended: do not check that corner. (Old code still checks it.)

### Step 8 — Discard [p6]
- Optional: discard any number of cards from hand face up to the discard pile.
- **Never** Stress or Heat cards (including the Heat Starting Upgrade) [p6].
- Discard piles are not browsable; only the top card is public [p6].

### Step 9 — Replenish Hand [p6]
- Mandatory. Move all Play Area cards to the discard pile, then **draw back up to 7**. Then the next player starts step 3.
- If hand already ≥ 7 (e.g. spin-out Stress), draw nothing (no forced discard).

### Running out of cards [p6]
- At **any** point, if you must draw/flip and the draw deck is empty: shuffle the **discard pile** to form a new deck and continue.
- During your turn, **before** step 9, Play Area cards are NOT included (not discarded yet). In step 9 they have been discarded first, so they are included.
- IMPL-DECISION: if both deck and discard are empty, stop (draw fewer / Stress/Boost find nothing → contributes 0; Boost should then not consume Heat — or check before paying).

### Heat economy summary [p7]
| Event | Heat flow |
|---|---|
| Shift ±2 | 1 Heat Engine → discard |
| Boost | 1 Heat Engine → discard |
| Corner excess | (Speed − Limit) Heat Engine → discard |
| Spin-out | all remaining Engine Heat → discard |
| Cooldown | Heat hand → Engine |
| Cluttered hand | Heat fillers Play Area → discard |
"Every time you are asked to pay 1 Heat, take it from your Engine to your discard pile" [p7].

---

## 3. End of race & ranking [p7]
- The race ends for a car when it **crosses the Finish Line** after the board's number of laps. Win = first to cross.
- After crossing on the last lap: corners beyond are ignored; **move as far as you can** (Boost/Adrenaline still allowed in React); **no slipstream**.
- **Same-round finishers**: ranked by **how far ahead** they are (furthest first); side-by-side tie → **spot closest to the Race Line** wins.
- Finishers of earlier rounds rank ahead of later rounds.
- **End of round**: remove all cars that crossed the line from the track and place them **in order in the Hall of Fame**. They no longer occupy spots, cannot be slipstreamed, and are skipped in turn order.
- Keep playing until **all** cars finish. Adrenaline still goes to the last car (or last two if **started** with 5+).
- Full ranking = Hall of Fame order.

---

## 4. Discrepancies — existing code vs PDF

Severity: **CRIT** = wrong outcome in normal play; **HIGH** = wrong outcome in plausible situations; **MED** = edge case / questionable interpretation; **LOW** = cosmetic / doc / ultra-rare.
"Verified" = reproduced with a scratch GUT test (`/tmp/claude-1000/s/898568189146/scratchpad/rules-core/game/tests/audit/test_audit.gd`).

| # | Sev | Where | Code behaviour | PDF | Verified |
|---|---|---|---|---|---|
| 1 | **CRIT** | `rules/game_engine.gd:963-969` (`_spin_out`, l.967) | Spin-out position computed as `lap_of_progress(progress-1) * spaces + corner.from_space` using the **final** progress. If the car crossed the corner then continued past the lap line (corner in last sector), it is "moved back" to the corner **of the next lap**, i.e. **ahead** of where it was. | p6: move back to first available space before the corner that caused the spin-out. | Yes: 24-space track, 2 laps, corner at space 21, car at 20 plays 8 with 0 Heat → ends at progress **45** instead of 21. |
| 2 | **HIGH** | `game_engine.gd:930-934` (`_resolve_corners`) + `886-893` (`_check_finish` sets `finished` during the move) | If the car finishes this turn, **all** corners crossed this turn are discarded — including corners **before** the Finish Line. | p7: disregard speed limits in corners **after** the Finish Line only. | Yes: car at 20, speed 16 through corner(limit 6) then finish, 6 Heat → paid 0, finished. Should spin out (excess 10 > 6). |
| 3 | **HIGH** | `game_engine.gd:896-914` (`_slipstream_eligible`), `830` | Only refuses slipstream if *already* past finish. A slipstream that **crosses** the finish line is allowed and finishes the car. | p7: "you cannot slipstream across the Finish Line either". | Yes: car at 22 next to another, finish at 24 → slipstream ok, finished. |
| 4 | **HIGH** | `game_engine.gd:871-883` (`_first_free_spot`, l.877-879) | Cars that finished in **previous** rounds keep their progress and still occupy spots (space = progress mod length) → phantom blocking on multi-lap races (and they affect landing spot). | p7: finished cars are removed from the track at end of round (Hall of Fame). | Yes: 2-lap race, ghost at progress 50 (space 2) + live car → mover blocked back to 25. |
| 5 | MED | `game_engine.gd:832-845`, `858-868` | Corner crossings are recorded during the forward walk and never removed if blocking pushes the car back **behind** the Corner Line → corner still checked. | p6: "If you drive through a corner (crossed a Corner Line)". Ending before the line ⇒ arguably not crossed. | Yes (corner recorded although car ended on `from_space`). |
| 6 | MED | `game_engine.gd:907-913` | "Next to" test is lap-agnostic (`space_of_progress`) but "1 space behind" test uses raw progress (`other.progress == p.progress + 1`) → a lapped/lapping car physically one space ahead doesn't count. Also lines 909-911 contain dead/confusing logic (`<= 2` then `== +1`). | p6: next to or in a space behind a car. | Code reading. |
| 7 | MED | `game_engine.gd:904` | Cars that finished **this round** (still on board until round end) are ignored for slipstream eligibility. | p7: removed only at end of round. Mostly moot (rule 3), but relevant on lap boundaries. | Code reading. |
| 8 | MED | `game_engine.gd:444-447` (`use_boost`) | Heat is paid **before** flipping; if no Speed card exists in deck+discard, returns fail **after** having paid 1 Heat (boost not marked used). | p6: pay 1 Heat to flip. Rare edge. | Code reading. |
| 9 | MED | `game_engine.gd:855-857` | Past the finish line, if the landing space is full, car is forced to `spot = 0` (two cars on the same spot) → same-round ranking tie undefined. | p5 blocking applies everywhere; p7 tiebreak by spot. | Code reading. |
| 10 | LOW | `docs/rules-clarifications.md:24-28` | Table says Boost **not** available in gears 1–2. Code (`player_state.gd:106`, `test_boost_allowed_in_any_gear`) allows Boost in all gears. | p6: "You may boost once per turn" — no gear restriction. **Code is right, doc is wrong.** | — |
| 11 | LOW | `rules/deck_factory.gd:30` | Stress reserve fixed at 40; when empty, spin-out silently gives fewer Stress (`game_engine.gd:971-974`). | p2: 37 Stress total → reserve 37 − 3N. | — |
| 12 | LOW | `game_engine.gd:393-413` | Cluttered validation assumes enough Heat in hand to fill; if the hand is short (deck+discard exhausted) the player can't submit any legal play → softlock. | p7 cluttered. Edge. | Code reading. |
| 13 | LOW | `game_engine.gd:692-698` | Hard barrier: no one may play cards until everyone locked gears. | p4: steps 1–2 "in order, but without waiting for each other". No rule outcome change. | — |
| 14 | LOW | `game_engine.gd:924-925` | A finisher skips Discard (goes straight to Replenish). Harmless (car is out). | p6 step 8 optional. | — |
| 15 | LOW | `game_engine.gd:685-689` | Cooldown always takes the first Heat in hand (player can't pick plain Heat vs Heat upgrade). Same effect in core. | — | — |
| 16 | LOW | n/a | No handicap option (remove 1–2 Heat). | p3 sidebar. | — |
| 17 | INFO | `game_engine.gd:726-755` | Turn order snapshotted at end of previous round; adrenaline = last 1 (or 2 if **started** ≥5). Correct. | p4, p5, p7 | — |
| 18 | INFO | `card.gd:40-46` | Stress/Boost flip accepts only base Speed 1–4 (Starting Upgrades discarded). Correct per p5 example. | p5 | — |
| 19 | INFO | `game_engine.gd:970` | Spin-out stress 1 (gear 1–2) / 2 (gear 3–4), into hand, gear → 1, pays all Heat. Correct. | p6 | — |
| 20 | INFO | `game_engine.gd:769-778` | Cluttered: no move, gear 1, play area → discard, skip to replenish. Correct. | p7 | — |
| 21 | INFO | `game_engine.gd:653-664`, `809-823` | Reshuffle discard (not play area) when deck empty; play area discarded before step 9 draw. Correct. | p6 | — |

Architecture note (not a rule bug, but caused #1/#2/#5): movement, finish detection and corner bookkeeping are interleaved in `_move_player`/`_check_finish`, and `finished` is set mid-turn. The rewrite should record, per movement segment, the list of `(corner, progress_at_crossing)` and the `progress_at_finish_crossing`, resolve corners at step 7 against those, and only then mark the car finished.

---

## 5. Rule-level test scenarios for the new engine

Default test track unless stated: 24 spaces, 2 spots per space, finish after `laps × 24`; corners (Corner Line after space) C1 after 5 (limit 4), C2 after 11 (limit 5), C3 after 17 (limit 3), C4 after 21 (limit 6). Start grid at progress −1, −2…

**Setup**
1. Setup 4 players, 6 Heat/3 Stress: each deck = 18 cards (12 Speed = 3×{1,2,3,4}, Speed0, Speed5, Heat-upgrade, 3 Stress); hand = 7 after draw, deck = 11; Engine = 6 Heat; gear = 1.
2. Track with heat 7 / stress 4 → Engine 7, deck 19.
3. Stress reserve = 37 − 3×players.
4. Grid: same seed ⇒ same random order; 2 cars per row, pole on Race Line spot; round-1 order = grid order.
5. Handicap option: player with −2 Heat starts with 4 Heat.

**Shift / play**
6. Shift 1→2 free; 1→3 costs 1 Heat (Engine 6→5, discard +1); 1→4 rejected.
7. Shift 2→4 with 0 Heat rejected; 4→2 with 1 Heat allowed (Engine 0).
8. Gear 3 must play exactly 3 cards; playing 2 or 4 rejected.
9. Playing a Heat card (non-cluttered) rejected; playing Stress / Speed0 / Speed5 accepted.
10. Cluttered: gear 4, hand = 2 Speed + 5 Heat → must play 2 Speed + 2 Heat; car doesn't move; gear → 1; all 4 cards in discard; no React/Slipstream/Corner/Discard; hand redrawn to 7.
11. Cluttered player in last position gets no usable Adrenaline; next player proceeds normally.

**Reveal / stress / move**
12. Speed 3+4 from progress 0 → progress 7, spot 0 if free.
13. Landing on a space with 1 car on spot 0 → spot 1.
14. Landing on a full space → first space behind with a free spot (spot closest to Race Line); passing through full spaces is free.
15. Blocked repeatedly: spaces 7 and 6 full → land on 5.
16. Stress with deck [Heat, Heat, Stress, Speed0, Speed3] → 4 cards discarded, Speed 3 added; speed = 3 (+ other cards).
17. Two Stress played → two independent flips, both resolved before Adrenaline/React.
18. Stress flip with empty deck → discard reshuffled (play area NOT included), flip continues.
19. Stress with no Speed card anywhere → contributes 0, no crash.

**Turn order / adrenaline**
20. Order = progress desc, then Race-Line spot first; order frozen for the round even if a rear car overtakes.
21. 4 players: only last car has Adrenaline. 5 players: last two. 
22. Race started with 5, 2 already finished (3 left): still last **two** get Adrenaline.
23. Adrenaline: +1 space, +1 to corner Speed, +1 Cooldown; usable before or after Boost; each once; not carried to next round.

**React**
24. Gear 1 cooldown 3: 4 Heat in hand → max 3 returned to Engine. Gear 2: 1. Gear 3/4: 0. Gear 3 + Adrenaline: 1.
25. Cooldown with no Heat in hand → unavailable.
26. Boost in gear 1, 2, 3, 4 all allowed; costs 1 Heat; deck [Stress, Speed2] → Stress discarded, +2 spaces, Speed +2.
27. Boost with 0 Heat → rejected; second Boost same turn → rejected.
28. Boost with no Speed card in deck+discard → no Heat consumed (or defined behaviour), no crash.

**Slipstream**
29. Ends in same space as another car → slipstream +2 offered.
30. Ends exactly 1 space behind a car → offered. 2 spaces behind → not offered. Car behind you only → not offered.
31. Slipstream landing on full space → blocked rule applies.
32. Slipstream does not change Speed: speed 5, slipstream crosses C1 (limit 4) → pay 1 Heat (5−4), not 3.
33. Last lap: slipstream that would reach/cross the Finish Line → not offered.
34. Already past finish → not offered.
35. Car next to a car that finished in a previous round (in Hall of Fame) → not offered (car is gone).

**Corners**
36. Speed = limit → no Heat. Speed = limit + 2 → pay 2 Heat (Engine → discard).
37. Boost counts: cards 3 + boost 2 through limit 4 → pay 1.
38. Two corners in one turn (C1 limit 4, C2 limit 5) with speed 8 → pay 4 then 3 = 7, in crossing order.
39. Spin-out at first of two corners → pay all Heat, placed before C1, C2 not checked.
40. Spin-out in gear 2 → +1 Stress in hand; in gear 3 → +2 Stress; gear → 1 afterwards.
41. Spin-out target space full → placed on the first free space further back.
42. Spin-out where the car continued past the lap line (corner C4 after 21, start at 20, speed 8, 0 Heat) → placed at progress 21 (same lap as the crossing), **not** ahead.
43. Finishing turn: crosses C4 (limit 6) with speed 16 then Finish Line with 6 Heat → spins out before C4 and is **not** finished.
44. Corners after the Finish Line on the last lap are ignored (car at 22, speed 12 crosses finish and C1 of "next lap") → no Heat.
45. Blocked back behind a Corner Line → that corner not checked (per IMPL-DECISION).

**Discard / replenish / deck**
46. Discard step: Speed cards OK; Stress, Heat, Heat-upgrade rejected.
47. Replenish: play area → discard, draw to 7; with deck empty, discard (now including play area) reshuffled.
48. Hand of 8 after spin-out Stress → no draw, no forced discard.
49. Spin-out with an empty Stress reserve → defined behaviour (recommend: unlimited, or take what's left — document).

**Finish / ranking**
50. Single finisher: rank 1, removed from track at round end; no longer blocks spots or gives slipstream; skipped in later rounds.
51. Two finishers same round: the one further past the line ranks first even if it moved second.
52. Same distance past line: Race-Line spot wins.
53. After crossing, Boost/Adrenaline still move the car further (affects ranking); no corner Heat.
54. Earlier-round finisher always ranks above later-round finisher regardless of distance.
55. Race ends only when all cars have finished; full Hall of Fame order returned.
56. Multi-lap: crossing the line on lap 1 of 2 does not finish; corners on lap 2 checked normally.
57. Full deterministic race (seeded) with scripted bots completes with no softlock for 1–6 players.
