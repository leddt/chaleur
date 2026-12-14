# Music toolkit (`tools/music/`)

Composition toolkit for Chaleur's dynamic songs: a small sequencer, numpy/scipy synths,
a FluidSynth (General MIDI) bridge, pedalboard effects, a loop-safe renderer and an
analysis CLI. Everything is original, synthesized by our code, deterministic (seeded).

**Never play audio on this machine.** Judge by `analyze.py` numbers and the PNG
spectrograms (look at them with the image viewer tool). Godot only via `tools/godot.sh`.

```
python3 tools/music/render.py <song> [--png] [--only stem ... | --stingers-only] [--wav] [--tres]
python3 tools/music/song_tres.py build <song> | fit coop | loudness | report [--png DIR]
python3 tools/music/fix_loop.py <third-party loop.ogg>        # DC + seam click repair
python3 tools/music/analyze.py --song <song> [--png DIR] [--mix "drums=1,bass=0.5"]
python3 tools/music/analyze.py file.ogg ... [--bpm 126] [--oneshot] [--png DIR]
```
Both CLIs re-run themselves with `~/.venvs/chaleur-audio/bin/python` (numpy, scipy, mido,
pedalboard 0.9) when needed. Song modules can import any toolkit module directly.

## Song module (`songs/<song>.py`, one file per song)

```python
META = {"id": "reel", "title_fr": "…", "theme": "…", "bpm": 126, "key": "A minor",
        "bars": 16, "beats_per_bar": 4, "seed": 3,
        "default_context": "menu", "transition_s": 1.0}      # last two optional
def drums(ctx): ...  # -> (2, ctx.n) float array, exactly the loop length
STEMS = {"drums": drums, "bass": bass, ...}                  # order = stem order in the .tres
MIXES = {ctx_name: {stem: level 0..1, ...}, ...}             # all 7 contexts (+ final_lap_calm), every stem
                                                             # listed; only the balance inside a context
                                                             # matters (song_tres.py fits the loudness)
MIX_TRANSITIONS = {"podium": 2.0}                            # optional, seconds
TARGETS = {"perc": -20.0}                                    # optional per-stem LUFS (default -18)
HIGHPASS = {"perc": 40.0}                                    # optional rumble HP per stem (Hz; default 25,
                                                             # 32 for drums_full/breaks/fx/sub)
STINGERS = {"final_lap": fn, "victory": fn}                  # optional one-shots fn(ctx) -> (2, m)
```
Contexts: `menu lobby garage race_calm race_tense final_lap podium` and optionally
`final_lap_calm` (calm bed + a hint of groove; derived when absent) (see
`game/audio/README.md`). Stems start on bar 1 and loop forever; stingers start on a bar
line over the music. Names starting with `_` are scratch songs (demo, sketches).

`render.py` renders stems in parallel processes, masters each stem (loop-safe high-pass,
gain to -18 LUFS integrated, true-peak brick-wall at -1 dBFS, so every `trim_db` stays
0), encodes Ogg Vorbis q7 (bit-exact) to `game/assets/music/<id>/<stem>.ogg` and
`stinger_<name>.ogg` (stingers: loudest 400 ms at -11 LUFS: they play over final_lap,
which Music ducks 6 dB), and prints one analysis row
per stem and per MIXES context. Scratch songs write to `build/music/<id>/` only.
Reports: `build/music/<id>/report.json` (+ float `.npy` masters; `overview.png` and
`mixes.png` with `--png`). `--tres` writes `game/audio/music/<id>.tres` (then add it to
`game/audio/music/library.tres` and run `tools/godot.sh --headless --import`).

**Integration** (`song_tres.py`): `build <id>` turns the song module + its rendered Oggs into
`game/audio/music/<id>.tres`: `trim_db` measured by `tools/sfx/measure_stems.py --stereo`
(the BS.1770 meter the stems are mastered with, so trims stay within ±0.2 dB) and every
context's levels scaled by one factor (capped at 1.0) to its loudness target
(`CONTEXT_TARGETS`: race_calm -21, race_tense -14.8, final_lap -14 LUFS…, the same for every
song; table in `game/audio/README.md` "Loudness"). `fit coop` does the scaling on the
hand-written coop.tres. `loudness` writes `game/audio/music/loudness.json` (per-context LUFS
and true peak at levels × trims, checked by the GUT suite). `report --png docs/audio` prints
the markdown metrics table (LUFS, short-term, dBTP, onsets/s, centroid per song × context)
and writes race_calm / race_tense spectrograms (`docs/audio/README.md`). Then register the
song (`library.tres`, `MusicCatalog.SONGS`, `Txt.Music`) and import: `game/audio/README.md`.

Prefer a BPM giving whole-sample bars (bar samples = 10584000 / BPM in 4/4: 96, 100,
105, 112, 120, 126, 135, 140, 144, 150, 160, 168…); others work but warn.

