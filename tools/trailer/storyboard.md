# Chaleur: trailer storyboard

Source of truth for timing: `storyboard.json` (same content, machine-readable; generated values
for `start_s`, `start_frame`, `frames`). If you change a cut here, change it there too.

**Output:** `build/trailer/chaleur_trailer.mp4`, 1920x1080, 60 fps, H.264 + AAC. **80.000 s.**

## Tempo and grid

| | |
|---|---|
| Tempo | **144 BPM**, 4/4, E minor (big-beat / électro-rock, in the spirit of « Grille de départ ») |
| Beat | 0.416667 s = **exactly 25 frames** at 60 fps |
| Bar | 1.666667 s = **exactly 100 frames** = 73 500 samples at 44.1 kHz (whole-sample bar, see `tools/music/README.md`) |
| Length | **48 bars** = 192 beats = 4 800 frames = 80.000 s |
| Cue | `tools/music/songs/trailer.py`: a linear 48-bar arrangement, not a loop |

Why 144: it is the only tempo on the README list with a whole number of frames per beat at 60 fps
(150 has 24, but it is too fast for the drop and the end card) and it sits close to the game's race songs
(126 to 135). So every cut, flip and caption lands on a frame boundary with no rounding drift:
**frame = (bar − 1) × 100 + (beat − 1) × 25.**

## Arc at a glance

```
bars  1-6   COLD OPEN    grid → secret plan → first card flip         (riser bar 5, gap bar 6 b4)
bars  7-10  TITLE        CHALEUR in flames + chrome tagline           DROP bar 7
bars 11-22  HOW IT PLAYS reveal/move, boost & heat, corner, spin-out, slipstream, adrenaline
bars 23-34  DEPTH        garage, 1-6 drivers, hotseat, online, editor, music, tracks   (breakdown)
bars 35-40  CLIMAX       pack build → final lap → photo finish        (build 35, HIT 37)
bars 41-42  PODIUM       winner in flames                             HIT bar 41
bars 43-48  END CARD     title + tagline + feature line, fade         button bar 47
```

## Music sync points (bar.beat)

| Bar | Kind | What the cue does |
|---|---|---|
| 1.1 | intro | Engines idling + low pad, no drums. Fade in from black. |
| 3.1 | pulse | Muffled quarter-note kick + closed hats; the gear-lever clack lands on beat 1. |
| 5.1 | build | 2-bar riser (filtered noise + accelerating snare roll); card flips on beats 1/3/5. |
| 6.4 | gap | Hard stop on the "and" of beat 4 (half a beat of silence) before the drop. |
| **7.1** | **DROP** | **Title: impact + crash + full bass, white flash.** |
| 9.1 | accent | Chrome tagline: brass/synth stab. |
| 11.1 | section A | Full groove for the "how it plays" part. |
| 17.1 | hit | Impact on the spin-out (flash). |
| 23.1 | section B | Lighter breakdown (thinner drums, filtered bass) under the features. |
| 33.1 | re-entry | Drums come back gradually (tracks montage). |
| **35.1** | **BUILD** | 2-bar build: riser, roll, filter opening, tom fill on 36.4. |
| **37.1** | **HIT final lap** | Peak energy (section C), white flash. |
| **41.1** | **HIT podium** | Victory stinger, cymbal, synth fanfare. |
| 43.1 | end card | Resolves on the tonic: pad + main motif. |
| 47.1 | button | Final hit, then the reverb tail. |
| 49.1 | end | End of file (80.000 s), digital silence for the last 0.2 s. |

## Shots

Groups: **race** = board action, **strategy** = cards / hand / heat / garage / results,
**features** = menus, setup, hotseat, online, editor, track picker, title cards.
"b" = beat within the shot (b1 = first beat of the shot). Camera zoom factors are relative
to a full-frame capture.

