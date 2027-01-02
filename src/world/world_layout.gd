class_name WorldLayout
extends RefCounted
## Finite integration of the coordinate kernel. Chunks are queryable ownership
## units; v4 materializes nearby chunks in Main without eviction. The immutable
## v1 adapter reproduces the published takes, never selected by seed alone.
## V5 queries the safe coordinate domain without whole-world enumeration.

const VERSION := WorldField.VERSION
const LEGACY_VERSION := 1
const V2_VERSION := WorldField.V2_VERSION
const V3_VERSION := WorldField.V3_VERSION
const V4_VERSION := WorldField.V4_VERSION
const V5_VERSION := WorldField.V5_VERSION
const V6_VERSION := WorldField.V6_VERSION
const LEGACY_SEED := 7
const HALF := 40.0 * Units.TILE_PX
const LARGE_HALF := 12288.0
const STREAM_HALF := WorldField.MAX_COORD_PX
## Small numerical apron, not an ordinary gameplay/world-generation boundary.
const STREAM_GUARD_MARGIN := 16.0
const STREAM_CAMERA_INSET := 4
const MAX_QUERY_CACHE := 2048
const CELL := 64
const CHUNK_CELLS := 8
const CHUNK_PX := CELL * CHUNK_CELLS
const DECOR_CELL := 32
const MIN_SPACING := 28.0
const KINDS := WorldField.KINDS
const RESOURCE_KINDS := ["tree", "bush", "ground_stick", "ground_stone"]
const BASE_DENSITY := Vector4(0.32, 0.21, 0.28, 0.19)
const DENSITY := [
	Vector4(0.45, 0.95, 0.75, 0.60),
	Vector4(1.0, 0.90, 1.0, 0.45),
	Vector4(0.24, 0.38, 0.55, 1.0),
	Vector4(0.48, 1.0, 0.80, 0.75),
]

## V6 uses direct rates in the same kind order. Row sums equal V5.
const REGIONAL_RATES := [
	Vector4(0.10, 0.13, 0.345, 0.0925),
	Vector4(0.40, 0.17, 0.23, 0.0745),
	Vector4(0.055, 0.06, 0.10, 0.2856),
	Vector4(0.105, 0.35, 0.17, 0.1051),
]
const CLUSTER_CELL := 384
const CLUSTER_RADIUS := 128.0

var version: int
var half: float
var seed: int
var camp := Vector2.ZERO
var river := false
var regions: Array[Dictionary] = []
var nodes: Array[Dictionary] = []
var field: WorldField
var _legacy: LegacyWorldLayout
var _anchors: Array[Dictionary] = []
var _raw_cache: Dictionary = {}
var _accepted_cache: Dictionary = {}


func _init(world_seed: int, world_version := VERSION, populate := true) -> void:
	seed = world_seed
	version = (
		world_version
		if (
			world_version
			in [LEGACY_VERSION, V2_VERSION, V3_VERSION, V4_VERSION, V5_VERSION, VERSION]
		)
		else VERSION
	)
	half = half_for(version)
	if version == LEGACY_VERSION:
		_legacy = LegacyWorldLayout.new(seed)
		camp = _legacy.camp
		river = _legacy.river
		regions = _legacy.regions
		nodes = _legacy.nodes
		return
	field = WorldField.new(seed, version)
	river = field.unit(WorldField.RIVER, Vector2i.ZERO) < 0.33
	_choose_camp()
	_make_anchors()
	if populate and version < V5_VERSION:
		for chunk in finite_chunks(version):
			nodes.append_array(resource_chunk(chunk))


func _choose_camp() -> void:
	# Fixed bounded search in seed-keyed safe bands. No dependence on chunk order.
	# Ocean/height collision is not implemented; all non-river terrain is walkable.
	for attempt in 24:
		var cell := Vector2i(attempt, 0)
		var x := floori(field.unit(WorldField.CAMP, cell, 1) * 41.0) - 20
		if river:
			if field.unit(WorldField.CAMP, cell, 2) < 0.5:
				x = -20 + floori(field.unit(WorldField.CAMP, cell, 1) * 13.0)
			else:
				x = 29 + floori(field.unit(WorldField.CAMP, cell, 1) * 2.0)
		var y := -18 + floori(field.unit(WorldField.CAMP, cell, 3) * 37.0)
		var point := Vector2(x, y) * Units.TILE_PX
		if _safe_camp(point):
			camp = point
			return
	camp = Vector2(-512, 0) if river else Vector2.ZERO


