# Audio & Visual Assets Audit (legacy `heat/game`)

Scope: everything that makes sound or pixels in `/home/david/code/heat/game`, with what the rewrite in `/home/david/code/chaleur` should keep, synthesize, or restyle.
Screenshots I captured in a scratch copy under Xvfb: `docs/audit/screens/av-main-menu.png`, `av-ui-kit-demo.png`, `av-race-setup.png`, `av-board.png`, `av-board-handoff.png`.

Local tooling checked: `godot` 4.7.2, `python3` + numpy 2.5.5 + Pillow 13.0, **`ffmpeg` installed** (`/usr/sbin/ffmpeg`, with ffprobe), **`sox` not installed**, `xvfb-run` available, so headless screenshots work with `--rendering-driver opengl3`.

---

## 1. Asset inventory

### 1.1 Sound effects (`assets/sfx/`, all MP3)

| File | Dur. | Format | Mean / peak dB | Source / license |
|---|---|---|---|---|
| `engine.mp3` | 3.08 s | 44.1k st 256k | -20.9 / -0.4 | Pixabay (author not mapped per file) |
| `boost.mp3` | 1.20 s | 44.1k st 256k | -28.1 / -8.4 | Pixabay |
| `button.mp3` | 0.57 s | 44.1k st 256k | -34.3 / -5.4 | Pixabay |
| `fail.mp3` | 3.00 s | 48k st 256k | -28.4 / -7.3 | Pixabay |
| `finish-line.mp3` | 2.12 s | 44.1k st 256k | -22.2 / -7.4 | Pixabay |
| `lever.mp3` | 1.44 s | **24k** st 160k | -31.0 / -1.7 | Pixabay |
| `podium.mp3` | 15.65 s | 44.1k st 256k | -12.9 / 0.0 | Pixabay |
| `slipstream.mp3` | 1.22 s | 48k st 256k | -15.4 / -1.2 | Pixabay |
| `spinout.mp3` | 3.50 s | **24k** st 160k | -15.9 / 0.0 | Pixabay |

- License: the root `README.md` credits Pixabay authors as a group (DRAGON-STUDIO, freesound_community, PeekabooLabCreative, StudioKolomna, Tunetank, Universfield). **No per-file mapping and no source URLs**, so you can't trace provenance. The Pixabay Content License allows use in games without attribution, but it doesn't allow redistributing the files on their own.
- Quality: loudness isn't normalized. Mean levels span about 21 dB (podium -12.9 vs button -34.3), and the code applies no per-sound gain. Mixed sample rates (24k/44.1k/48k), two files at 24 kHz/160k (dull, lo-fi). The files are stereo, which is unnecessary for one-shots. MP3 also adds encoder padding/latency at the start, which is bad for UI clicks.

### 1.2 Music (`assets/music/coop/`, Ogg Vorbis q7)

| Stem id (in `coop.tres`) | File | Original | Mean / peak dB |
|---|---|---|---|
| `drums` | `drums.ogg` | Looperman 400883 "Coop Drums" | -15.3 / -1.0 |
| `synth` | `synth.ogg` | 400879 "Coop Synth" | -9.6 / -1.5 |
| `chords` | `rhodes-stabs.ogg` | 400880 "Coop Rhodes Stabs" | -21.4 / -1.8 |
| `lead` | `rhodes-line.ogg` | 400881 "Coop Rhodes Line" | -20.7 / -5.2 |
| `pad` | `pad.ogg` | 400882 "Coop Pad" | -15.9 / -3.6 |