| # | Bars | Beats | Start s | Group | Source | Camera | Action (on beats) | On-screen text (beat) |
|---|---|---|---|---|---|---|---|---|
| S01 | 1-2 | 8 | 0.000 | race | **new** `trailer_grid` (Orsainville, 6 cars, live `race_started`) | Tight on the grid (board camera ~2.2x), slow push-in to ~2.6x; fade from black over 2 beats | Six cars waiting; on b5 (bar 2.1) the « Départ ! » banner | « Six bolides. Une seule ligne. » (b5) |
| S02 | 3-4 | 8 | 3.333 | strategy | `plan_2p` + scripted plan | Crop on the cockpit (lever + hand), push-in 1.0→1.15 | b1 lever clacks to 3; b3, b4, b5: one card goes up per beat; b7 « Valider mon plan » | « Ton plan reste secret. » (b1) |
| S03 | 5-6 | 8 | 6.667 | strategy | `reveal_2p` (live) | Close-up on the "Cartes jouées" strip, quick push-in 1.1→1.3 | Max's cards flip on b1, b3, b5; VITESSE total on b7; riser | « Puis… tout se révèle. » (b5) |
| S04 | 7-10 | 16 | 10.000 | features | **title card** `game/trailer/title_card.tscn` mode=title | Still, slow Godot zoom 1.00→1.04 | 7.1 white flash → CHALEUR in flames (DROP); 9.1 chrome tagline slides in | CHALEUR / « Pédale su'l'coin d'la yeule » |
| S05 | 11-12 | 8 | 16.667 | race | **new** `trailer_reveal_move` (bot reveals, moves 9+) | Board follow on the moving car, ~1.6x, HUD visible | b1-b3: bot reveals 3 cards; b4: VITESSE total; b5-b8: car runs 9+ spaces | « Révèle. Fonce. » (b1) |
| S06 | 13-14 | 8 | 20.000 | strategy | `six_cars_midrace` + Booster click | Crop on the React panel + MOTEUR gauge, push-in 1.0→1.12 | b2 Booster: −1 Chaleur (MOTEUR to 0), card flip, +speed; b5-b8 the car moves | « Boost ? Ça va chauffer. » (b1) |
| S07 | 15-16 | 8 | 23.333 | race | `corner_penalty` (live) | Tight on the corner badge, car enters frame, 1.2→1.4 | Car crosses the corner line; b3 badge « Limite 7 · Vitesse 12 → −5 Chaleur » | « Trop vite au virage ? » (b1) |
| S08 | 17-18 | 8 | 26.667 | race | `spin_out` (live, reckless) | Tight on the spinning car (smoke, skid marks), pull back 1.4→1.2 | b1 spin (flash on the cut); b3 « Tête-à-queue ! » banner; b6 Stress cards into the hand | (none: the game banner speaks) |
| S09 | 19-20 | 8 | 30.000 | race | `react_slipstream` + slipstream use=true | Follow behind the lead car, 1.8x; whip-pan in | b1-b2 the +2 ghost; b3 click « Prendre l'aspiration (+2) »; b4-b6 the car slides 2 spaces | « Colle-toi. Aspire. Dépasse. » (b1) |
| S10 | 21-22 | 8 | 33.333 | race | **new** `trailer_adrenaline` (Léa last, uses Adrénaline) | Follow Léa at the back of the pack, 1.5→1.8 | b1 Adrénaline marker; b3 Léa uses it; b5-b8 she gains one extra space | « En arrière ? Adrénaline ! » (b1) |
| S11 | 23-24 | 8 | 36.667 | strategy | `garage_draft` + draft_pick | Whole screen, very slow push-in 1.0→1.03 (nothing cut) | b1-b3 hover (effect); b4 select « Régime moteur 3 »; b6 « Prendre cette carte », b6-b7 the card flies to her stable (edit in = 56) | « Garage : gonfle ton char. » (b1) |
| S12 | 25-26 | 8 | 40.000 | features | `screens_shots.tscn` setup (4→6 drivers) | Still on the driver list, push-in 1.0→1.08 | b1, b3 a driver row appears (5th, 6th); b5 bot level → Agressif; b7 « Prendre le départ » lights up | « 1 à 6 pilotes, robots compris. » (b1) |
| S13 | 27 | 4 | 43.333 | features | `hotseat_handoff` | Still on the handoff card | b1-b2 the card reads; b3 click « Je suis Léa — afficher ma main »; b4 the hand appears | « Un écran, chacun son tour. » (b1) |
| S14 | 28-29 | 8 | 45.000 | features | `online_shots.tscn` lobby (host) | Slow pan from the invite card to the driver list, 1.1x | b1-b4 remote drivers turn « Prêt » one by one; b6 « Lancer la course » lights up; b7 click | « En ligne, entre chums. » (b1) |
| S15 | 30-31 | 8 | 48.333 | features | `editor_shots.tscn` (draw + corner) | Wide on the editor, push-in 1.0→1.15 toward the corner | b1-b3 the track gets drawn; b5 add a corner, limit panel; b7 limit 3→2 | « Trace tes propres circuits. » (b1) |
| S16 | 32 | 4 | 51.667 | features | `editor_shots.tscn` Réglages, Musique list | Tight on the Musique list, still | b1 list open; b2-b3 hover Ligne droite → Paddock 74 → Reel du pilote; b4 pick | « …et choisis sa musique. » (b1) |
| S17 | 33-34 | 8 | 53.333 | features | `tracks_shots.tscn` + `user_track` + look themes | 4 plates of 2 beats, slow sideways drift, whip-pan between them | b1 Limoilou (dirt), b3 Orsainville (grass), b5 Piste d'essai (snow), b7 track manager | « Terre, gazon, neige… ta piste. » (b1) |
| S18 | 35-36 | 8 | 56.667 | race | `six_cars_midrace`, HUD hidden, bots resolving (live) | Pan along the pack from the last car to the first, 1.8x; whip-pan in | The pack moves car after car; hard cut on 37.1 | « Tout se joue maintenant. » (b5) |
| S19 | 37-38 | 8 | 60.000 | race | **new** `trailer_final_lap_live` (live `lap` event) | Tight on the start/finish line, car crosses the frame; flash in; b4.6 pull back wide; edit push-in 1.0→1.15 | b1 leader over the checkers; b2 « Dernier tour ! » banner (game stinger muted, the cue hits); b5-b8 Max storms toward the line | (none: game banner) |
| S20 | 39-40 | 8 | 63.333 | race | Limoilou 6 cars seed 42, round 8 (`trailer/tools/finish_search.gd`) | Rides with Léa, then wide on line + landing spot, snap-in at the end | b1 Léa over the line, confetti + « Léa à l'arrivée ! »; b7-b8 Inès pulls up on the same space beside her (Léa keeps the racing line: she wins) | « Au fil d'arrivée ! » (b1) |
| S21 | 41-42 | 8 | 66.667 | strategy | S20's race finished (Léa 1st, Inès 2nd, Hugo 3rd) | Whole results screen while the blocks rise; b4-b5 the stats card fades, the podium card slides to the centre, lens 1.0→1.8 | b1 HIT, blocks start rising; b5 Léa lands: confetti, her name in flames; « VICTOIRE · Léa l'emporte ! » in frame | (none) |
| S22 | 43-48 | 24 | 70.000 | features | **title card** mode=end | Still; fade to black over the last 4 beats | 43.1 CHALEUR in flames; 44.1 chrome tagline; 45.1 feature line; 47.1 button; 48.1-48.4 fade | CHALEUR / « Pédale su'l'coin d'la yeule » / « 1 à 6 pilotes · En ligne · Éditeur de circuits » |

