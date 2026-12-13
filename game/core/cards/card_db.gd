class_name CardDb
extends RefCounted
## Static catalog of every card design: basic cards, Starting upgrades and the
## 48 Garage upgrades. Built lazily, never mutated afterwards.

const GarageDesigns := preload("res://core/cards/garage_designs.gd")

const HEAT := "heat"
const STRESS := "stress"
const STARTER_SPEED_0 := "starter_speed_0"
const STARTER_SPEED_5 := "starter_speed_5"
const STARTER_HEAT := "starter_heat"
## Basic Speed card def ids, value 1..4.
const SPEED_IDS: Array[String] = ["speed_1", "speed_2", "speed_3", "speed_4"]
const STARTER_IDS: Array[String] = [STARTER_SPEED_0, STARTER_SPEED_5, STARTER_HEAT]
const POOL_REGULAR := "regular"
const POOL_ADVANCED := "advanced"

static var _defs: Dictionary = {}


## Definition for `def_id`, or null if unknown.
static func get_def(def_id: String) -> CardDef:
	_ensure_built()
	return _defs.get(def_id)


static func has(def_id: String) -> bool:
	_ensure_built()
	return _defs.has(def_id)


## All def ids, in catalog order.
static func all_ids() -> Array[String]:
	_ensure_built()
	var out: Array[String] = []
	out.assign(_defs.keys())
	return out


## Card wire format without `id` (DESIGN §3.1):
## `{def, kind, speed, speeds, symbols, discardable, title}`.
static func face(def_id: String) -> Dictionary:
	var d := get_def(def_id)
	assert(d != null, "CardDb.face: unknown card '%s'" % def_id)
	return {
		"def": d.id,
		"kind": d.kind,
		"speed": d.fixed_speed(),
		"speeds": Array(d.speeds),
		"symbols": d.symbols.duplicate(true),
		"discardable": d.discardable,
		"title": d.id,
	}


## Upgrade design ids of a pool (`POOL_REGULAR` / `POOL_ADVANCED`), one per design.
static func pool_designs(pool: String) -> Array[String]:
	var src: Array[String] = GarageDesigns.REGULAR if pool == POOL_REGULAR else GarageDesigns.ADVANCED
	return src.duplicate()


## Every physical card of the selected pools (def ids, copies included).
static func pool_cards(regular: bool, advanced: bool) -> Array[String]:
	var out: Array[String] = []
	var designs: Array[String] = []
	if regular:
		designs.append_array(GarageDesigns.REGULAR)
	if advanced:
		designs.append_array(GarageDesigns.ADVANCED)
	for id in designs:
		for _i in GarageDesigns.COPIES_PER_DESIGN:
			out.append(id)
	return out


static func _ensure_built() -> void:
	if not _defs.is_empty():
		return
	for v in 4:
		_add(_make(SPEED_IDS[v], CardKind.SPEED, [v + 1], true))
	_add(_make(HEAT, CardKind.HEAT, [], false))
	_add(_make(STRESS, CardKind.STRESS, [], false))
	_add(_make(STARTER_SPEED_0, CardKind.STARTER, [0], true))
	_add(_make(STARTER_SPEED_5, CardKind.STARTER, [5], true))
	_add(_make(STARTER_HEAT, CardKind.HEAT, [], false))
	for row: Array in GarageDesigns.DESIGNS:
		var d := _make(str(row[0]), str(row[1]), row[2], str(row[1]) != CardKind.HEAT)
		for s: Array in row[3]:
			d.symbols.append({"kind": str(s[0]), "amount": int(s[1])})
		d.category = str(row[4])
		d.printed_title = str(row[5])
		d.pool = POOL_REGULAR if d.id in GarageDesigns.REGULAR else POOL_ADVANCED
		_add(d)


static func _make(id: String, kind: String, speeds: Array, discardable: bool) -> CardDef:
	var d := CardDef.new()
	d.id = id
	d.kind = kind
	d.speeds = PackedInt32Array(speeds)
	d.discardable = discardable
	return d


static func _add(d: CardDef) -> void:
	_defs[d.id] = d
