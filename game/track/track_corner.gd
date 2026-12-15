class_name TrackCorner
extends RefCounted

## A corner of a TrackModel, in play indices (matches core CornerDef).

## Play index of the space just before the corner line (CornerDef.id).
var id: int
## 1-based, in lap order from the start line.
var number: int
## Speed limit.
var limit: int
## Geometric index of the space before the line (document index).
var geom_space: int
## World-space centre of the speed-limit badge.
var badge_position: Vector2