func _safe_camp(point: Vector2) -> bool:
	if absf(point.x) + 300 > HALF or absf(point.y) + 300 > HALF:
		return false
	if river and FirstTrail.RIVER.grow(304).has_point(point):
		return false
	return true


func _make_anchors() -> void:
	# Guaranteed approachable ingredients and growth outside the camp clearing.
	var rotation := field.unit(WorldField.STARTERS, Vector2i.ZERO) * TAU
	for i in 8:
		var point := camp + Vector2.from_angle(rotation + TAU * i / 8.0) * 112.0
		_anchors.append(
			{
				"kind": "ground_stone" if i % 2 == 0 else "ground_stick",
				"point": point,
				"key": Vector3i(WorldField.STARTERS, i, 0)
			}
		)
	for i in 6:
		var point := camp + Vector2.from_angle(rotation + TAU * i / 6.0) * 288.0
		_anchors.append(
			{
				"kind": "tree" if i % 2 == 0 else "bush",
				"point": point,
				"key": Vector3i(WorldField.STARTERS, i, 1)
			}
		)
	if river:
		for kind: String in FirstTrail.GROVE_NODES:
			var points: Array = FirstTrail.GROVE_NODES[kind]
			for i in points.size():
				var point: Vector2 = points[i]
				# The old second twig is 23px from a bush. Keep v1 exact, but
				# move it slightly on v2 to honor the uniform 28px spacing.
				if kind == "ground_stick" and i == 1:
					point += Vector2(20, 4)
				_anchors.append(
					{
						"kind": kind,
						"point": point,
						"key": Vector3i(WorldField.GROVE, RESOURCE_KINDS.find(kind), i)
					}
				)


## Saturate unrepresentable external coordinates rather than wrapping them
## into a playable chunk. Ordinary signed coordinates use exact floor ownership.
static func chunk_for(point: Vector2) -> Vector2i:
	return Vector2i(_chunk_axis(point.x), _chunk_axis(point.y))


static func _chunk_axis(value: float) -> int:
	var scaled := value / CHUNK_PX
	if scaled >= 2147483647.0:
		return 2147483647
	if scaled <= -2147483648.0:
		return -2147483648
	return floori(scaled)


static func half_for(profile: int) -> float:
	if profile >= V5_VERSION:
		return STREAM_HALF
	return LARGE_HALF if profile == V4_VERSION else HALF


func playable_half() -> float:
	return half - STREAM_GUARD_MARGIN if version >= V5_VERSION else half


func playable_bounds() -> Rect2:
	var extent := playable_half()
	return Rect2(-Vector2.ONE * extent, Vector2.ONE * extent * 2.0)


## Streaming callers request individual chunks, never allocate the 16M-chunk domain.
static func finite_chunks(profile := VERSION) -> Array[Vector2i]:
	if profile >= V5_VERSION:
		return []
	var extent := half_for(profile)
	var chunks: Array[Vector2i] = []
	for y in range(floori(-extent / CHUNK_PX), ceili(extent / CHUNK_PX)):
		for x in range(floori(-extent / CHUNK_PX), ceili(extent / CHUNK_PX)):
			chunks.append(Vector2i(x, y))
	return chunks


## Check signed integer coordinates *before* any Vector2i multiplication.
## Otherwise a far chunk such as 8388608*512 wraps to zero on int32.
func _chunk_in_world(chunk: Vector2i) -> bool:
	return _index_in_world(chunk, CHUNK_PX)


func _index_in_world(index: Vector2i, size: int) -> bool:
	var low := floori(-half / float(size))
	var high := ceili(half / float(size))
	return index.x >= low and index.x < high and index.y >= low and index.y < high


func biome_at(point: Vector2) -> String:
	if _legacy != null:
		return _legacy.biome_at(point)
	return field.sample(point).get("biome", "")


func reserved(point: Vector2) -> bool:
	return river and (FirstTrail.reserved(point) or FirstTrail.GROVE.has_point(point))


func _in_world(point: Vector2) -> bool:
	return point.x >= -half and point.x < half and point.y >= -half and point.y < half


