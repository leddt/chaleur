# Sound effects pipeline

All one-shot cues and the crowd ambience are mono 16-bit 44.1 kHz WAVs in
`game/assets/sfx/<cue>.wav`. Music stingers are in `game/assets/music/stingers/`.
The cue names are binding. The runtime registry is `game/audio/sfx_catalog.gd`.

| Script | Role |
|---|---|
| `generate.py` | Renders every synthesized cue and stinger (python3 + numpy only, deterministic, seeded per cue name), then refreshes the table below. `--only ui_click lap` renders a subset; `--report-only` just re-analyzes. |
| `import_legacy.py` | Re-imports the three v1 recordings kept because they beat a synth (needs `ffmpeg` to decode the MP3s from `/home/david/code/heat/game/assets/sfx`, which is read-only). Run `generate.py --report-only` afterwards. |
| `dsp.py`, `voices.py` | Oscillators, noise, envelopes, TPT state-variable filter, FFT filters, convolution reverb, loop crossfade; reusable voices (thump, tick, bell, chime, brass, paper slide, whoosh, screech). |
| `cues_ui.py`, `cues_race.py`, `cues_ambience.py` | One recipe per cue. |
| `mastering.py` | DC block, tail trim, edge fades, loudness target per cue, -3 dBFS peak ceiling (stingers: numpy look-ahead limiter at -1 dBFS instead). |
| `analysis.py` | Metrics used by mastering and by the table (`k_weight` approximation; `k_weight_exact`: BS.1770 biquad responses). |
| `measure_stems.py` | Music stem loudness → `trim_db` (target -18 LUFS). Default: mono downmix, approximate K-weighting (coop.tres). `--stereo`: BS.1770 proper, loop-aware, the meter `tools/music` masters with (used by `tools/music/song_tres.py`). |

## Recipes in brief

- **UI**: band-passed noise ticks + short sine blips; confirm/back are rising/falling C6–G6 / G5–C5 chimes; error is a two-step filtered square "bonk".
- **Cards**: "paper" voice (white noise through a sweeping band-pass with fibrous amplitude flutter); play/discard add a soft table thump; shuffle is 22 accelerating micro-slides + ticks.
- **Gears**: low thump + inharmonic metallic detent clicks; double shift is two clunks.
- **Heat economy**: `heat_pay` = falling high band-passed hiss + crackle pops (sizzle); `cooldown` = 5.2 kHz to 850 Hz steam band-pass + faint whistle; `stress` = card snap + A5/Bb5 minor-second square blips.
- **Race**: `boost` = turbo spool (320 Hz to 2.1 kHz) + air whoosh + blow-off; `adrenaline` = heartbeat lub-dub + rising A3–A4 saw with fifth; `slipstream` = pink-noise band-pass sweep up/down; `corner_ok` = A5–E6 chime; `corner_over` = two filtered 880 Hz square beeps; `blocked` = thud + crunch + short squeal; `lap` = inharmonic A5/E6 bell; `finish` = C-major brass arpeggio + held chord (relative major of the A-minor soundtrack); `turn_start` = A3–E4/A4 brass sting; `handoff` = soft C5–E5–G5 chimes; `plan_locked` = latch click + G4/D5 chime; `round_start` = three A4 start-light beeps then a long A5 "go".
- **Ambience** `crowd_loop`: 8 formant-filtered pink-noise "voice clusters" with syllabic and slow swell modulation, an air bed, three cheers, two distant Doppler engine passes; rendered 27 s and equal-power crossfaded into a seamless 24 s loop (Sfx sets the loop points at runtime).
- **Stingers** (`Music.play_stinger`, start on the next bar at 120 BPM): `final_lap` = rising A-minor brass arpeggio landing on a hit; `victory` = F–G–C brass lift + bell.

## Kept v1 recordings

Pixabay content from v1 (authors credited as a group in the v1 README, no per-file URL):
`car_move` (v1 `engine.mp3`, first 2.6 s), `spin_out` (v1 `spinout.mp3`, 0.05–2.9 s), `podium`
(v1 `podium.mp3`, first 7 s instead of 15.6 s). A real engine, tyre screech and celebration beat a
synth for these. They are trimmed, faded, downmixed to mono and mastered like the synth cues.
Everything else is synthesized.

## Loudness