All loops are 16.000 s, 120 BPM (8 bars), A minor, by **Antronical**, documented in `assets/music/SOURCES.md` (good provenance). Looperman terms: royalty-free in games, but **no redistribution as a standalone sample library**. If the rewrite repo is public, shipping the raw stems in git is a grey zone (it's ordinary for a game, but worth knowing). Stem trims are all 0 dB even though synth is ~11 dB hotter than the Rhodes stems, so the mix levels in `coop.tres` are compensating for raw loudness.

### 1.3 Fonts (`fonts/`, SIL OFL 1.1, `OFL.txt` present)

| Font | Use |
|---|---|
| Archivo Black Regular | display: titles, big card numbers, flame/chrome title |
| Barlow Condensed Medium | body/UI (`ThemeBuilder.BODY_FONT_PATH`) |
| Barlow Condensed Regular | shipped; not referenced by `theme_builder.gd` constants |

### 1.4 Images / icons

| Asset | Size | Used by | Notes |
|---|---|---|---|
| `assets/car.png` | 510x318 RGBA | `view/car.tscn`, `car.gd` | Flat top-down F1 silhouette: pure red body, black tyres, white number disc. Undocumented source (looks hand-made). Recoloured per player by a CPU pixel loop (`CarToken.texture_for`) that matches "reddish" pixels. Shown at **20 px long** on the board, which is barely visible (see `av-board.png`). |
| `icon.png` | 512x512 | project + Windows export | Painterly/AI-style black sports car with orange flames on a dark rounded square. Source/license undocumented. Its style clashes with the flat "printed cardboard" UI. |
| `ui/kit/icons/ph-*.svg` (12) | 256 native | card symbols (`card_symbol_visual.gd`) | Phosphor Icons, MIT, attributed in `ui/kit/README.md`. Duotone set: fire, trash, speedometer, thermometer, wind, caret-double-down, arrow-clockwise, wrench, hand-deposit, caret-circle-double-up, plus-square, check-fat-fill. Re-rasterized at runtime from SVG text (`Image.load_svg_from_string`) at 2x the display size. |
| `ui/kit/icons/recadrer.png` | 32x32 | track view "reset view" button, track editor | Undocumented source |
| `ui/kit/icons/selection.png` | 149x158 | track editor decor selection | Undocumented source |
| `/home/david/code/heat/svg/` | empty dir | none | Nothing to keep |

### 1.5 Shaders (`shaders/`, all `canvas_item`, GL Compatibility-safe)

| Shader | Purpose | Used by | Assessment |
|---|---|---|---|
| `paper_grain` | Full-screen overlay: fixed hash grain (keyed to 1920x1080 SCREEN_UV) + radial vignette, so the screen looks "printed" | `main_menu.tscn`, `board.tscn`, kit demo | Signature effect; keep. Grain is resolution-locked and darkens edges strongly (visible as a dark oval in `av-ui-kit-demo.png`). |
| `flame_text` | Burning-letters effect: fbm flame tongues rising from the glyph alpha | Main menu title "CHALEUR", 1st-place `PlayerChip` | Needs `ShadedLabel` (SubViewport rasterization). Reads as a blocky orange **extruded smear** rather than fire (`av-main-menu.png`). Low quality; replace. |
| `chrome_text` | Brushed-metal bands + moving specular sweep + emboss | Menu subtitle | OK; subtle. |
| `track_ground` | Procedural grass/dirt/sand board background in world space (fbm, veins, grit) | `data/track_ground.gd` | Good; keep. |
| `cloud_shadows` | Two drifting fbm cloud-shadow layers in world space | `track_ground.gd` | Nice ambience; keep (cheap). |
| `asphalt_grain` | World-space pixel grain on the asphalt polygon | `view/spline_track_painter.gd` | Keep. |
| `crowd_dots` | MultiMesh crowd dots: wobble, bob, breathe | `data/track_decor.gd` (bleachers) | Keep; tiny at board zoom. |
| `foliage_dots` | MultiMesh tree canopy dots swaying in a slow global wind | `track_decor.gd` | Keep. |
| `dot_disc` | Anti-aliased disc mask for MultiMesh quads | `track_decor.gd` | Utility; keep. |

---

## 2. Event → sound map (as implemented)

All SFX go through autoload `Sfx` (`autoload/sfx.gd`): one `AudioStreamPlayer` per id on the **Master bus** (there's no SFX bus), so retriggering the same id restarts and cuts the previous play. No pitch/volume randomization, no per-id gain.

| Trigger | Mechanism | Sound |
|---|---|---|
| Any `BaseButton.pressed` anywhere (menus, checkboxes, speed-pick buttons, mute toggle…) | `Sfx` hooks `get_tree().node_added` and connects every button | `button` |
| Engine log line contains `"reveals speed"` + `"moves"` | `board.gd::_append_new_logs` → `Sfx.play_for_log_line` | `engine` |
| `"boosts for"` or `"uses adrenaline"` | same | `boost` |
| `"slipstreams"` | same | `slipstream` |
| `"All gears locked"` (end of shift step) | same | `lever` |
| `"cluttered — no move"` | same | `fail` |
| `"crossed the finish line"` | same | `finish_line` |
| `"spins out at"` | same | `spinout` |
| Finish overlay first shown | `board.gd::_show_finish` | `podium` (15.6 s, stopped explicitly on leave/rematch) |

Structural problems:
- **SFX are keyed on substrings of English debug log lines** (while the UI is French). Any wording change silently breaks audio, and there's no typed event stream.
- Sounds fire **when the log line is appended**, not when the matching animation plays. A batch of lines (e.g. two players revealing) fires `engine` twice in the same frame; the single player restarts, so you hear only one.
- In hot-seat, the reveal/move and its sound happen **behind the "Passez l'appareil" overlay** (see `screens/07_reveal_immediately_after_last_play.png`), so players miss both the motion and the cue.
- Card interactions (`Card` is a `Control`, not a `BaseButton`) make no sound at all, while checkboxes and spin buttons do click.

### 2.1 Events with no audio (gaps)

Card hover / select / deselect; card played to the play area; card flip/reveal; draw / replenish hand; discard; deck reshuffle; each **gear shift** (up/down, double shift paying Heat); **Heat paid** (corner excess, double shift, upgrade costs); **cooldown** (Heat back to engine); Stress resolution flip; scrap; corner **cleared**; corner **overspeed** warning before spin-out; car **blocked** / lands behind; **lap completed** (only the final finish line has a sound); "new round"; "your turn" / turn hand-off; garage draft pick and "ready"; race start (no lights/countdown); error/invalid action; hover on interactive symbols; heat gauge reaching danger (visual pulse only); ranking reveal per position. There's also no ambience bed (crowd, distant engines).

### 2.2 Settings/mixing gaps

Only a music **mute** checkbox (labelled in English, "Mute") persisted to `user://chaleur_settings.cfg`. There's no master/SFX volume, no SFX mute, and no ducking of music under big SFX. `default_bus_layout.tres` has only Master + Music (-6 dB).

---

## 3. Dynamic music system

Files: `audio/dynamic_music_{library,song,stem,mix}.gd`, `audio/music_context_resolver.gd`, `autoload/music.gd`, `data/music/{library,coop}.tres`, test `tests/unit/test_dynamic_music.gd`.

Design:
- **Resources**: `DynamicMusicLibrary` → `DynamicMusicSong` (id, default context, default transition 0.8 s, stems, mixes) → `DynamicMusicStem` (id, stream, trim_db) and `DynamicMusicMix` (context name, per-stem linear levels 0..1, optional transition override). `validation_errors()` checks ids, missing levels, unknown stems, and loop lengths being integer multiples (anti-drift). Nicely data-driven.
- **Playback**: autoload `Music` keeps 2 "decks" (`AudioStreamPlayer` on bus `Music`), each playing an `AudioStreamSynchronized` with all stems looping in lock-step. A context change tweens per-stem volumes **in the dB domain** (`lerpf(start_db, target_db)`) over the mix's transition time. A song change crossfades decks. Re-requesting the active song keeps the playback position, so the music persists across scene changes.
- **Contexts** (9 mixes in `coop.tres`): `menu`, `lobby`, `setup`, `garage_active`, `garage_waiting`, `race_active`, `race_waiting`, `race_resolution`, `finish`. `MusicContextResolver.for_race` picks `finish` if the race is over, `race_resolution` if nobody is pending, `race_waiting` if the local player isn't pending (online) or a hot-seat hand-off is showing, else `race_active`.

| Context | drums | synth | chords | lead | pad |
|---|---|---|---|---|---|
| menu | .70 | .75 | 1.0 | .80 | .70 |
| lobby | .20 | .55 | .80 | .20 | 1.0 |
| setup | .35 | .65 | .90 | .35 | .90 |
| garage_active | .65 | .80 | .75 | .55 | .55 |
| garage_waiting | 0 | .55 | .45 | .20 | .85 |
| race_active | 1.0 | 1.0 | .65 | .90 | .35 |
| race_waiting | 0 | .65 | .45 | .20 | .85 |
| race_resolution | 1.0 | 1.0 | .80 | 1.0 | .45 |
| finish | .55 | .65 | 1.0 | 1.0 | .80 |

Quality verdict: **the architecture is good and worth porting almost as-is** (clean resources, validation, persistent position, deck crossfade, unit-tested). Weaknesses:
1. **Content is thin**: one song, made of a single 16 s / 8-bar loop per stem. Over a 30-60 min race the repetition gets fatiguing, and there's no A/B section variation.
2. Transitions aren't beat-quantized. Stems fade on arbitrary beats, so drums dropping out mid-bar sounds sloppy at 0.8 s. Lerping in dB makes fade-outs sound abrupt at the end and slow at the start; an equal-power curve in linear amplitude would be better.
3. Intensity ignores game state: last lap, being in the lead, heat near zero, and an approaching corner don't affect the mix. There are no stingers (lap, spin-out, finish) synchronized to the bar.
4. Trims are 0 dB, so loudness is balanced by the mix levels (a 0.35 synth vs 1.0 Rhodes is not what it looks like).
5. Hot-seat `race_waiting` drops the drums exactly when the next player sits down, which adds to the "nothing is happening" feel.

---

## 4. Visual design language

- **Palette** (`data/palette.gd`, "five colours, not one more"): ASPHALT `#1B1D21` (bg), INK `#17181B`, CARDBOARD `#DCD3BE`, CARDBOARD_DARK `#C8BEA8`, SMOKE `#6E6A5F`, RACE_RED `#C0392B`, FUEL_BLUE `#1F4E6B`, MUSTARD `#E8A317`. `heat_color()` ramps blue→mustard→red. The 6 team colours are red, blue, mustard, British green, plum and race white (`view/player_palette.gd` just delegates to them).
  - Rule violations: `CardSymbolVisual.SLIPSTREAM_GREEN`, `CHECK_GREEN`, `TrackColors` (green corner lines `0.2,0.85,0.35`, red start line), and the hard-coded car number colour.
  - Semantic collisions: team red = danger/heat, team blue = cooldown, team mustard = warning/selection/primary button. Red and green teams are hard to tell apart for colour-blind players, and nothing (shape or pattern) backs up the colour.
- **Typography**: Archivo Black (display, big numbers), Barlow Condensed Medium (body). Sizes from `ThemeBuilder` are HUGE 76 / XL 34 / L 22 / M 16 / S 13 / XS 11. At 1280x720 a lot of the HUD runs at 11-13 px (player chips "R1 · 6 HEAT", pile labels, card eyebrow titles), which is too small. UI language is mixed: "Mute", "HEAT", "Quick start", and "Speed" inside the French reveal banner "Alice révèle Speed 6 et avance".
- **Signature motif**: `Kerb` (slanted red/cream kerb stripes drawn in code, can scroll) on screen edges, card bottoms and separators. Strong and on-brand; keep.
- **Cards** (`ui/kit/card.gd`, 638 lines): no textures. `StyleBoxFlat` cardboard face coloured by kind (speed cream, heat red, stress mustard, upgrades), small eyebrow title, huge Archivo number auto-fitted, Phosphor symbol rows (mandatory vs optional, with interactive states inert/clickable/resolved + green check), effect caption, kerb strip at the bottom. The back is dark cardboard with one chevron. Hand is a fan; hover lifts 18 px over 0.14 s; flip is a scale-X tween. In-card speed-pick button grid for Stress/"+" cards. Clean and readable, but plain: no shadow depth change on drag, no play-to-table motion, a bland back, and the dimmed veil is a flat dark rect.
- **HUD widgets**: `HeatGauge` (segments, last one pulses in danger), "binnacle" panels (corner distance, rapport/gear gate, a reserve dial that looks like a speedometer, draw/discard piles drawn as stacks), player chips with flame shader for 1st place.
- **Board/track**: a procedural spline track with asphalt grain, kerbs, space ticks, white centreline, green corner lines with speed-limit roundels, a ground shader, cloud shadows, rocks, bleachers with animated crowd dots, and trees with swaying foliage. This is the strongest visual element of the current game (`av-race-setup.png`, `av-board.png`).
- **Cars**: a 20 px sprite tinted per player, number label kept upright, "F" + finish ring when done. Too small to read, no shadow, and the tint relies on pixel colour heuristics. Movement is a `_process` lerp of progress/spot along the spline, with no squash, trail, or per-space stepping that would let you count spaces, and no effects for spin-out, slipstream or boost.
- **Feedback animations present**: card hover lift, card flip, reveal banner (1.4 s hold + fade), player-chip tween, journal tween, heat-gauge pulse, kerb scrolling. **Missing**: card travel hand→table, heat cards moving engine↔hand/discard, gear lever motion, corner-cross check/overspeed flash, spin-out VFX, slipstream draft lines, lap counter pop, a camera that follows the active car, and a turn-phase banner/timeline.

---

## 5. Recommendations for the rewrite

### 5.1 Audio architecture

1. Have the rules engine emit **typed domain events** (`CardsPlayed`, `GearShifted{from,to,paid_heat}`, `HeatPaid{n,reason}`, `CooledDown{n}`, `Moved{from,to,spaces}`, `CornerCleared`, `CornerOverspeed{excess}`, `SpunOut`, `Slipstreamed`, `Boosted`, `LapCompleted`, `Finished{rank}`, `RoundStarted`, `TurnHandoff`…). An `AudioDirector` maps them to cues. **Never parse log strings.**
2. **Trigger sounds from the presentation timeline** (animation sequencer callbacks), not from engine state changes. Each animation step owns its cue, so sound and motion line up and nothing plays behind an overlay.
3. Buses: `Master → Music, SFX, UI, Ambience`, plus a compressor sidechain from SFX on Music for light ducking. Settings: master/music/SFX volume sliders plus mute, persisted.
4. Cues: data resources (`SfxCue{streams[], volume_db, pitch_range, max_polyphony, cooldown_ms, bus}`) played through a small **voice pool** (`AudioStreamPlayer` x N) or `AudioStreamRandomizer` for pitch/variant randomization. Normalize all assets to a target (e.g. about -16 LUFS short one-shots, peaks ≤ -1 dBFS).
5. Formats: **WAV (16-bit, 44.1k, mono) for one-shots** (no MP3 decoder padding), **OGG for music/ambience loops**. `ffmpeg` is available for conversion and loudness (`loudnorm`, `volumedetect`). sox isn't installed and isn't needed.

### 5.2 What to keep, synthesize, or drop

| Item | Decision |
|---|---|
| Dynamic music engine (song/stem/mix resources, sync stems, deck crossfade, validation) | **Keep and port.** Add bar-quantized transitions (schedule on `120 BPM` bar boundaries via `AudioServer.get_time_since_last_mix` / playback position), equal-power fades, per-stem trim calibration, an intensity parameter (last lap, leader, heat danger), and stingers. |
| Coop stems (Antronical) | **Keep** (good quality, documented license). Set trims so stems are loudness-matched. Optionally add a second section or song later. |
| Pixabay MP3 SFX | **Replace** with procedurally synthesized WAVs (consistent loudness, timbre and license; fully owned). If any are kept (e.g. podium/fanfare), re-source with per-file URL + author and normalize. |
| Fonts (Archivo Black, Barlow Condensed) + OFL | **Keep.** Consider adding Barlow Condensed SemiBold/Bold (OFL) for HUD numbers. |
| Phosphor icons (MIT) | **Keep**, but pre-import at fixed sizes (no runtime SVG re-raster) and keep `LICENSE` next to them. |
| `car.png` | **Replace** with a vector-drawn or PIL-generated top-down car: separate **body mask layer** (tinted via `modulate`) + untinted detail layer (tyres, cockpit, number roundel, highlights), drop shadow, 2.5–3x larger on screen. |
| `icon.png` | **Replace** with an icon in the game's flat language (kerb stripe + car silhouette + flame on asphalt), generated with PIL; document the provenance. |
| `recadrer.png`, `selection.png` | Replace with Phosphor equivalents (`ph-frame-corners`, `ph-selection`) for consistency and license clarity. |
| Shaders `track_ground`, `cloud_shadows`, `asphalt_grain`, `crowd_dots`, `foliage_dots`, `dot_disc`, `paper_grain`, `chrome_text` | **Keep** (port with minor cleanup; make `paper_grain` resolution-independent and soften the vignette). |
| `flame_text` + `ShadedLabel` SubViewport trick | **Drop / redo.** Use a cleaner title treatment: Archivo Black with a heat-gradient fill + a subtle animated heat-shimmer distortion, or a `GPUParticles2D`/`CPUParticles2D` ember layer behind the text. Godot 4 `Label` can take a `CanvasItemMaterial`/shader directly; check before rebuilding the SubViewport path. |

### 5.3 Procedural SFX shopping list (Python/numpy → WAV, then normalize with ffmpeg)

A single script, e.g. `tools/sfx/synth.py`, should be deterministic (seeded) and output mono 44.1k 16-bit, with 2–4 variants for frequent sounds.

| Cue | Recipe |
|---|---|
| `ui_click` / `ui_hover` | 4–8 ms filtered noise tick + short 2–3 kHz sine blip, 30 ms decay; hover quieter and higher |
| `card_hover` / `card_pick` / `card_place` / `card_flip` / `card_draw` / `shuffle` | Band-passed (1–6 kHz) noise "paper slide" with a shaped envelope; `place` adds a 120 Hz soft thump; `flip` = two fast swishes; `shuffle` = 8–12 overlapped micro-slides |
| `gear_up` / `gear_down` | Mechanical clunk: low thump (60–90 Hz decaying sine) + metallic click (inharmonic partials 1.8k/2.9k/4.3k, 40 ms), down = lower pitch |
| `engine_move(speed)` | Additive saw-ish harmonics with an RPM sweep (start ∝ gear, end ∝ speed), AM "firing" pulse at RPM/30, plus low-passed noise. Render a few speed buckets (or one rev and pitch it at runtime). Duration scaled to the movement animation. |
| `heat_pay` | Sizzle: high-passed noise with random crackle impulses + a short descending "hiss" |
| `cooldown` | Steam release: noise through a falling band-pass (4k→800 Hz) over 0.6 s |
| `boost` / `adrenaline` | Turbo spool: rising sine 300→1800 Hz + noise whoosh; adrenaline adds a heartbeat double-thump |
| `slipstream` | Whoosh: pink noise through a sweeping band-pass with stereo-pan automation (keep mono and pan in Godot) |
| `corner_clear` | Positive two-note chime (A5→E6, soft sine + 2nd harmonic) |
| `corner_overspeed` | Warning: two short square-wave beeps (~880 Hz) with low-pass |
| `spinout` | Tyre screech: FM sine (carrier 900–1400 Hz with jittery LFO) + noise, then a thud; ~1.2 s |
| `blocked` | Dull bump: low thump + short brake squeal |
| `stress_flip` | Tense "card snap" + dissonant minor-2nd blip |
| `lap_complete` | Bell ding (inharmonic decaying partials) + crowd swell burst (layered noise grains) |
| `finish_flag` / `podium` | Short major-key brass-like fanfare (detuned saws through a low-pass, C-major arpeggio, the relative major of the A-minor music, so it never clashes); podium = 3–4 s version, not 15 s |
| `turn_handoff` / `your_turn` | Gentle 3-note rising arpeggio |
| `error` | Low 150 Hz square "bonk", 120 ms |
| `race_start` | 5 start-light beeps (440 Hz) + final higher beep (880 Hz) |
| Ambience (loop) | Distant crowd murmur (filtered noise with slow amplitude modulation) + faint far-off engine passes, 20–30 s seamless loop (crossfade-looped in numpy), OGG via ffmpeg |

Music stingers (lap, finish) can be synthesized in A minor at 120 BPM to sit on top of Coop and get triggered on the next bar.

### 5.4 Visual direction for the rewrite

- **Keep** the identity: dark asphalt + printed-cardboard cards + kerb motif + paper grain + procedural track. It's coherent and distinctive.
- **Readability first**: minimum 14–16 px for any game-relevant text at 720p, numbers in Archivo, a single language (French) for every string including log/banners ("Vitesse", "Chaleur", "Muet").
- **Turn-structure visuals** (feeds the main UX goal): a persistent **phase track/timeline** across the top (Rapport → Cartes → Révélation & mouvement → Réaction → Adhérence/Slipstream → Virages → Défausse/Pioche) with the current step lit and the acting player's colour. A full-width animated banner at each step change, with a matching sound. The hot-seat hand-off should happen **before** a player's private phase, and public resolution (reveal/move) should play with no overlay over the board.
- **Cars**: bigger tokens with a team colour + team **number/shape** marker (colour-blind safe). Space-by-space stepped movement with easing and a tick sound per space, shadow, a dust/smoke puff on spin-out, draft lines on slipstream, a speed-line trail on boost, and a soft camera follow/zoom on the moving car.
- **Cards**: richer back (kerb pattern + logo), and animated travel hand → play area → discard. Heat cards should visibly fly engine ⇄ hand/discard (that makes Heat economy legible). Selection should be a raised card + mustard outline + soft glow, not only an outline. Unplayable cards get desaturated rather than a black veil.
- **Palette hygiene**: put *every* colour (slipstream green, check green, corner/start lines, car number) into the palette module. Separate **semantic** colours (danger/heat, cool, warning, success, slipstream) from **team** colours, and keep team colours out of the heat ramp hues where possible, or pair them with patterns.
- **Title/menu**: replace the flame smear with a crisp title plus ember particles or heat shimmer. Animate the kerb and add a subtle parallax car silhouette.

### 5.5 Quick fixes for whatever is ported

- `Sfx`: per-id players → a voice pool; add SFX bus and volume. `Card` clicks have no sound while checkboxes do, which is inconsistent.
- `Music._interpolate_mix`: interpolate in linear amplitude (equal-power) and quantize to bars.
- `CarToken.texture_for`: drop the CPU pixel recolour; use layered sprites + `modulate`.
- `CardSymbolVisual`: stop reading SVG source text at runtime (it breaks in exports without the `_PACKED` hack); import SVGs at needed scales.
- `paper_grain`: derive the grain cell from `SCREEN_PIXEL_SIZE` instead of a hard-coded 1920x1080.
