# UX / Visual audit: existing "Chaleur" (heat/game)

Scope: what a player sees and does, at 1280x720, in local hotseat. Sources: `game/ui/*`, `game/view/*`, `game/ui/kit/*`, `game/autoload/*`, plus a scripted run of the real game. The run was a copy with a temporary autoload driver. It used Wayland at 1280x720, a 3-player race on Limoilou, 1 lap, seed 4242. The 3-player API call was there only to get richer shots, because the UI itself only offers 2 players.

Screenshots are in `docs/audit/screens/`:

| File | What it shows |
|---|---|
| `01_main_menu.png` | Main menu |
| `02_local_race_setup.png`, `02b_..._garage_on.png` | Local race setup (track, laps, garage options) |
| `03_garage_draft.png`, `03b_..._selected.png` | Garage draft market |
| `04_pass_overlay_shift.png` | Pass-device overlay at the start of the round |
| `05_shift_gears.png` | Step 1: shift gears |
| `06a_play_cards_empty.png`, `06_play_cards_selected.png` | Step 2: play cards, before and after selecting |
| `07_reveal_immediately_after_last_play.png` | Reveal banner + move happening **behind** the pass overlay |
| `09_react.png`, `10_react_with_adrenaline.png`, `17_after_boost.png` | React step (boost, adrenaline, cooldown) |
| `11_slipstream_offer.png` | Slipstream yes/no |
| `12_discard.png` | Discard step |
| `13_journal_expanded.png` | Event journal opened over the track |
| `19_after_corner_heat.png` | After an automatic corner Heat payment |
| `20_after_spinout.png` | After an automatic spin-out |
| `99_finish.png` | Finish overlay |

Not captured: Settle-Heat (needs an upgrade card with a Heat cost), Salvage overlay, blocking, and the online lobby. These are covered from code.

---

## 1. Screen inventory and player-facing controls

### 1.1 Main menu (`ui/main_menu.tscn/.gd`)
- Flame-shader title "CHALEUR" and a chrome subtitle. An animated kerb band runs along the top.
- Buttons: **Partie locale (2J)** (primary), **Lobby réseau**, **Créateur de piste**, **Quitter**.
- There are no settings (volume, fullscreen, language), no rules or tutorial, and no "continue".
- Layout: the logo sits left-center and the buttons right-center. About 60% of the screen is empty. It reads as a placeholder, not as a title screen.

### 1.2 Local race setup (`ui/local_race_setup.*`)
- Track `ItemList` with a live spline preview, a **Tours** SpinBox (1–6), garage checkboxes (**Module garage**, **Cartes régulières**, **Cartes avancées**, **Quick start**), **Démarrer** and **Retour**.
- **There is no player count and no player names.** `Game.start_local_race([])` is always called with names `["Alice","Bob"]`. The core game supports 1–6 players, so hotseat is limited to 2 anonymous players.
- No car colour choice, no start-grid display, no seed or AI options.
- Checkbox labels are low-contrast, and "Quick start" is English.

### 1.3 Garage draft (`ui/garage_draft.*`)
- Title "Construis ta voiture", "Ronde N / 3", and a status line in small grey text ("Choix de Bob — 5 cartes sur le marché").
- A market of upgrade cards in a horizontal row on the left, a full-width **Prendre cette carte** button and **Retour**.
- Summary view: per-player rows of picks and **C'est parti**.
- Issues:
  - The picker's identity is a small grey caption.
  - There is no pass-device step, although it is a public draft, so that part is fine.
  - Card effects are only available as hover tooltips.
  - The market is left-aligned, which leaves about 50% of the screen empty.
  - There is no "your picks so far" panel during the draft.
  - The auto round-advance ("Ronde terminée") is timed (2 s) with no explanation.

### 1.4 Board (`view/board.tscn` = header + track + journal + binnacle + cockpit)