func _raw(cell: Vector2i) -> Dictionary:
	if (
		version >= V5_VERSION
		and (_raw_cache.size() >= MAX_QUERY_CACHE or _accepted_cache.size() >= MAX_QUERY_CACHE)
	):
		_clear_query_cache()
	if not _index_in_world(cell, CELL):
		return {}
	if _raw_cache.has(cell):
		return _raw_cache[cell]
	var result := _make_candidate(cell)
	_raw_cache[cell] = result
	return result


func _make_candidate(cell: Vector2i) -> Dictionary:
	if not _index_in_world(cell, CELL):
		return {}
	var point := (
		Vector2(cell) * CELL
		+ Vector2(8.0, 8.0)
		+ (
			Vector2(
				field.unit(WorldField.RESOURCE, cell, 0), field.unit(WorldField.RESOURCE, cell, 1)
			)
			* (CELL - 16.0)
		)
	)
	if not _in_world(point) or point.distance_to(camp) < 90.0 or reserved(point):
		return {}
	var sample := field.sample(point)
	if sample.is_empty():
		return {}
	var weights: Vector4 = sample.weights
	var rates := _resource_rates(weights)
	# Growth is not generated inside the 8-tile clearing; loose pieces remain.
	if point.distance_to(camp) < 256.0:
		rates.x = 0.0
		rates.y = 0.0
	var total := rates.x + rates.y + rates.z + rates.w
	if field.unit(WorldField.RESOURCE, cell, 2) >= total * 0.22 * _cluster_multiplier(point):
		return {}
	for node in _anchors:
		if point.distance_squared_to(node.point) < MIN_SPACING * MIN_SPACING:
			return {}
	var selection := field.unit(WorldField.RESOURCE, cell, 3) * total
	var kind := 0
	while kind < 3 and selection >= rates[kind]:
		selection -= rates[kind]
		kind += 1
	return {
		"cell": cell,
		"point": point,
		"kind": RESOURCE_KINDS[kind],
		"rank": WorldField.keyed_hash(seed, WorldField.RESOURCE, cell.x, cell.y, 4)
	}


## Keep the legacy arithmetic order (not just equivalent decimal rates).
func _resource_rates(weights: Vector4) -> Vector4:
	var rates := Vector4.ZERO
	if version < V6_VERSION:
		for i in 4:
			rates += DENSITY[i] * weights[i]
		return rates * BASE_DENSITY
	for i in 4:
		rates += REGIONAL_RATES[i] * weights[i]
	return rates


## Exactly one keyed site per signed lattice cell, radius confined to that
## cell even at extreme jitter. No candidate identity/spacing/order changes.
func _cluster_multiplier(point: Vector2) -> float:
	if version < V6_VERSION:
		return 1.0
	var cell := Vector2i(floori(point.x / CLUSTER_CELL), floori(point.y / CLUSTER_CELL))
	var jitter := (
		(
			Vector2(
				field.unit(WorldField.RESOURCE_CLUSTER, cell, 0),
				field.unit(WorldField.RESOURCE_CLUSTER, cell, 1)
			)
			* 128.0
		)
		- Vector2.ONE * 64.0
	)
	var center := Vector2(cell) * CLUSTER_CELL + Vector2.ONE * 192.0 + jitter
	var local := 0.98 + 0.22 * (1.0 - smoothstep(0.0, CLUSTER_RADIUS, point.distance_to(center)))
	return lerpf(1.0, local, smoothstep(512.0, 768.0, point.distance_to(camp)))


func _accepted(cell: Vector2i) -> Dictionary:
	if not _index_in_world(cell, CELL):
		return {}
	if _accepted_cache.has(cell):
		return _accepted_cache[cell]
	var candidate := _raw(cell)
	if not candidate.is_empty():
		for y in range(-1, 2):
			for x in range(-1, 2):
				var other_cell := cell + Vector2i(x, y)
				if other_cell == cell:
					continue
				var other := _raw(other_cell)
				if (
					other.is_empty()
					or candidate.point.distance_squared_to(other.point) >= MIN_SPACING * MIN_SPACING
				):
					continue
				# Lower rank wins. Signed coordinate tie break gives a total order.
				if (
					other.rank < candidate.rank
					or (
						other.rank == candidate.rank
						and (
							other_cell.y < cell.y
							or (other_cell.y == cell.y and other_cell.x < cell.x)
						)
					)
				):
					_accepted_cache[cell] = {}
					return {}
	_accepted_cache[cell] = candidate
	return candidate


