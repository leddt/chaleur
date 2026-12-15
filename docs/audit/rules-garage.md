# Audit: Advanced modules / Garage (authoritative spec for the Chaleur rewrite)

Sources read: `ht_rules_advanced_EN.pdf` (all 12 pages, v1.1), core rules (flip/"Speed card" definitions), and in `/home/david/code/heat/game`: `rules/upgrade_effects.gd`, `rules/card.gd`, `rules/player_state.gd`, `rules/game_engine.gd` (garage + turn sections), `data/card_*.gd`, `data/garage_*.gd`, `data/garage_deck_{basic,advanced}.tres`, all 48 `data/cards/garage/*.tres`, `data/race_options.gd`, `ui/garage_draft.gd`, `ui/local_race_setup.gd`, `ui/lobby.gd`, `tests/unit/test_garage_{draft,effects}.gd`.

The two most serious bugs (D1, D2) were reproduced. I ran a throwaway GUT test on a scratch copy of the game, and the original repo was not modified.

---

## 1. Module coverage

| Advanced-booklet module | PDF pages | Implemented? | Where / notes |
|---|---|---|---|
| **Garage Module** (draft of 3 upgrades, Regular/Advanced cards) | 2–4 | **Yes** | `RaceOptions.garage_enabled`; engine `_begin_garage` etc. |
| Garage: "Regular only" / "Advanced" deck selection | 2 | Yes | `garage_include_basic`, `garage_include_advanced` (two independent checkboxes) |
| Garage: Quick-start (random 3 Regular cards) | 3 | Yes (with deviation D9) | `garage_quick_start` |
| Legends (bots), Pro Legends | 5–6 | **No** | no code |
| Weather tokens (6) | 6–7 | **No** | no code |
| Road Conditions tokens (12: corner ±1 limit, Overheat, sector slipstream +1, heat control, weather sector) | 6–7 | **No** | no code |
| Championship System (seasons 1961/62/63, Event cards, 1-upgrade-per-race draft with last-player swap, points table, carry-over, GOAT) | 8–10 | **No** | no code |
| Sponsorship cards (one-time use symbol) + Press Corner | 10 | **No** | `ONE_TIME_USE` symbol absent from `CardSymbol.Kind` |
| Tournament Mode (hidden gear shift at reveal) | 11 | **No** | no code |

The only options in `RaceOptions` are `garage_enabled`, `garage_include_basic` (default true), `garage_include_advanced` (default false) and `garage_quick_start`. The same 4 checkboxes appear in local setup and in the online lobby, where only the host can edit them.

Design note for the rewrite: the symbol system should be built so that Road Conditions tokens (which reuse *Adjust Speed Limit*, *Slipstream boost*, *Cooldown*) and Sponsorships (which add *One-time use*) can plug in later. Model "symbol sources" (card, token, sector) separately from cards.

---

## 2. Draft procedure

### 2.1 PDF rules (p. 2–3)
- The Starting Upgrade cards (3 per player in the core game) are **removed** when the Garage module is used.
- Deck = Regular (34 cards) and/or Advanced (62 cards). For the first games the PDF recommends Regular only.
- Timing: after the cars are placed on the starting grid, and **before** drawing the 7-card starting hand (final step of setup).
- **3 rounds.** In each round, reveal `players + 3` cards face up (the market). Each player picks one card, one at a time:
  - Round 1: back to front on the grid. The last car picks first.
  - Round 2: front to back. Pole position picks first.
  - Round 3: back to front, the same as round 1.
- After each round, the leftover market cards are **discarded** (not returned to the deck). The next round's market comes from the remaining deck.
- At the end, each player shuffles their 3 upgrades into their draw deck (12 Speed + 3 Stress (track-dependent) + 3 upgrades). Then they draw 7.
- Drafted cards are public (taken from a face-up market).
- **Quick start:** shuffle all *Regular* Upgrade cards and deal 3 at random to each player. There is no market.
- Championship variant (not implemented): 1 pick per race. Market is `players + 3`. Pick order is last-to-first only. Afterwards, the last player on the grid may swap one owned upgrade with a leftover. Leftovers are shuffled back into the deck. At the end of a season, each player keeps 1 upgrade.