## Modules and API

All audio is float64 at 44.1 kHz; stereo is `(2, n)`. Time is in **beats** from the
loop start. Notes before 0 or past the loop end wrap around (pickups, tails).

**`seq.py`** — `Grid(bpm, beats_per_bar)` (`beat_s bar_s bars(n) sec(b) smp(b) pos(bar, beat)`);
`Note(start, dur, pitch, vel=0.8, p={})` (`p` = per-note params: `pan`, `cents`, voice
options, `grace`, `bow`…); `Part` (list of Note) with non-mutating `shift transpose
repeat(times, period) vel(scale, add) stretch gate legato(overlap) with_p(**kw) where
window swing(amount, unit=0.25) humanize(rng, grid, ms, vel, dur, drag_ms) accent(every)
sorted span`, `+` concatenates.
Writers: `steps("X.x.o.g-1..9", pitch|[pitches], unit=0.25, vel, start)` (X 1.0, x 0.8,
o 0.45, g 0.25, digit n/9, `.` rest, `-` tie, spaces/`|` ignored);
`line("1 3 5/2 r b7'/0.5 ~/1 A4/0.5!", key, unit=1, octave=0)` (uppercase note names or
scale degrees with `#`/`b`, `'`/`,` octave, `/dur`, `~` tie, `r` rest, `!` accent, `?` soft);
`chords(["Am7", "F", "G/B"], beats_each, octave, rhythm="x..x", voiced=True, center)`;
`arp(symbols, "up|down|updown|0121", unit, beats_each, octave, octaves)`;
`arrange({"A": part, "B": part}, ["A", "A", "B"], {"A": 16, "B": 16})`.
Automation: `Curve([(beat, value), ...], "lin|exp|smooth|step")` (`.at(beats)`,
`.render(grid, n, start_beat)`); `lfo(grid, n, period_beats, lo, hi, shape)`.
`rng_for(*keys)` = deterministic generator (crc32 of strings, never `hash()`).

**`theory.py`** — `note("Bb3")`, `hz(n)`, `Key("A3", "minor")` (`degree(d|"b3", octave)
degrees triad(d, size) contains`), `SCALES` (major minor harmonic_minor dorian mixolydian
lydian phrygian major_pent minor_pent blues), `chord("Am7/G", octave)`,
`voice_lead(chords, center)`, `progression(key, [1, 6, 4, 5])`, `arpeggiate`.

**`engine.py`** — `Ctx` is passed to every stem/stinger function:
`ctx.grid ctx.n ctx.seconds ctx.bars ctx.loop_beats ctx.key ctx.seed`,
`ctx.rng(*keys)`, `ctx.silence()`, `ctx.curve(Curve)` / `ctx.lfo(...)` (per-sample over the loop),
`ctx.play(part, voice, name, legato=False, gain, pan, auto={"cutoff": Curve})` -> (2, n)
seamless loop (legato: mono line, cuts/crossfades the previous note and passes
`glide_from` so voices slide), `ctx.gm(part, **gm_options)` (FluidSynth),
`ctx.place(oneshot, beat, end=False, out=None)` (drop a riser/impact on the grid, wrapping),
`ctx.fx(x, fn)` (**loop-safe effects**: fn runs on three copies, the middle is kept, so
reverb/delay/compressor state crosses the seam). Voice protocol: `voice(nc) -> (m,) | (2, m)`
with `nc.note nc.hz nc.vel nc.gate (s) nc.rng nc.beat_s nc.t nc.glide_from nc.legato nc.p
nc.curve(name, m, default)`. Also `pan_mono`, `add_wrapped`, `wrap`, `loop_process`.

**`osc.py`** — 2x-oversampled polyBLEP `saw pulse(duty array = PWM) square`, `triangle sine
fm(freq, s, ratio, index_env, feedback) supersaw(freq, s, rng, voices, detune_cents)`,
`vibrato(freq, s, rate, depth_cents, delay, rng)`, `glide(f0, f1, s, glide_s)`,
`white colored(rng, s, slope_db_oct)`, `adsr(gate, a, d, s, r, curve)`, `perc(s, tau, attack)`,
`fit`, `n_of`, `t_axis`. `freq` may be a per-sample array everywhere.

**`recur.py`** — `svf(x, cutoff, q, "lp|hp|bp|notch|peak|ap")` TPT/ZDF state-variable filter
(cutoff/q per-sample arrays allowed; constant ones use an exactly equivalent biquad),
`svf_biquad`, `onepole`, `feedback_comb` (Karplus-Strong), `scan1/scan2` (fast exact
linear recurrences).

