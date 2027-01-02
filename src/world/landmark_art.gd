class_name LandmarkArt
extends RefCounted
## P08: rare, fixed ground art, not resource nodes, rewards or obstacles.

const DOMAIN := 404
const PROBABILITY := 0.20
const MIN_CORE := 0.60
const CAMP_MARGIN := 448.0
const CLEARANCE := 28.0
const ANCHOR := Vector2(192, 224)
const SOURCE_SIZE := Vector2(384, 256)
const SCALE := 0.25
const TEXTURES := {
	"stone": preload("res://assets/environment/p08-landmarks/rocky_outcrop.png"),
	"heath": preload("res://assets/environment/p08-landmarks/heath_bloom_island.png"),
}
const VISIBLE_RECTS := {
	"stone": Rect2(-38, -33, 76, 33),
	"heath": Rect2(-36, -21.25, 72, 21.25),
}


## One attempt per signed owner chunk, with large enough insets that the
## visible art plus clearance never needs neighbor resource/decor queries.
static func proposal(layout: WorldLayout, chunk: Vector2i) -> Dictionary:
	if layout.version < WorldLayout.V6_VERSION or not layout._chunk_in_world(chunk):
		return {}
	var field := layout.field
	if field.unit(DOMAIN, chunk, 0) >= PROBABILITY:
		return {}
	var point := (
		Vector2(chunk) * WorldLayout.CHUNK_PX
		+ Vector2.ONE * 128.0
		+ Vector2(field.unit(DOMAIN, chunk, 1), field.unit(DOMAIN, chunk, 2)) * 256.0
	)
	var sample := field.sample(point)
	if sample.is_empty() or not VISIBLE_RECTS.has(sample.biome):
		return {}
	var kind: String = sample.biome
	var weights: Vector4 = sample.weights
	if weights[WorldField.KINDS.find(kind)] < MIN_CORE:
		return {}
	var visible: Rect2 = VISIBLE_RECTS[kind]
	visible.position += point
	var clearance := visible.grow(CLEARANCE)
	var closest := layout.camp.clamp(clearance.position, clearance.end)
	if closest.distance_to(layout.camp) < CAMP_MARGIN:
		return {}
	if layout.river:
		if (
			not FirstTrail.placement_allowed(clearance, "")
			or clearance.intersects(FirstTrail.GROVE)
		):
			return {}
	return {
		"key": Vector3i(DOMAIN, chunk.x, chunk.y),
		"point": point,
		"kind": kind,
		"rect": Rect2(point - ANCHOR * SCALE, SOURCE_SIZE * SCALE),
		"clearance": clearance
	}


static func entry_for_chunk(
	layout: WorldLayout, chunk: Vector2i, decor: Array[Dictionary]
) -> Dictionary:
	var entry := proposal(layout, chunk)
	if entry.is_empty():
		return {}
	var clearance: Rect2 = entry.clearance
	for accent in decor:
		if clearance.has_point(accent.point):
			return {}
	# Independent pure resource query, including all starter and grove anchors.
	# Streaming resource_chunk clears its bounded memoization before returning.
	for resource in layout.resource_chunk(chunk):
		if clearance.has_point(resource.point):
			return {}
	return entry
