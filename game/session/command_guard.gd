extends RefCounted
## Shape check of an engine command received from the network, before the
## engine sees it (never trust a client). Only the documented fields of each
## command type (core/README.md "Commands"), with the documented types and
## small sizes, are accepted. The engine then validates the rules.

## Longest card id / string field accepted.
const MAX_STRING := 32
## Most card ids in a list field.
const MAX_CARDS := 12
## type -> {field: spec}. Specs: "int", "bool", "str", "cards", "bool_or_int",
## "args". A trailing "?" marks an optional field.
const SHAPES := {
	"plan": {"gear": "int", "cards": "cards"},
	"unplan": {},
	"cooldown": {"card": "str?"},
	"boost": {},
	"adrenaline": {},
	"end_react": {},
	"slipstream": {"use": "bool", "boost": "bool_or_int?"},
	"discard": {"cards": "cards"},
	"draft_pick": {"card": "str"},
	"garage_ready": {},
	"pay_cost": {"card": "str", "symbol": "int"},
	"choose_speed": {"card": "str", "speed": "int"},
	"use_symbol": {"card": "str", "symbol": "int", "args": "args?"},
	"direct_play": {"card": "str", "speed": "int?"},
}
## `use_symbol.args` fields.
const ARG_SHAPES := {"cards": "cards?", "on": "bool?"}


## True when [param cmd] has a known type and only well-typed known fields.
static func is_valid(cmd: Variant) -> bool:
	if not cmd is Dictionary:
		return false
	var d: Dictionary = cmd
	var type: Variant = d.get("type")
	if not type is String or not SHAPES.has(type):
		return false
	return _fields_ok(d, SHAPES[type], ["type"])


static func _fields_ok(d: Dictionary, shape: Dictionary, extra: Array) -> bool:
	for k: Variant in d:
		if not k is String or not (shape.has(k) or k in extra):
			return false
	for field: String in shape:
		var spec: String = shape[field]
		var optional := spec.ends_with("?")
		if not d.has(field):
			if optional:
				continue
			return false
		if not _value_ok(d[field], spec.trim_suffix("?")):
			return false
	return true


static func _value_ok(v: Variant, spec: String) -> bool:
	match spec:
		"int":
			return v is int and absi(v) <= 1000
		"bool":
			return v is bool
		"str":
			return v is String and (v as String).length() <= MAX_STRING
		"bool_or_int":
			return v is bool or (v is int and absi(v) <= 100)
		"cards":
			if not v is Array or (v as Array).size() > MAX_CARDS:
				return false
			for id: Variant in v:
				if not id is String or (id as String).length() > MAX_STRING:
					return false
			return true
		"args":
			return v is Dictionary and _fields_ok(v, ARG_SHAPES, [])
	return false