**`drums.py`** — `pattern({"kick": "X...x...", "chh": "x.x.", ...}, unit, vel, start,
loop_beats)` -> Part with GM drum keys (open hats choked by closed/pedal hats); `kit(levels=
{piece: gain}, kick={"decay": .5, "drive": 2}, ...)` voice. Pieces/keys: stomp 35
(podorythmie foot: floor boom + knock + board rattle, `flam`), kick 36 (pitch env + click,
`f0 f1 decay drive click`), rim 37, snare 38 (`tone snap decay`), clap 39, snare2 40,
tom_lo 41, chh 42, phh 44, tom_mid 45, ohh 46, tom_hi 48, crash 49, ride 51, ride_bell 53,
tamb 54, cowbell 56, shaker 70, spoons 75 (cuillères). Every piece takes `tune`
(semitones) and `vel`. The same Part renders on FluidSynth kits with `ctx.gm(part, drums=True, kit="jazz")`.

**`synths.py`** (factory options can be overridden per note through `note.p`) —
`sub_bass(harm, glide, drive)`, `analog_bass(wave saw|square|pulse, cutoff, env_amt, decay,
res, sub, drive, glide, keytrack)` (auto `cutoff`), `pluck_bass(decay, bright, body)`
(Karplus-Strong), `supersaw_pad(voices, detune, cutoff, res, a d s r)` (auto `cutoff`),
`strings_pad(cutoff, vib_cents, ensemble)`, `epiano(bark, decay, index)` (FM),
`clav(cutoff, decay, wah)` (auto `wah` 0..1), `organ("888000000", click, perc, perc_harm)`,
`bell(ratio, index, decay)`, `karplus(hz, s, rng, decay, bright, pick)`.

**`leads.py`** — `synth_lead(wave, detune, cutoff, res, env_amt, vib_cents, vib_rate,
vib_delay, glide, drive)` (play with `legato=True` for glides), `brass(players, spread_cents,
cutoff, bright, scoop, breath, vib_cents)` (section; `players=1` solo), `fiddle(vib_cents,
vib_rate, vib_delay, bow_noise, scoop, glide, brightness)` with per-note `p["grace"]`
(semitones of a quick grace note) and `p["bow"]` (-1 accent .. +1 swell), `pluck(wave,
cutoff, decay, res, ks)`; one-shots `riser(rng, s, f0, f1, tone_hz)`, `downlifter`, `impact`.

**`gm.py`** — FluidSynth bridge. `render(part, grid, n, program="fiddle"|int, bank, channel,
drums=False, kit="standard|room|power|electronic|tr808|jazz|brush|orchestra", cc={11: Curve |
[(beat, value)]}, bend=Curve(semitones), bend_range=2, volume=127, gain, tail_beats, sf2)`
-> seamless (2, n) loop (use via `ctx.gm`). `PROGRAMS` names the useful GM patches (violin
40, fiddle 110, accordion 21, reed_organ 20, drawbar_organ 16, clavinet 7, epiano 4,
brass_section 61, trumpet 56, trombone 57, french_horn 60, slap_bass 36, finger_bass 33,
nylon/steel/clean/dist guitars 24-30, banjo 105, orchestra_hit 55, strings 48, timpani
47…). CCs: 1 modulation (vibrato), 7 volume, 11 expression, 64 sustain, 5/65 portamento.
`build_midi`, `render_midi`, `latency`, `calibrate` are exposed for special cases.
Pitches must be integers (use `bend` for slides). Cached by content hash in
`build/music-cache/fluid/`; first call calibrates the synth latency (cached).
Timing: FluidSynth dispatches events on 64-sample blocks, so GM notes can sit up to
~1.5 ms off the grid (loop length stays sample-exact): do not phase-stack a synth layer
on a GM layer of the same sound.

**`fx.py`** — pedalboard where it is better: `board(x, *plugins)`, `eq(x, low_hz, low_db,
high_hz, high_db, peaks=[(hz, db, q)], hp_hz, lp_hz)`, `compress(x, threshold_db, ratio,
attack_ms, release_ms, makeup_db, mix)`, `limit(x, ceiling_db)`, `reverb(x, size, damping,
wet, dry, width_, predelay_ms, hp_hz)`, `pb_chorus`, `phaser`, `bitcrush`. Numpy:
`hp`, `lp` (cutoff array = automation), `duck(n, grid, kick_beats, depth_db, attack_ms,
release_beats, loop_beats=...)` (sidechain gain curve: `x * duck(...)`), `gate_pattern`,
`saturate(x, drive_db, mix, asym)`, `width`, `mono_below(x, hz)`, `haas`, `autopan`,
`chorus(x, loop_s, ...)`, `rotary(x, loop_s, rate_hz)` (Leslie), `delay(x, grid, beats,
feedback, mix, pingpong, tone_hz)` (tempo-synced), `make_ir(rng, seconds)` + `conv_reverb(x,
ir, wet)` (seeded synthetic hall, scipy FFT convolution), `snap_rate(hz, loop_s)`.
Any LFO effect must complete whole cycles per loop: pass `loop_s=ctx.seconds` or wrap the
rate with `snap_rate`. Put effects with memory inside `ctx.fx(x, lambda y: ...)`.