### 2.2 Current code
| Aspect | Code | Matches PDF? |
|---|---|---|
| Starters excluded | `include_starters := not options.garage_enabled` (game_engine.gd:70) | yes |
| Pool | `GarageDeckFactory.build_pool(basic, advanced)`: 17 basic defs ×2 = 34; 31 advanced defs ×2 = 62 | yes (counts match PDF) |
| Market size | `players.size() + 3` (`_deal_garage_market`, :188) | yes |
| Pick order | `garage_pick_order()`: `grid_order` reversed except in round 2 (:137). `grid_order[0]` = pole | yes |
| Leftovers | moved to `garage_discard`, never reused (:236) | yes |
| Picked cards | stay visible in the market, tagged with the picker's name, until the round ends. Then a 2 s reveal pause and auto-advance (`ui/garage_draft.gd` ROUND_REVEAL_SEC). The host drives the advance online | UX choice |
| After round 3 | `GARAGE_SUMMARY` phase ("Les voitures"). Locally: a "C'est parti" button. Online: each player marks ready | UX choice |
| Deck build | upgrades are added to `draw_pile`, then shuffle and draw 7 (`_begin_race_from_garage`, :293) | yes |
| Quick start | deals 3 random cards per player from the **configured pool**, which may include Advanced cards. Skips the draft and summary | deviation D9 |
| Empty pool | if both Basic and Advanced are unchecked, the market is empty and the draft soft-locks | bug D8 |

### 2.3 Spec for the rewrite
1. Setup order: place grid, then (Garage on) draft or quick-start, then build the deck (12 Speed + track Stress + 3 upgrades), shuffle, draw 7, then round 1 Shift Gears.
2. The draft state machine has states `ROUND(n, picker_index)` then `ROUND_REVEAL(n)`, repeated for n=1..3, then `SUMMARY`. The order for n=2 is front-to-back. The order for n=1 and n=3 is back-to-front.
3. Validation: at least one of Regular/Advanced must be selected (disable Start otherwise). Quick start uses **Regular only**, or the selected pool if the user explicitly opts in (label it as a house rule).
4. The pick UI must always show: the round (1/3), the pick-order strip (grid position icons with an arrow), whose pick it is, and each player's picks so far.

---

## 3. Symbol system

### 3.1 Symbol kinds

`CardSymbol.Kind` enum, in this order: HEAT=0, SCRAP=1, ADJUST_SPEED_LIMIT=2, SALVAGE=3, COOLDOWN=4, SLIPSTREAM_BOOST=5, REDUCE_STRESS=6, REFRESH=7, DIRECT_PLAY=8, ACCELERATE=9, PLUS=10.

