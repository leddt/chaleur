extends GutTest
## Online races on a player track ("user:…"): the host sends the document in
## the lobby view and in START / SYNC; clients build the model from it and
## never need the file. Received documents are checked (TrackDocGuard).

const NetLoop := preload("res://tests/unit/net/net_loop.gd")
const NetTransport := preload("res://net/net_transport.gd")
const NetProtocol := preload("res://net/net_protocol.gd")
const MatchWire := preload("res://session/match_wire.gd")
const MatchTrack := preload("res://session/match_track.gd")
const SCRATCH := "user://test_tracks_net"

var loop: NetLoop
var _id := ""


func before_each() -> void:
	_wipe()
	TrackLibrary.user_dir = SCRATCH
	TrackLibrary.builtin_writable_override = false   # a player's build (tests run with the editor feature)
	TrackLibrary.clear_cache()
	var data := TrackLibrary.read_document("orsainville")
	data["default_laps"] = 1
	_id = TrackLibrary.save_user(data, "Circuit maison")
	loop = NetLoop.new(self, 47600 + randi() % 1500)


func after_each() -> void:
	loop.close()
	_wipe()
	TrackLibrary.user_dir = TrackLibrary.USER_DIR
	TrackLibrary.builtin_writable_override = null
	TrackLibrary.clear_cache()


func _wipe() -> void:
	if DirAccess.dir_exists_absolute(SCRATCH):
		for f in DirAccess.get_files_at(SCRATCH):
			DirAccess.remove_absolute("%s/%s" % [SCRATCH, f])
		DirAccess.remove_absolute(SCRATCH)


func _join(player_name: String) -> NetLoop.NetClient:
	var c: NetLoop.NetClient = loop.add_client(self, player_name, 0)
	assert_true(loop.pump_until(func() -> bool: return c.seat >= 0), "%s welcomed" % player_name)
	return c


func test_lobby_view_carries_the_player_track() -> void:
	assert_eq(loop.host.set_seats([SeatInfo.bot("Max", 0), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)] as Array[SeatInfo]), "")
	assert_eq(loop.host.set_race(_id, 0, {"enabled": false}), "")
	var c := _join("Léa")
	assert_true(loop.pump_until(func() -> bool: return c.lobby_view.get("track_id") == _id))
	assert_eq(c.lobby_view["track_name"], "Circuit maison")
	assert_false(c.lobby_view["track_builtin"])
	var model := TrackLibrary.from_remote(c.lobby_view["track_doc"], _id)
	assert_not_null(model, "preview built from the lobby document")
	assert_eq(model.space_count(), 60)
	assert_eq(loop.host.set_race("limoilou", 0, {"enabled": false}), "")
	assert_true(loop.pump_until(func() -> bool: return c.lobby_view.get("track_id") == "limoilou"))
	assert_false(c.lobby_view.has("track_doc"), "built-in: no document")
	assert_true(c.lobby_view["track_builtin"])
	assert_eq(loop.host.set_race("user:missing", 2, {"enabled": false}), "track")
	assert_eq(loop.host.lobby.track_id, "limoilou", "unknown track: previous kept")
	assert_eq(c.rejected, 0)


func test_full_race_on_a_player_track_without_the_file_on_the_client() -> void:
	assert_eq(loop.host.set_seats([SeatInfo.bot("Max", 0), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)] as Array[SeatInfo]), "")
	loop.host.set_race(_id, 0, {"enabled": false})
	var c := _join("Léa")
	c.set_ready(true)
	assert_true(loop.pump_until(func() -> bool: return loop.host.lobby.can_start() == ""))
	assert_eq(loop.host.start_match(9), "")
	# The START is on the wire: the file disappears before the client reads it.
	TrackLibrary.user_dir = "user://test_tracks_net_nowhere"
	TrackLibrary.clear_cache()
	var cs: Node = loop.client_sessions[0]
	assert_true(loop.pump_until(func() -> bool: return cs.has_match()), "client match opened")
	assert_eq(cs.track_name(), "Circuit maison")
	assert_false(cs.track_is_builtin())
	assert_eq(cs.track_model().space_count(), loop.host_session.track_model().space_count())
	var start: Dictionary = loop.inbox[0].filter(func(m: Dictionary) -> bool: return m["t"] == MatchWire.START)[0]
	assert_true(start["track_doc"] is Dictionary)
	var out := loop.drive(self)
	assert_eq(out["refused"], 0)
	assert_true(loop.pump_until(func() -> bool: return cs.is_finished()))
	assert_eq_deep(cs.public_snapshot(), loop.host_session.public_snapshot())
	assert_eq(cs.ranking(), loop.host_session.ranking())
	assert_eq(c.rejected, 0)