| Region | Node / script | Content | Controls |
|---|---|---|---|
| Header, top-left | `PhaseLabel` | Phase name, e.g. "Choisis ton rapport" or "Réaction". Small grey 13px text, the least visible text on screen. | — |
| Header, top-right | `MenuButton`, `MusicMuteCheck`, `LobbyButton` (online) | **Menu** leaves the race **immediately with no confirmation**. **Mute** affects music only. | click |
| Header row 2 | `PlayersHud` → `PlayerChip`×N | Chips in round order. Each has a place reel ("P1..") with a flame on the leader, a seat-coloured name, "R2 · 6 HEAT" and a ▶ marker on the acting player. Names are prefixed with "…" or "·" glyphs. | none (no hover detail) |
| Center | `TrackView` | Spline track drawn on a dirt background, corner limit badges, tiny car sprites and a "recadrer" button. | pan/zoom (wheel/drag), reset button |
| Under track | `EventJournal` | One line showing the last event, French-translated and colour-coded by keyword. Click to expand a 260px history over the track. | click to toggle |
| Right column | `Binnacle` → `PlayerSidebar` | `CornerBoard` ("PROCHAIN VIRAGE 12 cases", chevrons, limit disc), `ReserveDial` (engine Heat gauge), `GearGate` (vertical lever 1–4 with Heat/cooldown marks), `PileStack` draw/discard counts, the player name, and `StatusLabel`. | the gear lever is clickable in SHIFT_GEARS only |
| Bottom band | `CockpitKerb` | Kerb stripe tinted with the acting seat's colour; it scrolls yellow/black while resolving. | — |
| Bottom-left | `CardHand` | Fanned hand of 7 cards (118x170). They lift on hover, and selected cards get a mustard outline. | click to select; click direct-play cards |
| Bottom-mid | `PlayArea` | "Cartes en jeu - <name>" with the played cards. Symbols are clickable in React/Settle; there is a speed picker on multi-speed cards. | symbol clicks, speed pick |
| Bottom-right | `ActionPanel` | Eyebrow + one-line instruction + buttons, depending on the step. | see §2 |
| Overlays | `PassOverlay`, `RevealBanner`, `SalvageOverlay`, `FinishOverlay`, `FinishReactDialog` | — | — |

### 1.5 Overlays
- **PassOverlay**: a 92% black veil. A 40px title wraps onto 5 lines: "Passez l'appareil à Alice (ne regardez pas la main des autres)". One button: **C'est bon — afficher ma main**. It says nothing about why or which step is next, and the background chips and track are dimmed but still visible.
- **RevealBanner**: a top-center banner reading "Alice révèle Speed 6 et avance". It shows for 1.4 s then fades over 0.35 s, and only for reveal lines.
- **SalvageOverlay**: pick cards from the discard (upgrade symbol).
- **FinishReactDialog**: the stock Godot ConfirmationDialog "Il te reste des réactions. Terminer quand même ?".
- **FinishOverlay**: a "Classement" list in plain text, **Rejouer**, and **"Menu (quitter réseau)"**. The network wording also appears in local games. There are no stats, no podium, and no lap times.

### 1.6 Other screens
- Online lobby (`ui/lobby*.tscn`, 753 lines): choice/host/join/session screens.
- Track editor and picker (`spline_track_editor`, 3064 lines). This is a dev tool exposed in the main menu.

---

## 2. Hotseat round: what the player sees and clicks

Rule steps follow the core rules (p. 4–7). "Auto" means the engine resolves it without input.