## Half-open chunk ownership by global cell, plus explicitly owned anchors.
## Conflict decisions inspect raw neighbor candidates including across edges,
## never the list of previously accepted resources or chunk load order.
func resource_chunk(chunk: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if not _chunk_in_world(chunk):
		return result
	if _legacy != null:
		for node in nodes:
			if chunk_for(node.point) == chunk:
				result.append(node)
		return result
	var start := chunk * CHUNK_CELLS
	for y in range(start.y, start.y + CHUNK_CELLS):
		for x in range(start.x, start.x + CHUNK_CELLS):
			var candidate := _accepted(Vector2i(x, y))
			if not candidate.is_empty():
				result.append(
					{
						"kind": candidate.kind,
						"point": candidate.point,
						"key": Vector3i(WorldField.RESOURCE, x, y)
					}
				)
	for node in _anchors:
		if chunk_for(node.point) == chunk:
			result.append(node.duplicate())
	if version >= V5_VERSION:
		_clear_query_cache()
	return result


func decor_allowed(point: Vector2) -> bool:
	if _legacy != null:
		return _legacy.decor_allowed(point)
	if not _in_world(point) or point.distance_to(camp) <= 112.0 or reserved(point):
		return false
	for node in _anchors:
		if point.distance_squared_to(node.point) < MIN_SPACING * MIN_SPACING:
			return false
	var cell := Vector2i(floori(point.x / CELL), floori(point.y / CELL))
	for y in range(-1, 2):
		for x in range(-1, 2):
			var candidate := _accepted(cell + Vector2i(x, y))
			if (
				not candidate.is_empty()
				and point.distance_squared_to(candidate.point) < MIN_SPACING * MIN_SPACING
			):
				return false
	return true


## Decorative candidates are independent cells too. Art variation has a
## separate domain; no draw from this stream alters resource or field values.
func decor_chunk(chunk: Vector2i) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if field == null or not _chunk_in_world(chunk):
		return result
	var count := floori(float(CHUNK_PX) / DECOR_CELL)
	var start := chunk * count
	for y in range(start.y, start.y + count):
		for x in range(start.x, start.x + count):
			var cell := Vector2i(x, y)
			if field.unit(WorldField.DECOR, cell, 0) > (0.035 if version >= V4_VERSION else 0.14):
				continue
			var point := (
				Vector2(cell) * DECOR_CELL
				+ Vector2(6, 6)
				+ (
					Vector2(
						field.unit(WorldField.DECOR, cell, 1), field.unit(WorldField.DECOR, cell, 2)
					)
					* (DECOR_CELL - 12)
				)
			)
			if not _in_world(point) or not decor_allowed(point):
				continue
			var kind := biome_at(point)
			if kind.is_empty():
				continue
			result.append(
				{
					"point": point,
					"key": Vector3i(WorldField.DECOR, x, y),
					"kind": kind,
					"variant": field.unit(WorldField.DECOR, cell, 3),
					"scale": field.unit(WorldField.DECOR, cell, 4),
					"seed": WorldField.keyed_hash(seed, WorldField.DECOR, x, y, 5)
				}
			)
	if version >= V5_VERSION:
		_clear_query_cache()
	return result


func _clear_query_cache() -> void:
	_raw_cache.clear()
	_accepted_cache.clear()


## Pure query memoization is bounded in streaming worlds; no visited-world cache.
func query_cache_size() -> int:
	return _raw_cache.size() + _accepted_cache.size()


## Shared samples include both edges, at global pixel coordinates. Future
## chunk mesh/texture consumers get identical values along a common boundary.
func terrain_grid(chunk: Vector2i, step := 32) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if field == null or step <= 0 or CHUNK_PX % step != 0:
		return result
	var start := Vector2(chunk) * CHUNK_PX
	if not WorldField.supports(start) or not WorldField.supports(start + Vector2.ONE * CHUNK_PX):
		return result
	for y in range(0, CHUNK_PX + 1, step):
		for x in range(0, CHUNK_PX + 1, step):
			var sample := field.sample(start + Vector2(x, y))
			if sample.is_empty():
				return []
			result.append(sample)
	return result