Normalization targets the loudest 100 ms window (K-weighted, LUFS-like), which tracks
perceived loudness of short one-shots better than integrated loudness. Targets: hover -27,
light UI -22, firm UI/cards -20, game events -16, big events -14, ambience -24; peaks are capped
at -3 dBFS, so a few transient-heavy cues land slightly under their target. The two music
stingers (coop's) target -10 through a look-ahead limiter (ceiling -1 dBFS): they play over
the music, which the Music autoload ducks 6 dB under them. Fine balance happens
at runtime (per-cue `volume_db` in the catalog, bus levels in `game/audio/bus_layout.tres`).

## Analysis (generated, do not edit by hand)

<!-- table:start -->
| Cue | Source | Dur (s) | Peak dBFS | RMS dB | Max 100 ms LUFS | DC | Clipped | Loop seam |
|---|---|---|---|---|---|---|---|---|
| `adrenaline` | synth | 1.71 | -5.1 | -22.9 | -16.0 | 0.0001 | 0 | - |
| `blocked` | synth | 0.66 | -5.7 | -22.7 | -16.0 | 0.0001 | 0 | - |
| `boost` | synth | 1.39 | -5.0 | -22.6 | -14.0 | -0.0000 | 0 | - |
| `car_move` | v1 recording | 2.60 | -5.3 | -25.1 | -16.0 | -0.0000 | 0 | - |
| `card_deselect` | synth | 0.11 | -6.0 | -24.9 | -22.0 | -0.0000 | 0 | - |
| `card_discard` | synth | 0.43 | -8.6 | -25.7 | -20.0 | -0.0000 | 0 | - |
| `card_draw` | synth | 0.16 | -9.0 | -24.6 | -20.0 | -0.0000 | 0 | - |
| `card_flip` | synth | 0.11 | -7.6 | -23.1 | -20.0 | 0.0000 | 0 | - |
| `card_play` | synth | 0.40 | -10.3 | -26.8 | -20.0 | -0.0000 | 0 | - |
| `card_select` | synth | 0.07 | -8.6 | -24.8 | -22.0 | -0.0000 | 0 | - |
| `card_shuffle` | synth | 0.87 | -8.2 | -25.6 | -20.0 | 0.0000 | 0 | - |
| `cooldown` | synth | 1.14 | -7.9 | -25.7 | -16.0 | -0.0000 | 0 | - |
| `corner_ok` | synth | 1.14 | -9.4 | -25.4 | -16.0 | 0.0000 | 0 | - |
| `corner_over` | synth | 0.57 | -12.0 | -21.1 | -16.0 | 0.0000 | 0 | - |
| `crowd_loop` | synth | 24.00 | -13.0 | -26.2 | -24.0 | 0.0000 | 0 | step -3.1 dB, rms +0.2 dB |
| `finish` | synth | 2.34 | -3.0 | -21.3 | -14.1 | -0.0000 | 0 | - |
| `gear_double` | synth | 0.63 | -3.0 | -27.5 | -19.7 | -0.0000 | 0 | - |
| `gear_shift` | synth | 0.47 | -3.0 | -26.1 | -17.9 | -0.0001 | 0 | - |
| `handoff` | synth | 1.25 | -12.3 | -26.3 | -20.0 | -0.0000 | 0 | - |
| `heat_pay` | synth | 0.75 | -7.3 | -24.9 | -16.0 | -0.0000 | 0 | - |
| `lap` | synth | 1.76 | -4.7 | -22.6 | -14.0 | -0.0000 | 0 | - |
| `plan_locked` | synth | 0.91 | -7.8 | -28.4 | -20.0 | -0.0000 | 0 | - |
| `podium` | v1 recording | 7.00 | -3.4 | -17.1 | -14.0 | 0.0000 | 0 | - |
| `round_start` | synth | 2.61 | -10.7 | -20.1 | -14.0 | -0.0000 | 0 | - |
| `slipstream` | synth | 1.38 | -7.0 | -24.8 | -16.0 | -0.0000 | 0 | - |
| `spin_out` | v1 recording | 2.81 | -6.8 | -22.1 | -14.0 | -0.0000 | 0 | - |
| `stress` | synth | 0.70 | -8.2 | -22.1 | -16.0 | 0.0000 | 0 | - |
| `turn_start` | synth | 0.91 | -3.0 | -20.8 | -14.2 | -0.0000 | 0 | - |
| `ui_back` | synth | 0.50 | -12.7 | -28.4 | -22.0 | 0.0000 | 0 | - |
| `ui_click` | synth | 0.06 | -8.0 | -23.8 | -22.0 | -0.0004 | 0 | - |
| `ui_confirm` | synth | 0.58 | -12.5 | -27.8 | -20.0 | -0.0000 | 0 | - |
| `ui_error` | synth | 0.25 | -12.6 | -20.5 | -20.0 | 0.0000 | 0 | - |
| `ui_hover` | synth | 0.05 | -15.9 | -29.7 | -27.0 | -0.0000 | 0 | - |
| `final_lap` | synth (stinger) | 3.12 | -1.0 | -19.2 | -10.9 | 0.0000 | 0 | - |
| `victory` | synth (stinger) | 4.61 | -1.0 | -20.1 | -11.4 | 0.0000 | 0 | - |
<!-- table:end -->