**`master.py`** — `master_stem`, `master_oneshot`, `encode_ogg`, `decode`, `write_wav`.
**`analysis.py`** — BS.1770 K-weighting (`k_weight`), `integrated`, `short_term`,
`momentary`, `peak_db`, `true_peak_db`, `rms_db`, `spectrum_stats` (centroid + band
shares), `onsets`, `seam(x, bar_samples)`, `stereo`, `report(x, loop, bpm)`, `mix(stems, levels, trims_db)`.
**`fix_loop.py`** — repairs a third-party loop in place: loop-safe 20 Hz high-pass (DC), the
seam jump spread over 5 ms each side, peaks kept under -1 dBFS (used once on `coop/synth.ogg`).
**`png.py`** — `spectrogram_png(path, x, bpm=, label=)`, `stack_png(path, signals, labels, bpm=)`,
`write_png`, `draw_text`.

## Reading the analysis

Columns: integrated LUFS, short-term (3 s) max, true peak dBTP, crest dB, loudness range LU,
onsets per second, spectral centroid Hz, energy share below 60 Hz / 60-250 Hz / above 8 kHz,
L/R correlation (1 = mono, < 0.3 very wide, < 0 phase trouble), seam step dB (sample jump
across the loop seam vs a typical step, <~6 dB is inaudible) and seam click dB (high-passed
energy at the seam vs the loudest of the loop's own internal bar lines; > ~+3 dB means the
seam stands out from every other bar line: check the
PNG). Mixes flag `PEAK OVER 0 dBFS` when the summed stems clip before the Music bus (-4 dB);
aim for the loudest context around -14..-16 LUFS and lower levels rather than relying on it.
Spectrogram PNGs: log frequency 30 Hz (bottom) to 20 kHz (top), -90..0 dB colours, white
bar lines, green short-term loudness strip on top (0 LUFS at the top edge, rules every 10 dB).

## Demo and performance

`songs/_demo.py` uses every instrument family, both FluidSynth paths (GM melodic + GM drum
kit), automation, ducking, loop-safe FX and both stingers; it renders to
`build/music/_demo/` only. 8 bars at 126 BPM, 6 stems + 2 stingers: about 7 s wall time on
this machine (16 cores, stems in parallel, FluidSynth cache cold), slowest stem ~4.5 s
(supersaw pad). Cost scales with note count × note length; long cymbal/bell tails and
many-voice pads are the expensive voices.

## SoundFont (pinned)

`/usr/share/soundfonts/FluidR3_GM.sf2` (Arch package `soundfont-fluid` 3.1-5, sha256
`74594e8f4250680adf590507a306655a299935343583256f3b722c48a1bc1cb0`, checked at calibration).
FluidR3 by Frank Wen, MIT licence (`/usr/share/licenses/soundfont-fluid/COPYING`): audio
rendered with it may ship in the game; credit kept in `game/assets/music/SOURCES.md`.
FluidSynth is only ever run offline to a file (`gm._fluidsynth`, always `-a file -F`).

## Linear cues (`linear.py`, `oneshots.py`)

`render.py` only makes endless loops. A cue with a start and an end (the trailer music) is a
song module with `META["linear"] = True`, rendered by

```
python3 tools/music/linear.py <song> [--png] [--only stem ...] [--sr 48000]
```
`LinearCtx` has the `Ctx` API, but its buffer is `bars + tail_bars` long, nothing wraps and
`ctx.fx` runs the effect once. Extra module names: `LEVELS` (dB per stem after each is
normalized to -18 LUFS), `HITS` (stems exported alone), `GAPS` (hard silences, beats), `ARC`
(dB automation on the whole mix), `FADE_OUT`, `TARGET_LUFS`, `CEILING_DBTP`, `CUES` (cue sheet
rows), `OUT_DIR`, `CUE_SHEET`. Output: `<id>_cue.wav` = `<id>_bed.wav` + `<id>_hits.wav`
exactly (one shared offline true-peak limiter gain curve), 24-bit PCM; `build/music/<id>/`
gets `report.json`, `bars.txt` (short-term / momentary LUFS and limiter gain reduction per
bar) and `cue.png` / `stems.png` with `--png`. `oneshots.py` synthesizes SFX-like one-shots
for such cues: `engine` / `idle_rpm` / `rev` (combustion engine, rev risers with gear
shifts), `pass_by` (doppler), `whoosh`, `reverse_cymbal`, `clack` (gear lever), `tick` (card).
Example: `songs/trailer.py` (the trailer cue, `tools/trailer/storyboard.md`).