| Symbol | PDF text (p. 4) | Mandatory? | PDF timing | Code timing / behaviour (file:line) |
|---|---|---|---|---|
| **Heat #** | Take # Heat cards from the Engine and move them to your discard. If you cannot pay, discard the upgrade and play a random Basic card from the draw deck instead ("same process as a symbol" = flip until a Speed card) | **Mandatory** | React step (any order) | Queued as a *debt* at reveal (`_apply_mandatory`, upgrade_effects.gd:102). A **SETTLE_HEAT** sub-step runs *before movement*. The player must pay any debt they can afford (`finish_settle_heat` :532). Otherwise it auto-falls back: the card goes to discard, then flip until Speed (`_fallback_heat_debt` :141). The card's speed and its PLUS symbols are withheld until it is paid. Cooldown is allowed during SETTLE_HEAT |
| **Scrap #** | Discard the top card of your draw deck # times | **Mandatory** | React step | Applied immediately at reveal, *before* PLUS flips (upgrade_effects.gd:107, :31 then :36). For Direct Play cards, applied in React. Reshuffles the discard into the draw pile if the draw pile is empty (:208) |
| **Adjust Speed Limit ±#** | If you cross Corner Lines this turn, their limit is modified by # for you ("+" = may go faster, "−" = must go slower) | **Mandatory** | whole turn (corner check, step 7) | `p.speed_limit_adjust += count` at reveal (:110). Used in `_resolve_corners` (game_engine.gd:941) for **every** corner crossed this turn |
| **PLUS (+) ×#** | Not in the symbol list. It is the core-rules "+" symbol: "resolve the symbols by following the usual process on p. 5" (flip from the draw deck until a Speed card 1–4, discarding non-Speed cards) | **Mandatory** | Reveal (step 3), before speed values are chosen | `_resolve_plus_for_card` (:69). One flip per count, at reveal, after Stress and Scrap. Idempotent via `plus_resolved_card_ids`. Each flip increments `plus_symbols_used`. Skipped while the card has an unpaid Heat debt |
| **Cooldown #** | Take up to # Heat cards from your hand and return them to the Engine | Optional | React | Added to a shared per-turn cooldown quota (`cooldown_bonus`, :200), on top of gear cooldown (G1=3, G2=1) and Adrenaline +1. Spent one card at a time with `use_cooldown`. Revoked if the card falls back (:179). `count` is clamped to ≥1 |
| **Salvage #** | Look through your discard, choose up to # cards, shuffle them into your draw deck | Optional | React | `use_symbol` SALVAGE (:258). Payload `card_ids` (0..#). Always shuffles the draw pile |
| **Slipstream boost #** | If you Slipstream in step 6, your 2 Spaces become 2+# | Optional | React (declare) → step 6 | Must be activated in React (`slipstream_bonus += count`, :232). Then `slipstream()` moves `2 + slipstream_bonus` (game_engine.gd:580). Lost if the player does not activate it before ending React (UX trap) |
| **Reduce Stress #** | You may immediately discard up to # Stress cards from your hand | Optional | React | :235. Payload `card_ids`, or auto-picks the first Stress cards in hand |
| **Refresh** | Place this card on top of your draw deck instead of discarding it in step 9 | Optional | React (declare) → step 9 | Card id is added to `refresh_card_ids`. At replenish, the card is inserted at draw index 0 (= top, `CardPile.draw_top` pops front) and then immediately redrawn by draw-to-7 (game_engine.gd:979) |
| **Direct Play** | You may play this card from your hand in the React step. It applies as if revealed in step 3, including its Speed value and its mandatory/optional icons | Optional | React | All Direct Play cards in hand are queued at React start (`queue_direct_play_from_hand` :295). `use_direct_play` (game_engine.gd:312): Heat goes to a debt; Scrap and ASL apply; Cooldown is added; the card moves immediately for its speed (:43). Code also makes these cards **unplayable in step 2** (`HeatCard.is_playable`, card.gd:56). See D3 |
| **Accelerate** | You may increase your Speed by 1 for every symbol used by you this turn (from Upgrades, Stress, Boost, etc). If you do, you must apply it for all symbols used. It counts for the corner check | Optional | React | `bonus = plus_symbols_used` *at the moment of use*. That counter only includes Stress flips, PLUS flips and Boost (:273). Once per turn (`accelerate_used`). Moves immediately and adds to `round_speed`. See D4/D5/D6 |
| One-time use | (Sponsorship) remove this card from the game in step 9 | Mandatory | step 9 | **not implemented** |

Mandatory/optional split per the PDF legend: **Mandatory = Heat, Scrap, Adjust Speed Limit** (plus One-time use for Sponsorships). Everything else is optional. In the code, `CardSymbol.is_mandatory` (card_symbol.gd:24) also counts PLUS as mandatory. That is correct, because the core "+" symbol is never optional.

### 3.2 Card properties

- **Speed values:** fixed (`speed_options` has 1 value) or a choice (Brakes 07–10, RPM 31). The PDF says to choose the value at reveal, after resolving symbols. The code makes the player choose in React (`choose_speed`, game_engine.gd:497). The move happens when the value is chosen, and React cannot end without a choice.
- Cards with `contributes_speed=false` (02, 03, 23, 29, 40, 41, 47) have no printed number. Their speed comes only from PLUS flips.
- **Extra Heat cards** (17, 48): `kind=HEAT`, `discardable=false`. They work exactly like Heat. They start in the draw deck. They can never be played in step 2 (except as cluttered-hand fillers) and can never be discarded in step 8. They can be cooled into the Engine.
- "Speed card" for any flip (Stress, PLUS, Boost, Heat fallback) means a **basic Speed 1–4 card only**. Upgrades, Heat and Stress revealed during a flip are discarded (`is_speed_card`, card.gd:39). This matches the core rules example, where a Starting Upgrade card is discarded during a Stress flip.
- All non-Heat upgrades are discardable in step 8.

---

## 4. Complete card table (data as shipped)

