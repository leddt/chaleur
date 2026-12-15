class_name CornerDef
extends RefCounted
## A corner as the rules see it. The Corner Line sits between space `id` and
## space `id + 1`.

## Play space index of the space just before the Corner Line.
var id: int = 0
## 1-based number in lap order from the start line.
var number: int = 0
## Printed speed limit.
var limit: int = 0


static func make(p_id: int, p_number: int, p_limit: int) -> CornerDef:
	var c := CornerDef.new()
	c.id = p_id
	c.number = p_number
	c.limit = p_limit
	return c


func to_dict() -> Dictionary:
	return {"id": id, "number": number, "limit": limit}


static func from_dict(d: Dictionary) -> CornerDef:
	return make(int(d.get("id", 0)), int(d.get("number", 0)), int(d.get("limit", 0)))
