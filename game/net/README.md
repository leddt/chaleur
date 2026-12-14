# `net/` — online play (autoload `Net`)

Host-authoritative online play (DESIGN §8). Layering: `net → session, core`
(the Session never references `Net`). Screens use `Net` for the **lobby**
and `Session` for the **match** (exactly as offline). All player-facing
text: `Txt.Net` (`ui/text/txt_net.gd`) and `Txt.reason`.

| File | Role |
|---|---|
| `net.gd` (autoload `Net`) | lobby API, share hints (extends `net_link.gd`) |
| `net_link.gd` | signals, state, host / join / leave (direct or noray), roles |
| `net_transport.gd` | one ENet endpoint, polled manually, Dictionary messages |
| `net_protocol.gd` | `PROTOCOL_VERSION`, encoding, lobby message checks |
| `lobby_model.gd` | host lobby: seats, holders, tokens, ready flags (pure) |
| `net_host.gd` / `net_client.gd` | host / client roles (no scene tree, testable in-process) |
| `noray_link.gd` | noray NAT punch / relay (ported from v1) |
| `upnp_mapper.gd`, `ip_hints.gd`, `public_ip_lookup.gd` | UPnP (threaded), LAN / public IP hints, share-code parsing |
| `peer_guard.gd`, `drop_tracker.gd` | host: hello deadlines, delayed kicks, flood caps; dropped seats (timer / waited) |
| `rejoin_memory.gd` | client: the last join's token in `user://`, reused after a crash |

The match itself runs in `session/` backends (`RemoteHostBackend`,
`ClientBackend`, see `session/README.md` "Online"); their messages are
defined in `session/match_wire.gd` and only carried by `net/`.

## API

```gdscript
Net.player_name = "Léa"; Net.color_index = 2      # sent in the hello / default host seat
# Host (direct IP: UPnP + public IP lookup start in the background)
if Net.host(7777) == OK:                           # failed("port_in_use") otherwise
	Net.set_seats([SeatInfo.human("Léa", 2), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE),
			SeatInfo.bot("Max", 1)])               # "" or "seat_taken" / "player_count" / "match_running"
	Net.set_race("limoilou", 0, {"enabled": false})  # laps 0 = track default
	label.text = "\n".join(Txt.Net.share_lines(Net.hints()))   # refresh on hints_changed
var err := await Net.host_noray(Settings.noray_server)   # then show Net.share_code()
# Client
var err := await Net.join("192.168.1.10", 7777)    # OK once welcomed (my_seat() valid)
var err := await Net.join_noray("noray.example.org:Ab3xYz")
Net.set_ready(true)
# Host, when Net.lobby() shows every remote seat ready:
var why := Net.start_match()                       # "" or Txt.Net.error(why)
# Everyone, on Net.match_started: Router.go(Session.entry_route())
# Results: host Net.rematch() / Net.return_to_lobby(); everyone: Net.leave()
```