| # | Rule step | Engine state | What the player sees | Player input | Automatic / hidden |
|---|---|---|---|---|---|
| 0 | — | `SHIFT_GEARS`, pending = all unlocked seats | **Pass overlay** for seat 0 | "C'est bon" | — |
| 1 | Shift gears | `SHIFT_GEARS` | Phase label "Choisis ton rapport". Action panel "ÉTAPE 1 — RAPPORT / En 1 · deux crans = 1 Heat". The lever is in the **right sidebar**, away from the button. | click a notch on the lever, then **Engager** | Gear is applied only after **all** seats lock (simultaneous reveal). The double-shift Heat cost is paid then and only logged. |
| 1b | (next seat) | same | Pass overlay for the next seat | "C'est bon", lever, Engager | — |
| 2 | Play cards | `PLAY_CARDS` | "ÉTAPE 2 — CARTES / Joue 2 cartes". Hand enabled, Heat cards dimmed. If cluttered: "Main encombrée — joue tout…". | select exactly *gear* cards, **Jouer** (disabled until the selection is valid, with no message saying why) | — |
| 2b | (each seat) | same | Pass overlay, then the same step | — | — |
| 3 | Reveal & move | `PLAYER_TURN/REVEAL_MOVE` | **Nothing for the acting player.** The last card player clicks Jouer, then the engine reveals and moves the first car while the **pass overlay is up** (`07_…png`). The car tween (0.5–0.8 s) and the 1.4 s banner play behind the veil and are usually missed. | — | Stress flips (`resolves Stress -> Speed N`), speed total, movement and **blocking** (car pushed back, logged as "progress 37, spot 1") are all auto. |
| 3b | Settle Heat (upgrade cards with a Heat cost) | `SETTLE_HEAT` | "RÈGLEMENT HEAT / Paie le Heat sur la carte, ou refroidis d'abord". The player must click the flame **icon on the card**. | click the card symbol, Cooldown, **Terminer** | Unpayable debts get an auto-fallback. |
| 4 | Adrenaline | `REACT` | "RÉACTION / Ta vitesse est 4 · Adrénaline". The adrenaline button is an **unlabelled chevron icon**, with its meaning only in a hover tooltip. | icon button | Eligibility (last place / last two) is never explained. |
| 5 | React: boost, cooldown, card symbols | `REACT` | 2x2 grid of **icon-only** buttons: chevron (adrenaline), "+1 🔥1" (boost), thermometer with count (cooldown), blank spacer. Pending symbols are clickable on the played cards. **Terminer**. | buttons, symbol clicks, **Terminer** (a confirm dialog appears if options remain) | Boost flips cards until a Speed card. The flipped non-speed cards are discarded **without being shown**. A "1" just appears in the play area. |
| 6 | Slipstream | `SLIPSTREAM`, only if eligible | "ASPIRATION / Slipstream disponible (+2 cases, n'augmente pas la Spe…" (the text is truncated). | **Slipstream** / **Non** | If not eligible the step is skipped silently. No preview of where the car would land. |
| 7 | Check corner | `CHECK_CORNER` | Nothing. One journal line: "Alice paie 3 Heat au virage c11" (**internal corner id**). On a spin-out the line is red: "Bob part en tête-à-queue à c11 — rapport 1, +2 Stress" (`20_…png`). | — | Fully automatic. The car snaps or tweens back with no spin animation, no banner, and a spin-out SFX only. |
| 8 | Adrenaline cooldown | (merged into React cooldown quota) | The cooldown count includes +1 | — | Not distinguished |
| 9 | Discard | `DISCARD` | "FIN DE TOUR / Défausse optionnelle (pas Heat/Stress), puis pioche jus…" (truncated). **Passer la défausse** becomes "Défausser N cartes". | select cards, then the button | — |
| 10 | Replenish | `REPLENISH` | Nothing | — | Auto draw to 7. No draw animation. |
| → | next player in turn order | — | **Pass overlay** (if the seat differs) | — | The next player's reveal and move again happen behind the overlay. |
| end | End of round | `SHIFT_GEARS` | Log "Nouveau tour — changez de rapport". Chips reorder over a 0.64 s tween. | — | Finish ranks assigned |

**Handoff count:** with N players a round needs **3N pass overlays**: N for gears, N for cards and N for turns. That is 6 per round at 2 players and 9 at 3 players. In the physical game, steps 1 and 2 are one secret action per player.

---

## 3. Pain points, ranked by severity