22 shots: 9 race, 5 strategy, 8 features (2 of the features shots are title cards). Ordinary
shots run 4 or 8 beats (1.67 s / 3.33 s). The title runs 16 beats and the end card 24.

### Scenarios to add (capture side)

Add them in `game/trailer/` (debug only, never reachable from the player UI). Build them with the
existing `Scenario` API (`_new`, `with_seats`, `until`, `live`, `shot_beat`, policies) and drive the
game only with legal commands (`plan`, `boost`, `adrenaline`, `slipstream`, `draft_pick`…)
through the normal session APIs:

- `trailer_grid`: Orsainville, 6 seats (Léa + 5 bots), opened so that `race_started` plays live (« Départ ! » banner).
- `trailer_reveal_move`: a bot whose reveal moves it 9+ spaces (live, `shot_beat` = `move`).
- `trailer_adrenaline`: Léa last when plans are revealed, then in React with `adrenaline` available, and she uses it.
- `trailer_final_lap_live`: like `final_lap`, but one command before the leader's `lap` event onto the last lap.
- Photo finish (S20/S21): Limoilou, 1 lap, 6 cars, seed 42, found with `game/trailer/tools/finish_search.gd` (races where Léa, played by BotDriver like every scenario seat, wins with another car ≤ 1 space behind in the same round). Every move is a legal BotDriver command.