| Call | Notes |
|---|---|
| `host(port)`, `await host_noray(server, port := 8890)` | `leave()` first; one host per process |
| `await join(address, port)`, `await join_noray("server:oid")` | OK / error code; `failed(key)` explains |
| `leave()` | closes the match (if online), link, UPnP mapping, noray; `left` |
| `is_host()`, `is_client()`, `is_online()`, `status` (key), `role` | |
| `lobby()` | public lobby view (below); `my_seat()` (client) |
| host: `set_seats(seats, handicaps := [])`, `set_race(track_id, laps, garage)` (`""`, `track`: unknown / invalid track, or `track_unplayable`: a draft; the previous track is kept; `net/lobby_track.gd`), `start_match()`, `rematch()`, `return_to_lobby()`, `give_seat_to_bot(seat, level := -1)`, `keep_waiting(seat)` | return `""` or an error key |
| host: `kick(seat)` (lobby only, bool), `dropped_seats()` (dropped, not taken over: timer or waited for) | |
| `lobby_track() -> TrackModel` | the lobby's track for the preview: on the host its own library file; on a client the lobby's `track_doc` when sent (player track, or a developer host's built-in; TrackDocGuard, cached while unchanged), else the built-in loaded locally; null if offline / refused |
| `offline_seats()` (host and clients: remote players disconnected, from the lobby view), `last_join` (what was typed to join) | |
| client: `set_ready(on)`, `set_identity(name, color)` (own name / colour in the lobby: `""`, `name_empty`, `not_client`; the host may still refuse: `identity_refused(key)`, then its view comes back) | |
| `share_code()`, `hints()`, `parse_share_code(code)` | `Txt.Net.share_lines(hints())` |
| `drop_timeout` (30 s), `token`, `lookup_hints`, `session` | see below |

Signals: `status_changed(key)`, `failed(key)`, `lobby_changed(view)`,
`welcomed(seat)`, `match_started`, `returned_to_lobby`,
`seat_dropped(seat, name, timeout_s)`, `seat_returned(seat)`,
`seat_taken_over(seat)`, `hints_changed`, `left`.

**Keys.** Status: `hosting`, `hosting_noray`, `connecting`,
`noray_connecting`, `noray_registering`, `nat_punch`, `relay`, `connected`,
`connected_p2p`, `connected_relay`, `hosting_noray_lost` → `Txt.Net.status`. Errors (`failed`,
host-action returns) → `Txt.Net.error`: refusals `version_mismatch`,
`bad_hello`, `bad_name`, `lobby_full`, `match_running`, `kicked`, `host_left` (the host
left on purpose: sent by `leave()` before closing); link `host_lost`,
`connection_failed`, `connect_timeout`, `address_invalid`, `port_in_use`,
`share_code_invalid`, `noray_missing`, `noray_unreachable`, `noray_register`,
`noray_timeout`, `noray_lost`, `bind_failed`*, `handshake_failed`*; host
actions `not_host`, `seats_open`, `not_ready`, `seat_taken`, `player_count`,
`track`, `track_unplayable`, `garage_pool`; `bad_message`. Every key except the two starred
warnings (a noray join keeps trying) has already closed the link, except
`noray_lost` on a **host**: its noray registration dropped, the share code
is withdrawn (status `hosting_noray_lost`), the lobby / match go on.
UPnP: `Txt.Net.upnp(key, {port, address})` (`upnp_searching`,
`upnp_unavailable`, `upnp_no_gateway`, `upnp_map_failed`, `upnp_ok`,
`upnp_ok_no_ip`).

## Lobby and seats

The host defines the seats (`SeatInfo`: local `HUMAN`s, `BOT`s, open
`REMOTE` seats). Default after `host()`: the host's human + one open remote
seat. A client's hello claims the **first open remote seat**; its colour
preference is kept unless another seat uses it (then the first free colour).
Colours are unique: a seat list from the host whose colour clashes with an
earlier or held seat moves that seat to the first free colour. A seated
client may change its own name and colour (`identity`): the host cleans the
name like a hello and refuses a name another driver has (`name_taken`, case
ignored) or a taken colour (`color_taken`): the view is resent to that peer
with `refused: <key>` (client: `Net.identity_refused`, name / colour back to
the view's), outside a match only. `can_start` also refuses two drivers with
the same name (`name_taken`), as the local setup does.
**Seat indices never change**: `set_seats` is refused (`seat_taken`) if it
would move or retype a held seat. In the lobby a leaving player frees its
seat; during a match the seat keeps the player's reconnect **token**
(`Net.token`, random per app run): a hello with the same token gets the
same seat back (`seat_returned`), even after a bot took it over. Unknown
tokens are refused with `match_running`. **After a crash**: the client keeps
`{target, token}` of its last join in `user://net_rejoin.json`, refreshed
every 3 s while connected and deleted by a clean `leave()`; the next run
joining the same address / code reuses that token once the record is over
10 s old (two games on one computer never share a token). Kicked players'
tokens are refused (`kicked`) for the rest of that lobby; a kicked peer's
messages are ignored at once. `start_match()` needs every remote
seat held, connected and ready (local humans and bots are always ready);
after `return_to_lobby()` players confirm "ready" again, gone players' seats
reopen. `rematch()` restarts at once with the same lobby (connected players
keep their "ready"); if it cannot (a player left: `seats_open`), everyone
is sent back to the lobby (`TO_LOBBY`) and the error key is returned.

Public lobby view (`Net.lobby()`, `lobby_changed`): `{"track_id",
"track_name", "track_builtin": bool, "track_doc" (player tracks; also built-ins when the host runs from the sources),
"laps", "garage", "in_race": bool, "seats": [{"kind": "human"|"bot"|"remote",
"name", "color_index", "bot_level", "handicap", "ready", "open",
"connected"}]}`. No peer ids, no tokens, no seed (the `seed` keys inside
`track_doc.decorations` are scenery seeds, public by design). Show the
track with `track_name` / `track_builtin` and `Net.lobby_track()`: a client
does not have the host's player tracks.

**Player tracks.** Any track of the host's library can be raced online,
including its own `user:` tracks: the document travels in the lobby view
(preview) and in START / SYNC (`session/README.md` "Online"); clients never
need the file. `set_race` stores the document; `start_match` refreshes it
from the match's model (the file may have changed). Clients check every
received document with `TrackDocGuard` (≤ 1 MiB, plain typed values,
bounded geometry, scenery drawing budget): a refused lobby document is
dropped (`rejected` + 1, no preview); a refused START / SYNC document fails
the join with `track`. The host can only pick a playable track
(`MatchTrack.for_start`), and TrackValidator applies the guard's limits, so
a host's own track is never refused by its clients. HELLO handling lives in
`net/host_hello.gd`.

## Disconnects

- **Remote player drops mid-race**: the seat is unbound (nothing is sent
  to it), `seat_dropped(seat, name, timeout_s)` fires on the host. Default
  policy: **a bot (`SeatInfo.BALANCED`) takes over after `drop_timeout`
  (30 s)**, unless the host calls `give_seat_to_bot(seat)` sooner or
  `keep_waiting(seat)` (no automatic takeover; the race waits on that
  seat, which stays in `dropped_seats()`: the host can still call
  `give_seat_to_bot` later — drop bar / race action panel). Set
  `Net.drop_timeout <= 0` to always let the host decide (`timeout_s` is
  then −1). Clients see who is disconnected in the lobby view
  (`connected`), broadcast on every drop / return. A takeover changes the seat to BOT on every device
  (`Session.seats_changed`). The player can rejoin with its token at any
  time while the match is open: seat back to REMOTE, full SYNC.
- **Host drops**: clients get `failed("host_lost")`; **host `leave()`s**:
  it sends `refuse` / `host_left` and closes gently
  (`NetTransport.close_after_sending`: the packet is delivered before the
  disconnect), so clients get `failed("host_left")`. Either way their
  Session match is closed (`Session.has_match()` false); screens show the
  error and go to the online lobby screen (after a `host_lost` mid-match,
  "Rejoindre la partie" joins `last_join` again with the same token).
- Host quits the race through `Session.end_match()`: the next tick sends
  everyone back to the lobby (`TO_LOBBY`).

## Wire format

Raw reliable ENet packets (channel 0, ordered), no RPC and no scene tree.
Packet = 1 flag byte + payload: `0` + `var_to_bytes(msg)`, or (messages over
1 KiB) `1` + u32 decompressed size + zstd(`var_to_bytes(msg)`) — a batch with
its snapshot shrinks ~6× (~1.9 KB on average; a 1-lap 3-car race ≈ 190 KB to
each client). Every message is a Dictionary with a String `t`.

Lobby (`net_protocol.gd`):

| t | direction | fields |
|---|---|---|
| `hello` | C→H | `game: "chaleur"`, `v: PROTOCOL_VERSION`, `name` (1–20 chars after cleanup), `color` (int), `token` (16–64 hex) |
| `welcome` | H→C | `v`, `seat` |
| `refuse` | H→C | `reason` (key above); the host drops the peer 0.5 s later |
| `ready` | C→H | `on: bool` |
| `identity` | C→H | `name: String`, `color: int` (own seat, lobby only) |
| `lobby` | H→C | `lobby`: public view; `refused: String` only in the copy resent to a peer whose `identity` was refused |
| `to_lobby` | H→C | – (the match is closed) |

Match (`session/match_wire.gd`, see `session/README.md`):

| t | direction | fields |
|---|---|---|
| `start` / `sync` | H→C | `viewer` (seat), `track_id`, `track_doc` (player tracks only: the track document), `seats` (as seen by that viewer: own seat `human`, bots `bot`, others `remote`), `events` (setup events redacted for the viewer; `[]` for sync), `sync: {snap, opts, pending}` (full `snap` incl. `track`), `stats` (sync only) |
| `batch` | H→C | `events: RaceEngine.redact(events, viewer)`, `sync` (`snap` without `track`) |
| `refused` | H→C | `seq`, `p`, `reason`, `args` (a command of this peer) |
| `seats` | H→C | `seats` (after a takeover / return) |
| `cmd` | C→H | `seq: int`, `p: int`, `cmd` (engine command) |
| `resync` | C→H | – (asks for a `sync`) |

`PROTOCOL_VERSION` = 3 (2: lobby `track_name` / `track_builtin` / `track_doc`, START / SYNC `track_doc`; 3: client `identity`, lobby seats must carry int `bot_level` / `handicap`). Bump it on any change of these shapes. `set_race` keeps only the boolean `enabled` / `regular` / `advanced` / `quick_start` garage flags (`clean_garage`).

## Security checks (never trust a client)

- Packets: client packets over 16 KiB (raw or declared decompressed size)
  are dropped before decoding; decoding never instantiates objects
  (`bytes_to_var`), and anything that is not a Dictionary with a String `t`
  is dropped. Host packets are capped at 4 MiB.
- Handshake: a peer must send a valid `hello` within 10 s; any other first
  message, a wrong `game`, a different `v` (`version_mismatch`), a bad token
  or name → `refuse` + disconnect. Names are trimmed, stripped of control
  characters and cut to 20 characters; colours clamped to 0–5.
- Registered peers: lobby messages must have exactly the documented keys
  and types; `ready` is ignored during a match and when it does not change
  the flag (no broadcast); `resync` is answered at most once per 2 s per
  peer; `identity` goes through the same name cleanup and colour checks
  as a hello (`net/host_lobby_msgs.gd`); a peer sending more than 500 messages in a second is dropped.
  Tokens are 16–64 lowercase hex characters (no sign, no `0x`).
- Commands (`RemoteHostBackend.receive`): the peer must be **bound to the
  seat** it plays for (`not_your_seat`), the command must match its
  documented shape exactly (`session/command_guard.gd`: known type, only
  known fields, typed, small strings / lists → `bad_args`), then the engine
  validates the rules. Refusals go back to that peer only.
- Hidden information: each remote viewer receives only
  `RaceEngine.redact(events, seat)` and `snapshot(seat)` / `options(seat)`
  for its own seat. Never sent: other hands, any deck order or content,
  others' plans, RNG state, the seed (viewer snapshots carry none), tokens,
  peer ids. Tested on whole races (`tests/unit/net`).
- Clients validate every host message too (`check_from_host`) and drop
  malformed ones (`NetClient.rejected`).

## What is approximate on clients

`Session.options(own seat)`, `snapshot`, `waiting_for`, `phase` are the
host's values from the last batch (exact). `check` and `preview_move` run
on the viewer engine (`session/viewer_engine.gd`), rebuilt from the
viewer's redacted snapshot: exact for every preview (positions, track, turn
state) and for checks of plan / discard / cooldown / slipstream / symbols /
direct play / draft picks; boost, adrenaline, end_react, unplan and
garage_ready use the host's options verdict. Only checks that would read a
hidden pile's content could differ (none of the UI's today); the host's
verdict always wins (`command_refused`). Over full test races the client's
answers equal the host engine's at every decision.

## Tests

`tools/test.sh net`: protocol and command-shape validation, version
refusal, lobby seat stability / tokens / colours, transport (loopback ENet,
oversize and garbage packets, host drop), full races over real ENet on
127.0.0.1 in one process (bots + remote human; Garage draft with 2 clients
+ a host human) checking identical end state and that no hidden card ever
reaches a client, drops (bot takeover by timeout, rejoin with token, rejoin
after takeover, unknown token, host lost, return to lobby + rematch),
review fixes (`test_net_hardening.gd`: rematch from the results, kick,
READY / RESYNC throttles, waited seats, host goodbye, token check;
`test_rejoin_memory.gd`), identity and host settings
(`test_lobby_identity.gd`), and
the `Net` node itself (two instances, injected sessions, no UPnP / IP
lookup), player tracks (`test_net_user_track.gd`: lobby document, a full
race on a `user:` track whose file vanishes before the client opens the
match, refused / missing / malicious documents). No two-process script is needed.