### Critical: turn-structure clarity
1. **Reveal and movement are hidden behind the pass overlay.** `_handle_local_result` → `_refresh_hotseat` shows the overlay for the next seat in the same frame the engine resolves that seat's reveal and move. The 1.4 s reveal banner and the car tween run under a 92% veil (`07_…png`). The single most important moment of each turn, "how far did I go and why", is invisible.
2. **Automatic consequences are journal lines only.** Stress flips, boost flips (including discarded flipped cards), blocking, corner Heat payment, spin-out (back to the corner, gear 1, +1/+2 Stress) and the double-shift Heat cost are all **one 13px line** under the track. Each line overwrites the previous one, and there is no pause. If several happen in a row, only the last is visible. `19_…png` shows "Alice paie 3 Heat au virage c11" as the only trace of losing 3 Heat.
3. **No public reveal for other players.** The play area shows only the acting seat's cards. Opponents never see what others played, even though the cards are public once revealed in the board game, and nobody sees other cars' speed totals.
4. **Too many handoffs and no context on the handoff screen.** 3N overlays per round (§2), each a wall of text with no "Step 2/9 · Play cards · Round 4", no recap of what just happened, and no indication that the device should go to the same person twice in a row.
5. **The step indicator is nearly invisible.** `PhaseLabel` is tiny grey text in the top-left corner. The action panel eyebrow ("ÉTAPE 1 — RAPPORT") is only numbered for steps 1–2; later steps say "RÉACTION", "ASPIRATION" or "FIN DE TOUR" without a position in the 9-step sequence. Skipped steps (slipstream not eligible, corner cleared) are never shown as skipped.
6. **No explanations ("why").** Disabled **Jouer** gives no reason. Disabled boost, adrenaline and cooldown are dimmed without a reason, which lives in hover-only tooltips. Adrenaline eligibility, cooldown quota by gear and the slipstream rules are never stated in context.

### High: readability and layout at 1280x720
7. **Cars are tiny.** About 10px sprites on a track scaled to fit a 1000x400 area (`05_…png`). Seat colours are hard to tell apart, there are no name or number labels at fit zoom, and the active car is not highlighted. The camera never follows the action.
8. **Hand cards are clipped** at the bottom edge (`05`, `06`). The fan sits partly below 720px, so the stripe and symbols at the bottom of cards are cut.
9. **Truncated instructions.** Instruction labels are single-line with an ellipsis (`max_lines_visible = 1`): "n'augmente pas la Spe…", "pioche jus…". The one place the game explains the step is cut off.
10. **Icon-only action buttons** (Adrenaline, Boost, Cooldown, Direct Play) with hover-only rich tooltips. They are unusable on touch, and their meaning is not discoverable.
11. **Mixed language and jargon.** "Speed", "Heat", "Stress", "Slipstream", "Boost", "Cooldown", "Direct Play" and "Quick start" appear in French sentences. Internal ids leak ("virage c11", "progress 37, spot 1", "graine 4242"). `"chooses speed %d on %s"` is not translated, so English and a card def_id leak through.
12. **Player chips are ambiguous.** "P1/P2/P3" is the live race place, but it reads like a player number. Chip order is the round order, not the race order. Names are prefixed with stray "…" and "·" glyphs. A flame icon on P1 overlaps the badge.
13. **The gear selector is separate from its confirm button.** The lever is in the right sidebar and **Engager** is in the bottom-right panel. Nothing tells the player to click the lever first.
14. **Dimmed hand during React and Discard.** The whole hand goes grey, which reads as "disabled" even for cards that matter (`09`, `12`).
15. **The binnacle is dense and small.** Captions are about 9px uppercase grey ("PROCHAIN VIRAGE", "RÉSERVE", "PIOCHE"). The Heat dial needle is hard to read. The Stress count in the deck and the Heat count in hand are not shown.

### Medium: visual quality
16. **Very large empty areas.** The main menu, garage and finish screens look unfinished. The board background is flat. The track view letterboxes with lots of dirt.
17. **Flat, utilitarian overlays.** The pass and finish overlays use the same plain veil and title-label text. The finish screen is a text list with no podium, no stats per player (spin-outs, Heat used, slipstreams) and no celebration beyond a sound.
18. **Stock Godot dialog** for "Terminer quand même ?", which clashes with the kit.
19. **Card art is typographic only.** This is OK for speed cards, but Stress, Heat and upgrades are not distinguished at a glance beyond colour. The value a Stress card resolved to is **not shown on the card** in the play area (`11`); it still displays "+".
20. **Paper-grain overlay** sits over everything, slightly muddying text contrast.

