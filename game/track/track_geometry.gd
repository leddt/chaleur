class_name TrackGeometry
extends RefCounted

## Fixed geometry constants shared by segmentation, car poses and painters.
## These are not stored in track JSON; changing any of them changes where spaces
## and spots land, so they must stay identical to v1.

## Half of the asphalt width, in world units.
const ROAD_HALF_WIDTH := 28.0
## Spot distance from the centerline, as a fraction of ROAD_HALF_WIDTH.
const SPOT_INSET := 0.45
## Bake interval used by the segmenter (world units between Curve2D samples).
const SEGMENT_BAKE_INTERVAL := 4.0
## Bake interval used to draw the road band and centerline.
const DRAW_BAKE_INTERVAL := 8.0
## The outer spot (spot 1) is pulled back along the heading by this much.
const OUTER_SPOT_ALONG_OFFSET := 4.0
## Space count bounds for automatic and forced segmentation.
const MIN_SPACES := 8
const MAX_SPACES := 180
## Default segmentation lengths when a document omits them.
const DEFAULT_CAR_LENGTH := 36.0
## Distance from the road edge to a corner badge centre.
const CORNER_BADGE_GAP := 18.0
## Rows of start-grid markers drawn behind the start line.
const START_GRID_SPACES := 5
## Cars allowed per space on the starting grid.
const GRID_PER_SPACE := 2


## Lateral distance of a spot from the centerline.
static func spot_lateral() -> float:
	return ROAD_HALF_WIDTH * SPOT_INSET