If bots do not reach the moment, script the humans with a policy (see `scenarios/README.md`)
rather than hunting for seeds.

## Captions (on-screen French text)

- Short, original marketing lines. **No rule text from the PDFs.**
- Rendered in Godot by the trailer title-card scene in "caption" mode (`Look.FONT_DISPLAY`, white
  on a mustard/kerb strip like the game's banners), exported with alpha and composited by ffmpeg
  `overlay`. Position: lower-left third, 96 px margins at 1080p. In: a 6-frame slide on the beat
  shown in the table. Out: cut with the shot.
- No caption on S08, S19 and S21: the game's own banners and flames carry those shots.

## Title card style (S04, S22)

Scene `game/trailer/title_card.tscn` renders the real kit widgets (no ffmpeg text):

- Background: the Limoilou board (tabletop look), blurred and darkened with a vignette, plus a slow drift.
- **Title:** `KitFlameText` with `Style.TITLE`, text « CHALEUR », `Look.FONT_DISPLAY`, about 260 px
  cap height at 1080p, `flame_height` ~120, `still = false` (force the animation even under reduced motion).
- **Tagline:** `KitChromeText.make("Pédale su'l'coin d'la yeule", ~900)` under the title, light sweep running.
- **End card only:** the feature line « 1 à 6 pilotes · En ligne · Éditeur de circuits » in
  `Look.FONT_DISPLAY` (about 40 px, `Look.TEXT`). At the bottom in small text, as on the main menu:
  « Adaptation numérique non officielle de « Heat: Pedal to the Metal » ». No date and no
  availability or platform promise.
- Strings live in `ui/text/` (Txt) per the project rules, or in a trailer-only text file under `game/trailer/`.

## Transitions

| Kind | Where | Recipe |
|---|---|---|
| Hard cut | everywhere else, always on a bar line (or beat for S17) | none |
| White flash | 7.1 (title), 17.1 (spin-out), 37.1 (final lap), 41.1 (podium) | 100% white for 2 frames, decaying over 10 |
| Whip-pan | 19.1 (slipstream), 35.1 (pack), inside S17 at b3/b5/b7 | horizontal motion blur, 6 frames each side of the cut |
| Fade from black | 1.1 | 2 beats |
| Fade to black | 48.1 | 4 beats |

## Capture notes

- Capture at **2560x1440** (`CHALEUR_SHOT_SIZE=2560x1440`; the UI holds up to that size), then
  crop and scale to 1920x1080. Push-ins up to 1.33x stay sharp. Push-ins that go further
  (board 2x+) use the board camera in Godot, not a crop.
- Capture each shot with at least 1 s of handles before and after. The edit places
  `key_action_beat` (JSON) on its beat, because the director's timing is not beat-synced.
- In the captures, set the game music to 0 (runtime bus volume) because the trailer cue replaces it.
  Keep the game SFX (card flips, gear, finish), captured by Movie Maker, as an optional layer
  mixed under the cue. Dummy audio only, and never `CHALEUR_AUDIO=1`.
- Hide first-run hints (scenarios already do). Board-only shots (S01, S18) hide the HUD at runtime.
- Any address on screen must be 203.0.113.7 or 192.168.1.42. Check the S14 frames.