### Medium: feedback and animation
21. **Animation inventory is thin:**
    - car slide along the spline (0.5–0.8 s, no acceleration or brake feel, cars pass through each other)
    - hand fade-in (0.22 s)
    - hover lift
    - reveal banner fade
    - chip reorder (0.64 s)
    - kerb scroll
    - **Missing:** card play/flight, card flip on reveal, Stress/boost flip, Heat cube or card moving engine↔hand, draw/discard motion, spin-out spin, blocked bump, slipstream draft trail, corner-crossing highlight, finish flag.
22. **No sequencing.** Every engine change is applied in one frame, then the UI re-renders. There is no event queue or playback timeline, so multi-step resolutions (move → corner → spin) collapse into one jump.
23. **Errors go to the status label** ("Action refusée: …", English engine text) in the tiny sidebar, which is easy to miss.

### Medium: audio
24. 9 SFX (`engine`, `fail`, `finish_line`, `podium`, `spinout`, `button`, `boost`, `slipstream`, `lever`) are triggered by **string-matching English log lines**. There is no sound for:
    - corner Heat payment
    - cooldown
    - Stress flip
    - card select / play / draw
    - shift confirmation per player
    - pass overlay
    - blocked
    - adrenaline (it shares the boost sound)

    Dynamic music exists (`autoload/music.gd`, context resolver). The Mute toggle covers music only, and there is no SFX or master volume.

### Medium: flow and safety
25. **Menu quits the race instantly**, with no confirmation and no save.
26. **No player setup** for hotseat (fixed 2 players, "Alice"/"Bob").
27. **No tutorial or rules reference** in game. There is no "?" help per step.
28. **Finish overlay says "Menu (quitter réseau)"** in local games.
29. When the engine has no pending actor, the status shows **"possible softlock"** to players. That is a debug string.

### Low
30. Garage market is left-aligned with no running list of each player's picks. Card effects are hover-only.
31. The Mute checkbox is a raw CheckBox in the header.
32. The track editor is a top-level menu entry; it is a dev tool.
33. Narrow-layout code (`_adapt_layout`) exists but is untested, and the cockpit already overflows at 720px.

---

## 4. Recommendations for the rewrite

### 4.1 Turn structure (top priority)
- **Combine steps 1+2 into one secret "Plan" screen per player** (gear lever + hand + live total). This halves handoffs to **2N per round**, or **N+1** if the turn-phase handoff is replaced by a public "table view".
- **Use a public table view for steps 3–9.** After everyone has planned, the device stays face-up. The acting player's revealed cards, speed and consequences are public information. Only React choices involving the hand (cooldown from hand, direct play) need the hand, and that can be an inline "show my hand" toggle rather than a full pass overlay.
- **Show a persistent step tracker:** a horizontal timeline of the 9 rule steps (Rapport · Cartes · Révélation · Adrénaline · Réaction · Aspiration · Virage · Défausse · Pioche). Highlight the current step, check off completed steps, grey out skipped steps with a reason ("Aspiration — aucune voiture devant"), and show "Tour 4 · Alice (2/3)".
- **Turn banner:** at the start of each player's turn, show a large seat-coloured banner ("Tour d'Alice — 2e") and move the camera to Alice's car.
- **Build an event playback queue.** The engine emits structured events (not strings): `GearShifted`, `CardsRevealed`, `StressFlipped{flipped:[...], result}`, `Moved{from,to,path}`, `Blocked{wanted,got}`, `BoostFlipped`, `CornerChecked{limit, speed, heat_paid}`, `SpunOut{back_to, stress, gear}`, `Slipstreamed`, `Finished`. The view plays them **sequentially** with animation and a caption, and holds input until playback ends, with a "skip/speed" toggle. This fixes pain points 1, 2, 21 and 22 together.
- **Explain consequences in place:**
  - corner: badge pops "Limite 3 · Vitesse 6 → −3 Heat" next to the corner, and Heat cards visibly move from the engine to discard
  - spin-out: full-width red banner, car spins back, two Stress cards fly into the hand, the gear lever slams to 1
  - Stress: flip animation on the card, then the resolved value is shown on it