func test_client_refuses_a_bad_or_missing_document() -> void:
	var s: Node = NetLoop.SessionFixture.make_session(self)
	var good := _fake_start(TrackLibrary.load(_id).document)
	var no_doc := good.duplicate(true)
	no_doc.erase("track_doc")
	assert_false(s.start_client(no_doc))
	assert_eq(s.last_error, "track")
	var bad := good.duplicate(true)
	bad["track_doc"]["spline"]["points"][0]["x"] = "boom"
	assert_false(s.start_client(bad))
	assert_eq(s.last_error, "track")
	var sneaky := good.duplicate(true)
	sneaky["track_id"] = "../../secret"
	assert_false(s.start_client(sneaky))
	assert_true(s.start_client(good), s.last_error)
	assert_eq(s.track_name(), "Circuit maison")


## Developer host (built-ins editable in place): the built-in travels as its
## document, so clients race on the host's geometry, not their own file.
func test_developer_host_sends_builtin_documents() -> void:
	TrackLibrary.builtin_writable_override = true
	assert_eq(loop.host.set_seats([SeatInfo.bot("Max", 0), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)] as Array[SeatInfo]), "")
	assert_eq(loop.host.set_race("limoilou", 0, {"enabled": false}), "")
	var c := _join("Léa")
	assert_true(loop.pump_until(func() -> bool: return c.lobby_view.get("track_id") == "limoilou"))
	assert_true(c.lobby_view.has("track_doc"))
	var doc: Dictionary = (c.lobby_view["track_doc"] as Dictionary).duplicate(true)
	doc["segmentation"]["forced_space_count"] = 40
	var model := MatchTrack.for_client("limoilou", doc)
	assert_not_null(model)
	assert_eq(model.space_count(), 40, "the host's document wins over the local file")


func test_set_race_refuses_a_draft() -> void:
	var data := TrackDocument.create_default("Brouillon").to_dict()
	data["corners"] = []
	var draft := TrackLibrary.save_user(data, "Brouillon")
	assert_ne(draft, "")
	assert_eq(loop.host.set_race(draft, 0, {"enabled": false}), "track_unplayable")
	assert_ne(loop.host.lobby.track_id, draft)


func test_bad_lobby_document_is_dropped() -> void:
	assert_eq(loop.host.set_seats([SeatInfo.bot("Max", 0), SeatInfo.make("", 0, SeatInfo.Kind.REMOTE)] as Array[SeatInfo]), "")
	var c := _join("Léa")
	var view: Dictionary = loop.host.lobby.public_view()
	view["track_id"] = "user:x"
	view["track_doc"] = {"version": 1, "spline": {"points": [{"x": NAN, "y": 0}]}}
	c._on_message(NetTransport.HOST_PEER, {"t": NetProtocol.LOBBY, "lobby": view})
	assert_eq(c.lobby_view["track_id"], "user:x")
	assert_false(c.lobby_view.has("track_doc"))
	assert_eq(c.rejected, 1)
	assert_ne(NetProtocol.check_lobby_view({"track_id": "x", "laps": 1, "garage": {}, "in_race": false,
			"seats": [], "track_name": "x", "track_builtin": false, "track_doc": "nope"}), true)


## A START message for viewer 1 built by a real host engine on the user track.
func _fake_start(doc: Dictionary) -> Dictionary:
	var model := TrackLibrary.load(_id)
	var cfg := RaceConfig.make([{"name": "A", "handicap": 0}, {"name": "B", "handicap": 0}], 1, 3)
	var engine := RaceEngine.create(cfg, model.to_race_track(1))
	var seats: Array[SeatInfo] = [SeatInfo.bot("A", 0), SeatInfo.make("B", 1, SeatInfo.Kind.REMOTE)]
	return {"t": MatchWire.START, "viewer": 1, "track_id": _id, "track_doc": doc,
			"seats": MatchWire.seats_for(seats, 1), "events": RaceEngine.redact(engine.setup_events(), 1),
			"sync": MatchWire.sync_part(engine, 1, true)}
