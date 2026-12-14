# Music measurements (`docs/audio/`)

Measured offline, never listened to: every number comes from
`tools/music/song_tres.py report --png docs/audio`, which decodes the shipped Oggs,
mixes each context at its `.tres` levels × `trim_db` (the same maths as `MusicDeck`)
and analyses the sum before the `Music` bus (-4 dB, then a -1 dB hard limiter).
Regenerate after any song or mix change.

## Spectrograms

`<song>_race_calm.png` and `<song>_race_tense.png`: the whole loop of the two race
mixes, left to right. Log frequency from 30 Hz (bottom) to 20 kHz (top), colour from
-90 dB (black) to 0 dB (yellow); white vertical lines are bar lines; the green line in
the top strip is the 3 s short-term loudness (0 LUFS at the top edge, rules every
10 dB). What to look for:

- **race_calm** (players deciding: plan, React, discard): darker and sparser. No kick
  or snare columns, a quiet top end (hats kept down, no 8 kHz ticking over a hollow
  mid), the harmony bed and a slow counter-line in the middle (1-2 kHz, where UI and
  card sounds also live, so it stays soft).
- **race_tense** (the turn resolving): kick columns on every beat, brighter top,
  denser vertical lines (onsets), the loudness line about 6 dB higher.
- Sections are visible as changes every 8 bars (fills at section ends, the half-time
  bridges, reel's kick-less breakdown on bars 30-31).

## Metrics (song × context)

LUFS-I: integrated (BS.1770-style gating); ST: 3 s short-term loudness; dBTP: true
peak before the bus; onsets/s: spectral-flux onset density; centroid: spectral
centroid. Targets (`CONTEXT_TARGETS`): every song plays each context at the same
integrated loudness, race_tense 6.2 dB over race_calm.

| Song | Context | LUFS-I | ST median | ST max | dBTP | onsets/s | centroid Hz |
|---|---|---|---|---|---|---|---|
| ligne_droite | menu | -16.0 | -16.2 | -14.7 | -2.9 | 5.82 | 5024 |
| ligne_droite | lobby | -18.5 | -18.7 | -17.0 | -4.8 | 3.78 | 4346 |
| ligne_droite | garage | -17.0 | -17.3 | -15.7 | -3.7 | 6.17 | 4836 |
| ligne_droite | race_calm | -21.0 | -21.2 | -19.5 | -7.5 | 3.51 | 4151 |
| ligne_droite | race_tense | -14.8 | -15.0 | -13.4 | -1.2 | 6.48 | 5286 |
| ligne_droite | final_lap | -14.0 | -14.2 | -12.5 | -0.5 | 6.37 | 5337 |
| ligne_droite | final_lap_calm | -19.0 | -19.3 | -17.4 | -5.2 | 4.59 | 4679 |
| ligne_droite | podium | -15.5 | -15.6 | -14.2 | -2.5 | 5.62 | 4734 |
| paddock_74 | menu | -16.0 | -16.1 | -14.4 | -1.7 | 5.15 | 5383 |
| paddock_74 | lobby | -18.5 | -18.5 | -17.6 | -4.6 | 5.14 | 4775 |
| paddock_74 | garage | -17.0 | -17.0 | -15.8 | -2.6 | 5.46 | 5267 |
| paddock_74 | race_calm | -21.0 | -21.1 | -20.1 | -7.3 | 3.66 | 3762 |
| paddock_74 | race_tense | -14.8 | -14.9 | -12.6 | -0.5 | 5.73 | 5292 |
| paddock_74 | final_lap | -14.0 | -14.1 | -11.7 | 0.1 | 5.61 | 5254 |
| paddock_74 | final_lap_calm | -19.0 | -19.0 | -18.0 | -5.0 | 5.26 | 4846 |
| paddock_74 | podium | -15.5 | -15.6 | -13.3 | -1.7 | 5.15 | 5097 |
| reel_du_pilote | menu | -16.0 | -16.0 | -15.1 | -3.9 | 8.61 | 3526 |
| reel_du_pilote | lobby | -18.5 | -18.4 | -17.7 | -6.8 | 8.10 | 2330 |
| reel_du_pilote | garage | -17.0 | -17.0 | -16.1 | -4.9 | 8.14 | 2653 |
| reel_du_pilote | race_calm | -21.0 | -20.9 | -20.0 | -9.2 | 4.59 | 1987 |
| reel_du_pilote | race_tense | -14.8 | -14.8 | -14.1 | -2.0 | 8.22 | 4353 |
| reel_du_pilote | final_lap | -14.0 | -14.0 | -13.3 | -1.2 | 8.24 | 4322 |
| reel_du_pilote | final_lap_calm | -19.0 | -18.9 | -18.0 | -6.8 | 6.83 | 2635 |
| reel_du_pilote | podium | -15.5 | -15.5 | -14.6 | -3.3 | 8.61 | 3433 |
| grille_de_depart | menu | -16.0 | -16.0 | -14.6 | -1.2 | 7.70 | 4713 |
| grille_de_depart | lobby | -18.5 | -18.5 | -17.3 | -4.8 | 4.73 | 3927 |
| grille_de_depart | garage | -17.0 | -17.1 | -15.5 | -2.2 | 7.47 | 4708 |
| grille_de_depart | race_calm | -21.0 | -21.0 | -19.9 | -7.6 | 4.66 | 3566 |
| grille_de_depart | race_tense | -14.8 | -14.7 | -13.7 | -1.0 | 8.16 | 4545 |
| grille_de_depart | final_lap | -14.0 | -13.9 | -12.8 | -0.3 | 8.12 | 4495 |
| grille_de_depart | final_lap_calm | -19.0 | -19.0 | -17.5 | -4.9 | 6.59 | 4141 |
| grille_de_depart | podium | -15.5 | -15.4 | -14.2 | -1.9 | 8.05 | 4448 |
| coop | menu | -16.0 | -16.0 | -14.8 | -1.5 | 5.31 | 3694 |
| coop | lobby | -18.5 | -18.6 | -17.2 | -5.7 | 5.25 | 2604 |
| coop | garage | -17.0 | -17.1 | -15.8 | -2.5 | 5.25 | 3652 |
| coop | race_calm | -21.0 | -21.2 | -19.7 | -7.6 | 5.12 | 2578 |
| coop | race_tense | -14.8 | -14.8 | -13.7 | 0.4 | 5.19 | 4264 |
| coop | final_lap | -14.0 | -14.0 | -12.8 | 1.1 | 5.19 | 4087 |
| coop | final_lap_calm | -19.0 | -19.1 | -17.7 | -4.8 | 5.19 | 3065 |
| coop | podium | -15.5 | -15.5 | -14.3 | -1.8 | 5.31 | 3384 |

Reading it:

- **Calm vs tense** (all five songs): +6.2 dB integrated, +6.1 to +6.4 dB median
  short-term; the centroid rises by 1.0 to 2.4 kHz; onset density rises 1.6 to 1.9x on
  the four synthesized songs. Coop's onsets barely move (5.12 vs 5.19/s): its single
  third-party drum loop is only turned down in race_calm, not thinned.
- **final_lap_calm** sits 5 dB under final_lap and 2 dB over race_calm, with fewer
  onsets than race_tense (the busy stems are capped).
- **Peaks**: the hottest contexts reach +1.1 dBTP (coop final_lap) before the bus, so
  -2.9 dBTP after its -4 dB; the bus limiter only acts on stinger overlaps.
- **Stingers** (not in the table): loudest 400 ms at -11 LUFS for the synthesized
  songs, -14.4 to -14.9 for coop's; over the 6 dB duck they stand 5 to 10 LU above
  the music.
