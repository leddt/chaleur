# Music sources

| Song (folder) | Origin | Ownership |
| --- | --- | --- |
| `ligne_droite/` « Ligne droite » (main theme) | original, `tools/music/songs/ligne_droite.py` | ours (FluidR3_GM snare layer, MIT) |
| `paddock_74/` « Paddock 74 » | original, `tools/music/songs/paddock_74.py` | ours (FluidR3_GM parts, MIT) |
| `reel_du_pilote/` « Reel du pilote » | original, `tools/music/songs/reel_du_pilote.py` | ours (FluidR3_GM parts, MIT) |
| `grille_de_depart/` « Grille de départ » | original, `tools/music/songs/grille_de_depart.py` | ours (FluidR3_GM parts, MIT) |
| `coop/` « Coop » | Antronical loops (Looperman), below | royalty-free licence, below |

## Coop dynamic soundtrack

The five source loops were created by **Antronical** and downloaded from
Looperman on 2026-08-31. Each source is 16 seconds, 120 BPM, stereo PCM WAV at
44.1 kHz. The melodic loops are in A minor and were published as a compatible
set.

| In-game stem | Original file | Source |
| --- | --- | --- |
| `coop/drums.ogg` | `looperman-l-1098170-0400883-coop-drums.wav` | [Coop Drums](https://www.looperman.com/loops/detail/400883/coop-drums-free-120bpm-electronic-drum-loop) |
| `coop/synth.ogg` | `looperman-l-1098170-0400879-coop-synth.wav` | [Coop Synth](https://www.looperman.com/loops/detail/400879/coop-synth-free-120bpm-pop-synth-loop) |
| `coop/rhodes-stabs.ogg` | `looperman-l-1098170-0400880-coop-rhodes-stabs.wav` | [Coop Rhodes Stabs](https://www.looperman.com/loops/detail/400880/coop-rhodes-stabs-free-120bpm-rnb-rhodes-piano-loop) |
| `coop/rhodes-line.ogg` | `looperman-l-1098170-0400881-coop-rhodes-line.wav` | [Coop Rhodes Line](https://www.looperman.com/loops/detail/400881/coop-rhodes-line-free-120bpm-rnb-rhodes-piano-loop) |
| `coop/pad.ogg` | `looperman-l-1098170-0400882-coop-pad.wav` | [Coop Pad](https://www.looperman.com/loops/detail/400882/coop-pad-free-120bpm-weird-synth-loop) |

The WAV files were converted to Ogg Vorbis quality 7 for the game. No tempo,
pitch or musical-content changes were made. `coop/synth.ogg` was later repaired
by `tools/music/fix_loop.py` (2026-12): a 20 Hz high-pass removed its DC offset
(-0.2 / -0.25), the jump at the loop seam was smoothed over 5 ms and the level
lowered 2 dB to keep peaks under -1 dBFS (trim re-measured).

Looperman describes these loops as royalty-free for commercial and
non-commercial derivative works. Its license specifically permits registered
users to incorporate loops into new compositions used in computer games. The
loops may not be redistributed as a standalone sample library. See the
[Looperman Terms and Conditions](https://www.looperman.com/help/terms), section
“Rights Granted By You When You Upload Content To The Loops Area”.

The author asks users to share a link to work made with the loops. Attribution
is included in the project README even though the sample pages phrase it as a
request rather than a license condition.

## Stingers

`stingers/final_lap.wav` and `stingers/victory.wav` are synthesized by
`tools/sfx/generate.py` (owned, no third-party content). They are written in A
minor / C major at 120 BPM so they sit on top of the Coop stems when started on
a bar line (mastered through a limiter to stand out over the ducked music).

## Synthesized songs (`tools/music/`)

Songs rendered by `tools/music/render.py` (one module per song in
`tools/music/songs/`) are original compositions synthesized by our own code
(numpy/scipy synthesis, deterministic and seeded); no downloaded loops or
recordings. Some parts are rendered offline with FluidSynth from the
**FluidR3_GM** General MIDI SoundFont (`/usr/share/soundfonts/FluidR3_GM.sf2`,
Arch package `soundfont-fluid` 3.1-5, sha256 `74594e8f…bc1cb0`):

> Copyright (c) 2000-2002, 2008 Frank Wen. Released under the MIT licence
> (permission to use, copy, modify, merge, publish, distribute, sublicense
> and/or sell, provided the copyright and permission notice are included).

Audio rendered with the SoundFont is our work and may ship with the game; this
notice credits the SoundFont. Effects use Spotify's pedalboard library (GPLv3,
a build-time tool only: nothing of it ships).

The four songs above (« Ligne droite », « Paddock 74 », « Reel du pilote »,
« Grille de départ ») are such original compositions, written for Chaleur and
owned by the project: every note, sound and effect comes from the song module
and the toolkit (no samples, loops or recordings from elsewhere, no imitation
of an existing song). Each folder holds the looping stems and two stingers
(`stinger_final_lap.ogg`, `stinger_victory.ogg`); the build metadata (tempo,
key, mixes) stays in the song module, which `tools/music/song_tres.py` turns
into `game/audio/music/<id>.tres`.