- **Preview before commit (the rules stay the same):**
  - On the Plan screen, show the total speed, the next corner(s) reached with that speed and the Heat it would cost (assuming no boost or slipstream).
  - On Slipstream, show a ghost car at +2 and the corners that would be crossed.
- **Always state why something is disabled**, as inline text not only a tooltip ("Boost : déjà utilisé", "Adrénaline : réservé au dernier").

### 4.2 Layout at 1280x720
- Use three bands:
  - top: a slim header with the step tracker and player standings in race order (name, gear, Heat, position, finished flag)
  - center: the track at a larger scale, with a follow camera and zoom to the active car
  - bottom: a cockpit no taller than about 200px, so cards are fully visible (about 100x145 at 720p)
- Place action buttons **next to** the thing they act on. The gear lever goes in the cockpit beside the hand and the confirm button.
- Instruction text must wrap (2 lines max), and it should never be cut off.
- Make cars at least 28–36px at fit zoom, with seat colour, number and a name plate on hover. Add a pulse ring on the active car and ghost markers for planned moves.

### 4.3 Visuals
- Keep the existing art direction (Archivo Black + Barlow Condensed, asphalt/cardboard/red/blue/mustard, kerb motif); it is good. Apply it consistently and at larger scales.
- Design real title, setup (players 1–6, names, colours), garage and podium screens. Use shared overlay components (a themed modal instead of the Godot ConfirmationDialog).
- Use French UI terms consistently, with an optional glossary keeping the English names (Heat = Chaleur, Stress, Aspiration, Refroidissement…). Never show internal ids. Corners get human labels ("Virage 2, limite 3").
- Card faces should show a clear type icon for Heat, Stress and upgrades. A resolved Stress card shows its flipped value.

### 4.4 Animation
- Use a tween-based card system: deal and draw from the pile stack, fly hand → play area, flip on reveal, discard to the pile, and move Heat engine ↔ hand ↔ discard.
- Car motion: ease in/out per space, with brief bumps when blocked, a spin plus skid marks on spin-out, a draft trail on slipstream and a flag wave at the finish.
- All gameplay animation goes through the event queue (above). Add a global animation-speed setting.

### 4.5 Audio
- Drive SFX from typed events, not log strings. Add sounds for:
  - card select / play / flip
  - shuffle and draw
  - Heat paid (sizzle)
  - cooldown (hiss)
  - Stress (alarm)
  - corner cleared versus overspeed
  - blocked (thud)
  - pass device (chime)
  - your-turn sting
- Add separate Master / Music / SFX volume settings, and keep the dynamic music system.

### 4.6 Flow and safety
- Confirm before leaving a race, and save/restore an in-progress hotseat race (the engine state is serializable).
- Add an in-game rules help ("?" per step showing the relevant rule paragraph) and an optional guided first race.
- The finish screen should show a podium, per-player stats and **Rejouer / Nouvelle course / Menu**, with correct local wording.
- Move the track editor out of the main menu (debug flag or a separate "Outils" entry).

### 4.7 Code-quality implications for the UI
- The engine should expose **typed events** and **intent/validation APIs** (for example `validate_play(ids) -> reason`), so the UI never re-implements rules. Today `ActionPanel._play_selection_valid` duplicates `play_cards` validation.
- One `TurnPresenter` / state machine should own "who is looking at the screen" (secret vs public) and the event-playback lock. Today this is spread over `board.gd`, `_revealed_seat`, `_ui_context_key` and `_last_hand_key`.
- UI text should be keyed and localized (no regex translation of engine English, which is `journal_format.gd`).