There are 48 definitions, each with 2 copies in its manifest. Card numbers match the PDF illustration numbers (#1 4WD, #4 Body, #8 Brakes, #11 Cooling, #14 RPM, #17 Heat, #22 Fuel, #24 Gas Pedal, #33 Suspension, #36–39 Tires, #43 Turbo, #44 Wings). **The PDF does not print card faces, so the per-card values below cannot be verified against the PDF.** Have a human spot-check them against the physical cards.

Legend: `+n` = PLUS ×n; `H n` = Heat n (mandatory); `Scr n` = Scrap n (mandatory); `ASL ±n` = Adjust Speed Limit (mandatory); `CD n` = Cooldown; `Salv n`; `Slip +n`; `RS n` = Reduce Stress; `Ref` = Refresh; `DP` = Direct Play; `Acc` = Accelerate.

### Regular (34 cards = 17 × 2), `garage_deck_basic.tres`
| id | FR title (EN category) | Speed | Heat cost | Symbols | Effect (plain English) | Notes |
|---|---|---|---|---|---|---|
| upg_01_4wd | 4 ROUES MOTRICES (4WD) | 4 | – | +1 | Speed 4, plus flip 1 card until Speed | |
| upg_02_4wd | 4WD | – (0) | – | +3 | Flip 3 times until Speed | no printed speed |
| upg_03_4wd | 4WD | – (0) | – | +1, CD 3 | Flip 1; may cool down up to 3 | |
| upg_04_bodywork | CARROSSERIE (Body) | 3 | – | RS 2 | Speed 3; may discard up to 2 Stress from hand | |
| upg_05_bodywork | Body | 5 | – | RS 1 | Speed 5; discard up to 1 Stress | |
| upg_06_bodywork | Body | 1 | – | RS 3 | Speed 1; discard up to 3 Stress | |
| upg_07_brakes | FREINS (Brakes) | 1/2/3/4 | 1 | H 1 | Pay 1 Heat; choose speed 1–4 | choice + Heat |
| upg_08_brakes | Brakes | 1/3 | – | – | Choose 1 or 3 | |
| upg_09_brakes | Brakes | 2/4 | – | – | Choose 2 or 4 | |
| upg_10_brakes | Brakes | 1/5 | – | – | Choose 1 or 5 | |
| upg_11_cooling | REFROIDISSEMENT (Cooling) | 6 | 1 | CD 1, H 1 | Speed 6; pay 1 Heat; may cool 1 | |
| upg_12_cooling | Cooling | 1 | – | CD 2 | Speed 1; may cool 2 | |
| upg_13_cooling | Cooling | 3 | – | CD 1 | Speed 3; may cool 1 | |
| upg_14_rpm | R.P.M. | 1 | – | Slip +1 | Speed 1; slipstream 3 | |
| upg_15_rpm | R.P.M. | 2 | – | Slip +2 | Speed 2; slipstream 4 | |
| upg_16_rpm | R.P.M. | 3 | – | Slip +2 | Speed 3; slipstream 4 | |
| upg_17_heat | CHALEUR (Extra Heat) | – | – | – | A Heat card that starts in the draw deck | kind HEAT, not discardable |

### Advanced (62 cards = 31 × 2), `garage_deck_advanced.tres`
| id | FR title (EN) | Speed | Heat cost | Symbols | Effect | Notes |
|---|---|---|---|---|---|---|
| upg_18_bodywork | Body | 6 | 1 | RS 3, H 1 | Speed 6; pay 1; discard up to 3 Stress | |
| upg_19_bodywork | Body | 2 | – | RS 1, Scr 2 | Speed 2; scrap 2; discard up to 1 Stress | |
| upg_20_bodywork | Body | 2 | – | RS 1, Slip +1 | Speed 2; discard 1 Stress; slipstream 3 | |
| upg_21_cooling | Cooling | 4 | – | Scr 2, CD 1 | Speed 4; scrap 2; may cool 1 | |
| upg_22_fuel | CARBURANT (Fuel) | 2 | – | Salv 2 | Speed 2; salvage up to 2 | |
| upg_23_fuel | Fuel | – (0) | – | +1, Salv 2, CD 1 | Flip 1; salvage 2; cool 1 | |
| upg_24_gas_pedal | ACCÉLÉRATEUR (Gas Pedal) | 1 | – | DP, Scr 1 | May Direct Play: +1; scrap 1 | |
| upg_25_gas_pedal | Gas Pedal | 2 | – | DP, Scr 2 | DP: +2; scrap 2 | |
| upg_26_gas_pedal | Gas Pedal | 3 | – | DP, Scr 3 | DP: +3; scrap 3 | |
| upg_27_gas_pedal | Gas Pedal | 4 | 1 | DP, H 1, CD 1 | DP: +4; pay 1; cool 1 | see D2 |
| upg_28_gas_pedal | Gas Pedal | 1 | – | DP, Scr 5, Acc | DP: +1; scrap 5; Accelerate | |
| upg_29_rpm | R.P.M. | – (0) | – | +1, Slip +3 | Flip 1; slipstream 5 | |
| upg_30_rpm | R.P.M. | 1 | 1 | H 1, Slip +3 | Speed 1; pay 1; slipstream 5 | |
| upg_31_rpm | R.P.M. | 1/2 | – | Slip +1 | Choose 1 or 2; slipstream 3 | |
| upg_32_suspension | SUSPENSION | 2 | – | RS 1, Ref | Speed 2; discard 1 Stress; may refresh | |
| upg_33_suspension | Suspension | 2 | – | CD 1, Ref | Speed 2; cool 1; refresh | |
| upg_34_suspension | Suspension | 4 | – | Ref | Speed 4; refresh | |
| upg_35_suspension | Suspension | 1 | – | Slip +1, Ref | Speed 1; slipstream 3; refresh | |
| upg_36_tyres | PNEUS (Tires) | 2 | – | CD 3, ASL −1 | Speed 2; cool 3; corner limits −1 | |
| upg_37_tyres | Tires | 1 | – | Scr 2, ASL +1 | Speed 1; scrap 2; limits +1 | |
| upg_38_tyres | Tires | 2 | – | Scr 2, ASL +1 | Speed 2; scrap 2; limits +1 | |
| upg_39_tyres | Tires | 3 | – | CD 2, ASL −1 | Speed 3; cool 2; limits −1 | |
| upg_40_tyres | Tires | – (0) | – | +1, CD 1, Slip +1, ASL +1 | Flip 1; cool 1; slip 3; limits +1 | |
| upg_41_tyres | Tires | – (0) | – | +2, ASL +2 | Flip 2; limits +2 | |
| upg_42_turbo | TURBO | 7 | 2 | H 2, CD 3 | Speed 7; pay 2; cool 3 | |
| upg_43_turbo | Turbo | 8 | 1 | H 1, Scr 6 | Speed 8; pay 1; scrap 6 | D1 (scrap not undone) |
| upg_44_wing | AILERON (Wings) | 4 | 1 | H 1, Scr 2, ASL +2 | Speed 4; pay 1; scrap 2; limits +2 | D1 |
| upg_45_wing | Wings | 3 | 1 | H 1, Scr 2, ASL +2 | Speed 3; pay 1; scrap 2; limits +2 | D1 |
| upg_46_wing | Wings | 6 | 2 | H 2, ASL +3 | Speed 6; pay 2; limits +3 | D1 (reproduced) |
| upg_47_4wd | 4WD | – (0) | – | +1, Acc | Flip 1; Accelerate | |
| upg_48_heat | Extra Heat | – | – | – | Heat card in draw deck | kind HEAT, not discardable |

Data quirks:
- No card carries two symbols of the same kind. The code's symbol uid `"%s_%d" % [card_id, kind]` (upgrade_effects.gd:204) relies on this. The rewrite should key symbols by index instead.
- No card has both PLUS and Heat, so the "PLUS waits for Heat payment" path is never reached with the current data.
- Card titles are French and stored in the data. There are no per-card English names, ids are numeric, and there is no rules text field. Effect text is generated from symbols (`CardSymbol._tooltip_body`).

---

## 5. Timing model for one turn (Garage on)

PDF model (p. 4 "Using Upgrade Cards" combined with the core turn steps):

```
3 Reveal & Move
  a. Reveal play area.
  b. Resolve "+" symbols (Stress cards, upgrade PLUS) by flipping until a Speed card.
  c. Choose the value of any multi-value Upgrade card.
  d. Sum and move.
4 Adrenaline (eligibility)
5 React (any order, all player-chosen):
  - MANDATORY: Heat (pay or fallback), Scrap, Adjust Speed Limit
  - optional: Cooldown (gear + Adrenaline + symbols), Boost (1 Heat, flip; counts as a symbol),
    Adrenaline +1, Salvage, Reduce Stress, Slipstream-boost (declared), Refresh (declared),
    Direct Play (card from hand: speed + all its symbols), Accelerate (+1 per symbol used)
6 Slipstream (2 + slipstream boosts)
7 Check Corners (limit + Adjust Speed Limit; Accelerate counts)
8 Discard
9 Replenish (Refresh cards go on top of the draw pile before drawing; One-time-use cards are removed)
```

Code model (as implemented):

```
REVEAL_MOVE  apply_reveal:
  1 Stress flips (each +1 to plus_symbols_used)
  2 per card: mandatory Heat → debt; Scrap → now; ASL → now; optionals queued; Cooldown → quota
  3 PLUS flips for cards without a debt
SETTLE_HEAT  (only if debts) pay affordable debts (forced), cooldown allowed, else auto-fallback
  → move by the sum of fixed speeds (multi-value cards count 0 for now)
REACT        choose_speed (moves), boost, adrenaline, cooldown, symbols, direct play,
             pay Direct-Play heat debts; cannot end with an unchosen speed or an affordable debt
SLIPSTREAM → CHECK_CORNER (automatic) → DISCARD → REPLENISH
```

**Recommended model for the rewrite** (same rules, clearer UX):
1. **Reveal:** flip all cards, then resolve the "+" flips automatically with animation, one per symbol. Show a counter "Symboles utilisés: n" from this point on, because Accelerate depends on it.
2. **Pay the costs**, shown as a separate visible sub-step titled "Coûts obligatoires". Keep the code's idea that Heat is settled before the move, because it avoids un-moving a car. Allow cooldown here. If Heat is unpayable, the card flips away and a basic card replaces it. Undo **all** of that card's effects (fixes D1). Apply Scrap here, *after* the "+" flips (fixes D7).
3. **Choose multi-value speeds** before the move, as the PDF orders it. Then move once by the total.
4. **React panel:** a checklist with one row per available action (each symbol, Boost, Adrenaline, Cooldown n/N, Direct Play cards). Mandatory rows are red and must be green before "Terminer". Slipstream boost and Refresh should be toggles that default ON, because they are free and optional (avoids the UX trap).
5. Slipstream, then Corners: show the effective limit `printed + ASL` on each corner crossed this turn.

The Accelerate counter has to be defined explicitly. See D4: the decision must be made once and documented in-game.

---

## 6. Discrepancies (code vs PDF)

| # | Severity | Where | PDF says | Code does | Fix for rewrite |
|---|---|---|---|---|---|
| D1 | **High** (reproduced) | `upgrade_effects.gd:178` `_revoke_card_bonuses`; `_apply_mandatory` :96 | If you cannot pay Heat, the upgrade is discarded and a random Basic card is played *instead*, so the upgrade has no effect at all | On fallback, only cooldown and pending optionals are revoked. **ASL stays applied**: upg_46 unpaid with 0 Heat still gave `speed_limit_adjust=+3`. Scrap has already happened (43, 44, 45) | Apply mandatory side-effects only once the Heat is settled, or fully revert them on fallback |
| D2 | **High** (reproduced) | `upgrade_effects.gd:43-46` `apply_direct_play`; `:141` fallback | A Direct Play card applies "as if revealed in step 3". Unpaid Heat means it is replaced by a random Basic card | The car **moves the card's speed before the Heat is paid**. With 0 Heat, upg_27 gave a free +4 (progress 1→5). Fallback then removes the card but keeps the movement and `round_speed`, and the fallback card's speed is never applied | Settle the Heat before moving for Direct Play. Fallback = move by the flipped card instead |
| D3 | **High** | `card.gd:56-60` `is_playable`; `play_cards` cluttered logic | "You **may** play this card from your hand in the React step" is an extra permission. The cards are not marked unplayable in step 2 | Direct Play cards can **never** be played in step 2. They count as unplayable, which can force a cluttered hand (e.g. hand = 3 Gas Pedals + Heat in 4th gear) | Allow normal play in step 2 and Direct Play in React |
| D4 | **High (rules interpretation)** | `upgrade_effects.gd:273-281`; counter at :21, :87, game_engine.gd:451 | "+1 Speed for **every symbol used by you this turn** (from Upgrades, Stress, Boost, etc.)" | Counts only "+"-type flips (Stress, PLUS, Boost). Heat, Scrap, ASL, Cooldown, Salvage, Slipstream boost, Reduce Stress, Refresh, Direct Play and the Accelerate icon itself are **not** counted. A test named `accelerate_all_or_nothing_plus_only` locks this in | Decide and document it. The literal PDF reading counts every symbol icon resolved or used this turn, including mandatory ones. Recommended: count every symbol icon resolved (one per icon, not per #), plus Stress cards and Boost. Check this against the official FAQ before implementing |
| D5 | Medium | `upgrade_effects.gd:277` | "If you do, you must increase it for **all** symbols used" | The bonus is a snapshot at the moment of use. Symbols used *after* Accelerate in the same React (e.g. Boost, Direct Play) do not add | Either recompute the bonus until React ends, or apply Accelerate at React end (preferred: finalise when "Terminer" is pressed) |
| D6 | Medium | `upgrade_effects.gd:274` `accelerate_used` | Each Accelerate icon is its own optional symbol | A second Accelerate (e.g. upg_28 Direct-Played + upg_47) is rejected: "Accelerate already used" | Decide. The PDF implies each icon applies separately |
| D7 | Medium | `upgrade_effects.gd:31` then `:36` | Reveal: resolve the "+" symbols first. Scrap is a React-step mandatory symbol | Scrap is executed at reveal **before** the PLUS flips, which changes which cards the flips hit | Order: "+" flips, then Scrap |
| D8 | Medium | `game_engine.gd:153`, `local_race_setup.gd:80`, `lobby.gd:347` | n/a | Garage on with Basic and Advanced both unchecked gives an empty pool and a soft-locked draft (no card to pick) | Validate the options |
| D9 | Low | `game_engine.gd:173` `_garage_quick_start` | Quick start uses all **Regular** cards | Uses the configured pool, which may include Advanced | Regular only, or label it as a house rule |
| D10 | Low | `game_engine.gd:769-797`, `:521` | Heat is a React-step cost, so a player may Boost first and then fail to pay | Heat must be settled before the move. Affordable debts are forced | Keep it (clearer), but note it as an intentional simplification |
| D11 | Low | `game_engine.gd:497` `choose_speed` | Choose multi-value speeds at reveal, before React | Chosen in React; the move happens on choice | Choose before the move (UX) |
| D12 | Low | `upgrade_effects.gd:232`, `game_engine.gd:571` | Slipstream boost applies "if you choose to Slipstream" | Must be activated manually in React. If the player forgets, it is lost | Auto-apply at the Slipstream step |
| D13 | Low | `upgrade_effects.gd:21` | – | `plus_symbols_used` is incremented for Stress even when the flip returns null (empty deck) | Count only symbols actually resolved |
| D14 | Low | test `test_heat_fallback_does_not_count_for_accelerate` | The fallback is played "by following the same process as when you play a symbol" | The fallback flip is not counted as a symbol | Ambiguous. Keep it uncounted and document it |
| D15 | Info | `upgrade_effects.gd:204` | – | Symbol uid collides if a card has two icons of the same kind (none do today) | Index-based ids |
| D16 | Info | `card_symbol.gd` | One-time use (Sponsorship) | Not present | Add it when Championship is implemented |

Verified correct: market size, pick order (back/front/back), leftover discard, starter removal, pool counts (34/62), Heat upgrades being non-discardable, Refresh going on top of the draw pile before replenishing, Cooldown quota stacking with gear and Adrenaline, the ASL sign convention, Accelerate counting for corners, and flips skipping upgrade cards.

---

## 7. Test scenarios for the rewrite (garage module)

Draft
1. 2 players, Regular only: market = 5 cards. Round 1 picker = last on the grid. After 2 picks, the 3 leftovers go to the garage discard. Round 2 market has 5 *new* cards and the pole picks first. Round 3: last picks first.
2. 6 players, Regular only (34): three markets of 9 use 27 cards, and no market is short.
3. 1 player: market = 4. Picker order is trivially that player. 3 rounds give 3 upgrades.
4. A player cannot pick twice in a round, cannot pick out of turn, and cannot pick a card already claimed.
5. After the draft, each draw deck holds 12 Speed + track Stress + 3 upgrades and **no** starter upgrades. Hand = 7 after drawing.
6. Quick start: each player has exactly 3 distinct Regular cards, there is no draft or summary phase, and no Advanced card appears unless the house option is on.
7. Garage on with both pools off: Start is disabled or rejected (no soft-lock).
8. A state codec round-trip in the middle of round 2 keeps the market, claims, picker index and drafted cards.

Symbols, reveal and settle
9. upg_01 (4 + "+1"), draw = [Heat, Stress, speed_3]: Heat and Stress are discarded, speed_3 joins the play area, and total = 7. Symbols-used counter = 1.
10. upg_02 (+3) with draw = [s1, upg_x, s2, s4]: the upgrade is discarded and the speeds 1, 2, 4 are flipped, total 7.
11. upg_07 Brakes with 1 Heat in the Engine: the player must pay (cannot skip). Choose 3, total 3, Engine 0.
12. upg_07 with 0 Heat in the Engine, 1 Heat in hand, gear 1: cooldown 1 during settle, then pay, then OK.
13. upg_07 with 0 Heat and no cooldown possible: fallback. The card goes to discard, then flip until Speed. The speed equals the flipped card and no Accelerate count is added (per D14).
14. **D1 regression:** upg_46 Wings unpaid (0 Heat): ASL must be 0 after the fallback, and a corner check uses the printed limit.
15. **D1 regression:** upg_43 Turbo unpaid: the Scrap 6 must *not* have discarded draw cards (or document the chosen behaviour).
16. **D7:** upg_21 (Scrap 2) + upg_03 (+1) played together, draw = [s4, s1, s2]: the "+" flips s4 first, then Scrap discards s1 and s2.
17. Tires upg_37 (ASL +1) at a limit-3 corner with speed 4: no Heat is paid.
18. Tires upg_36 (ASL −1) at a limit-3 corner with speed 3: pay 1 Heat. Two corners crossed in one turn: −1 applies to both.

React
19. Cooldown stacking: gear 1 (3) + upg_03 (CD 3) + Adrenaline (1) = a quota of 7, capped by the Heat cards in hand.
20. Reduce Stress 2 with 3 Stress in hand: exactly 2 are discarded, chosen by the player. Choosing a non-Stress card is rejected.
21. Salvage 2: pick 2 from the discard. They end up in the draw pile and the pile is shuffled. Picking 3 is rejected. Picking 0 is allowed.
22. Slipstream boost: upg_15 + slipstream gives 4 spaces. Without slipstreaming, no effect. With D12 auto-apply, the player is not required to activate it in React.
23. Refresh: upg_34 used, and after replenish the card is in hand (or on top of the draw pile if the hand is full). Not used: it ends in the discard.
24. Direct Play: upg_24 played in React moves +1 and Scrap 1 happens. Speed counts for the corner check.
25. **D2 regression:** upg_27 Direct Play with 0 Heat in the Engine. The car must not move +4. Instead it moves by the flipped fallback card, and upg_27 ends in the discard.
26. **D3:** upg_25 can be played in step 2 as a normal card (speed 2, Scrap 2 at reveal). A hand with only Gas Pedals + Heat is **not** cluttered.
27. Accelerate (upg_47) with 1 Stress played + its own "+1" + Boost. Count per the chosen D4 definition (plus-only: 3; literal: icons + Stress + Boost). It is all-or-nothing and counts toward the corner check.
28. **D5:** Accelerate used, then Boost: the final speed includes +1 for the Boost too (or Accelerate is finalised at the end of React).
29. **D6:** upg_47 revealed + upg_28 Direct Played: two Accelerate icons, behaviour per the decision.
30. Extra Heat card (upg_17) in hand: it cannot be played in step 2 unless the hand is cluttered, cannot be discarded in step 8, can be cooled into the Engine, and is then usable to pay costs.
31. A Heat upgrade revealed during a "+" flip is discarded like a normal Heat card. It never counts as a Speed card.
32. A multi-value card (upg_31) cannot end React or the reveal without a value. An invalid value (3) is rejected.
33. Cluttered hand with upgrades in play: no move, all upgrade symbols are ignored, and the upgrades are discarded.
34. Spin-out after Accelerate: the Accelerate speed counted toward the excess, and the Stress penalty is applied per gear.
