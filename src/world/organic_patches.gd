class_name OrganicPatches
extends RefCounted
## Pure, independent V5 visual candidates. No resource/decor or mutation cache.
## The cell owns the candidate identity; chunks only own their clipped pixels.

const WORLD_VERSION := 5
const DOMAIN := 402
const CELL := 128
const MIN_SIDE := 64
const MAX_SIDE := 160
const MAX_ART_SIDE := 256
const PROBABILITY := 0.45
const MAX_VARIANTS := 8


## Accept positive native dimensions; alpha borders require separate art QA.
## Make a shallow copy of the active texture lists so setup is stable.
static func valid_textures(config: Dictionary) -> Dictionary:
	var result := {}
	for kind: String in WorldField.KINDS:
		var supplied = config.get(kind, [])
		if not supplied is Array:
			continue
		var variants: Array[Texture2D] = []
		for texture in supplied:
			if not texture is Texture2D:
				continue
			if texture.get_width() <= 0 or texture.get_height() <= 0:
				continue
			variants.append(texture)
			if variants.size() == MAX_VARIANTS:
				break
		if not variants.is_empty():
			result[kind] = variants
	return result


static func variant_sizes(textures: Dictionary) -> Dictionary:
	var result := {}
	for kind: String in textures:
		var sizes: Array[Vector2i] = []
		for texture: Texture2D in textures[kind]:
			sizes.append(Vector2i(texture.get_size()))
		result[kind] = sizes
	return result


## A half-open chunk and its source interval. Adjacent clips share a UV edge;
## they never cover the same area or depend on the neighbor being resident.
static func clip_patch(full_rect: Rect2, chunk_rect: Rect2) -> Dictionary:
	if not full_rect.has_area() or not chunk_rect.has_area():
		return {}
	var clipped := full_rect.intersection(chunk_rect)
	if not clipped.has_area():
		return {}
	# Normalize canonical endpoints rather than summing clipped dimensions.
	# At distant coordinates, actual representable edges are authoritative.
	var span := full_rect.end - full_rect.position
	if not span.is_finite() or span.x <= 0.0 or span.y <= 0.0:
		return {}
	var uv_start := ((clipped.position - full_rect.position) / span).clamp(
		Vector2.ZERO, Vector2.ONE
	)
	var uv_end := ((clipped.end - full_rect.position) / span).clamp(Vector2.ZERO, Vector2.ONE)
	var uv := Rect2(uv_start, uv_end - uv_start)
	if not uv.has_area():
		return {}
	return {"rect": clipped, "uv": uv}


static func _kind_index(weights: Vector4, pick: float) -> int:
	# Weighted selection, not the dominant biome. Missing enabled families are
	# not reweighted to avoid overpopulating the others at a biome border.
	for i in 3:
		if pick < weights[i]:
			return i
		pick -= weights[i]
	return 3


static func candidate(layout: WorldLayout, cell: Vector2i, variants: Dictionary) -> Dictionary:
	if layout.version != WORLD_VERSION or not layout._index_in_world(cell, CELL):
		return {}
	var field := layout.field
	if field.unit(DOMAIN, cell, 0) >= PROBABILITY:
		return {}
	# Integral candidate anchors remain exact near the V5 guard.
	var center := (
		Vector2(cell) * CELL
		+ Vector2(
			floori(field.unit(DOMAIN, cell, 1) * CELL), floori(field.unit(DOMAIN, cell, 2) * CELL)
		)
	)
	var sample := field.sample(center)
	if sample.is_empty():
		return {}
	var kind_index := _kind_index(sample.weights, field.unit(DOMAIN, cell, 3))
	var kind: String = WorldField.KINDS[kind_index]
	var dimensions = variants.get(kind, [])
	if not dimensions is Array:
		return {}
	var count := mini(dimensions.size(), MAX_VARIANTS)
	if count == 0:
		return {}
	var variant := floori(field.unit(DOMAIN, cell, 5) * count)
	var profile = dimensions[variant]
	var native: Vector2i
	var widths := Vector2(MIN_SIDE, MAX_SIDE)
	var opacity := Vector2(0.55, 0.85)
	var art := profile is Dictionary
	if art:
		native = profile.get("size", Vector2i.ZERO)
		widths = profile.get("width", widths)
		opacity = profile.get("opacity", opacity)
		if (
			profile.get("avoid_reserved", false)
			and (center.distance_to(layout.camp) < 112.0 or layout.reserved(center))
		):
			return {}
	else:
		native = profile
	if native.x <= 0 or native.y <= 0:
		return {}
	var lower := clampf(widths.x, 1.0, MAX_ART_SIDE)
	var upper := clampf(widths.y, lower, MAX_ART_SIDE)
	var side := (
		roundi(lerpf(lower, upper, field.unit(DOMAIN, cell, 4)))
		if art
		else (
			MIN_SIDE + 2 * floori(field.unit(DOMAIN, cell, 4) * ((MAX_SIDE - MIN_SIDE) / 2.0 + 1.0))
		)
	)
	# Scale the longest native axis to side; the other follows its native
	# aspect ratio. The fixed halo remains sufficient even for elongated art.
	var size := Vector2(native) * (float(side) / maxi(native.x, native.y))
	var rect := Rect2(center - size / 2.0, size)
	return {
		"key": Vector3i(DOMAIN, cell.x, cell.y),
		"kind": kind,
		"kind_index": kind_index,
		"variant": variant,
		"opacity": clampf(lerpf(opacity.x, opacity.y, field.unit(DOMAIN, cell, 6)), 0.0, 1.0),
		"full_rect": rect
	}


## The fixed halo includes every cell whose candidate could reach this chunk.
## Row-major order freezes overlap compositing across independent chunk queries.
static func entries_for_chunk(
	layout: WorldLayout, chunk: Vector2i, variants: Dictionary
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if layout.version != WORLD_VERSION or variants.is_empty() or not layout._chunk_in_world(chunk):
		return result
	var chunk_rect := Rect2(
		Vector2(chunk) * WorldLayout.CHUNK_PX, Vector2.ONE * WorldLayout.CHUNK_PX
	)
	var halo := chunk_rect.grow(MAX_ART_SIDE / 2.0)
	var first := Vector2i((halo.position / CELL).floor())
	var last := Vector2i((halo.end / CELL).ceil())
	for y in range(first.y, last.y):
		for x in range(first.x, last.x):
			var entry := candidate(layout, Vector2i(x, y), variants)
			if entry.is_empty():
				continue
			var split := clip_patch(entry.full_rect, chunk_rect)
			if split.is_empty():
				continue
			entry.merge(split)
			result.append(entry)
	return result


## Four actual normalized membership channels; used only when patches enabled.
static func weight_color(sample: Dictionary) -> Color:
	var weights: Vector4 = sample.get("weights", Vector4.ZERO)
	return Color(weights.x, weights.y, weights.z, weights.w)
