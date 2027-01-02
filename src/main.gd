extends Node2D
## Prototype world: the player wakes up by a burning campfire in a small forest.

const NODE_SCENE := preload("res://src/world/resource_node.tscn")
const INNER_RADIUS := 1
const PREFETCH_RADIUS := 2
## One farther ring prevents load/unload oscillation at chunk boundaries.
const STREAM_KEEP_MARGIN := 2
const MAX_STREAM_RADIUS := 4
## -1 means a fresh world. Tests and captures set the legacy seed explicitly.
@export var world_seed := -1
@export var world_version := WorldLayout.VERSION
var layout: WorldLayout
## V4 retains visited chunks. V5 maps active chunks to their original-key nodes.
var _materialized: Dictionary = {}
var _pending_chunks: Array[Vector2i] = []
var _current_chunk := Vector2i(2147483647, 2147483647)
var _current_radius := -1
var _chunk_total_usec := 0
var _chunk_peak_usec := 0
var _camera_snap_frames := 0
var _restore_camera_smoothing := false
var _stream_time := 0.0
var _stream_loaded_total := 0
var _stream_unloaded_total := 0
var _stream_peak_active := 0
## Only changed resources (including permanently uprooted stump tombstones).
var _mutations: Dictionary = {}
var _at_numeric_limit := false
var _visible_domain_error := false

@onready var _world: Node2D = $World
@onready var _campfire: Campfire = $World/Campfire
@onready var _player: Player = $World/Player
@onready var _hud: Hud = $Hud
@onready var _build_mode: BuildMode = $World/BuildMode


func _ready() -> void:
	_build_mode.setup(_player)
	_player.build_mode = _build_mode
	var args := OS.get_cmdline_user_args()
	var take := CaptureDirector.take_from_args(args)
	world_version = _choose_version(args, take)
	world_seed = _choose_seed(args, take)
	layout = WorldLayout.new(world_seed, world_version, world_version < WorldLayout.V4_VERSION)
	world_version = layout.version
	_player.static_world_art = world_version >= WorldLayout.V5_VERSION
	_hud.set_polished_bars(_player.static_world_art)
	_player.progression.mastery_enabled = world_version >= WorldLayout.V5_VERSION
	if world_version >= WorldLayout.V6_VERSION:
		if not _player.stamina.configure_rested(GameData.params("comfort")):
			push_error("Invalid rested configuration; bonus disabled")
	_campfire.static_world_art = _player.static_world_art
	_campfire.position = layout.camp
	_player.position = layout.camp + Vector2(36, 44)
	var camera: Camera2D = _player.get_node("Camera")
	camera.reset_smoothing()
	camera.force_update_scroll()
	if not layout.river:
		$FirstTrail.free()
		_player.recipe_tree.excluded_recipes.append(FirstTrail.BRIDGE)
	$Ground.setup(layout)
	if world_version >= WorldLayout.V4_VERSION:
		# Cover the final viewport transform after other idle callbacks.
		process_priority = 10
		if world_version >= WorldLayout.V5_VERSION:
			_set_stream_camera_limits(camera)
		_add_world_border()
		_refresh_nearby_chunks()
		_ensure_visible_chunks()
	else:
		for node in layout.nodes:
			_spawn_node(node.kind, node.point)
	print("world seed: %d (generation v%d)" % [world_seed, world_version])
	if not take.is_empty():
		_start_capture(take)
		if world_version >= WorldLayout.V4_VERSION:
			_refresh_nearby_chunks()
			_ensure_visible_chunks()


func _choose_seed(args: PackedStringArray, take: String) -> int:
	if not take.is_empty():
		return int(CaptureTakes.ALL.get(take, {}).get("world_seed", WorldLayout.LEGACY_SEED))
	if world_seed != -1:
		return world_seed
	for arg in args:
		if arg.begins_with("--seed=") and arg.trim_prefix("--seed=").is_valid_int():
			return arg.trim_prefix("--seed=").to_int()
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi()


func _choose_version(args: PackedStringArray, take: String) -> int:
	if not take.is_empty():
		return int(CaptureTakes.ALL.get(take, {}).get("world_version", WorldLayout.LEGACY_VERSION))
	for profile in [
		WorldLayout.LEGACY_VERSION,
		WorldLayout.V2_VERSION,
		WorldLayout.V3_VERSION,
		WorldLayout.V4_VERSION,
		WorldLayout.V5_VERSION,
		WorldLayout.VERSION
	]:
		if "--world-version=%d" % profile in args:
			return profile
	return world_version


## Capture mode for reels and visual reviews: docs/captures.md, "Режим съёмки".
func _start_capture(take: String) -> void:
	if take not in CaptureTakes.ALL:
		push_error("Unknown capture take '%s', known: %s" % [take, CaptureTakes.ALL.keys()])
		get_tree().quit(1)
		return
	var problems := CaptureDirector.take_problems(CaptureTakes.ALL[take])
	if not problems.is_empty():
		push_error("Capture take '%s': %s" % [take, "; ".join(problems)])
		get_tree().quit(1)
		return
	_hud.hide_text()
	var director := CaptureDirector.new()
	director.setup(CaptureTakes.ALL[take], _player, _campfire, _hud, layout)
	add_child(director)


func _spawn_node(node_id: String, point: Vector2) -> ResourceNode:
	var node: ResourceNode = NODE_SCENE.instantiate()
	node.node_id = node_id
	node.position = point
	if world_version >= WorldLayout.V5_VERSION and node_id == "tree":
		node.tree_art_species = TreeSpeciesArt.choose(layout.field, point)
	if world_version >= WorldLayout.V4_VERSION:
		node.world_bounds = layout.playable_bounds()
	_world.add_child(node)
	return node


## Synchronously guarantee the whole immediate neighborhood; the outer ring
## has ample lead at 128 px/s and is loaded at most one chunk per render frame.
## V5 keeps only nearby generated objects; changed state is stored on retirement.
func _process(delta: float) -> void:
	if layout == null or world_version < WorldLayout.V4_VERSION:
		return
	if world_version >= WorldLayout.V5_VERSION:
		_stream_time += delta
	_refresh_nearby_chunks()
	_finish_camera_snap()
	_ensure_visible_chunks()
	if not _pending_chunks.is_empty():
		_materialize(_pending_chunks.pop_front())
	if world_version >= WorldLayout.V5_VERSION:
		_retire_distant_chunks()
		_note_numeric_limit()


func _refresh_nearby_chunks() -> void:
	var center := WorldLayout.chunk_for(_player.position)
	# Default viewport at zoom 1.5 fits the 3×3 immediate neighborhood.
	# Larger windows/zoom-out expand that ring, with margin for camera lag.
	var camera: Camera2D = _player.get_node("Camera")
	if world_version >= WorldLayout.V5_VERSION:
		_limit_stream_zoom(camera)
	var view := get_viewport().get_visible_rect().size / camera.zoom
	var radius := maxi(
		INNER_RADIUS, ceili((maxf(view.x, view.y) * 0.5 + 32.0) / WorldLayout.CHUNK_PX)
	)
	if center == _current_chunk and radius == _current_radius:
		return
	# The old camera transform still interpolates from the origin after a seed
	# moves spawn; it can also lag a debug/capture teleport by kilometers. Snap
	# only on initial materialization or a discontinuous movement, never during
	# ordinary walking (which crosses at most one chunk per update).
	if (
		_current_radius < 0
		or absi(center.x - _current_chunk.x) > 1
		or absi(center.y - _current_chunk.y) > 1
	):
		_begin_camera_snap(camera)
	if world_version >= WorldLayout.V4_VERSION and radius != _current_radius:
		camera.force_update_scroll()
	_current_chunk = center
	_current_radius = radius
	_pending_chunks.clear()
	var outer := radius + PREFETCH_RADIUS - INNER_RADIUS
	for y in range(-outer, outer + 1):
		for x in range(-outer, outer + 1):
			var chunk := center + Vector2i(x, y)
			if _materialized.has(chunk) or not layout._chunk_in_world(chunk):
				continue
			if absi(x) <= radius and absi(y) <= radius:
				_materialize(chunk)
			else:
				_pending_chunks.append(chunk)


## Disable smoothing across actual engine frames during a discontinuous spawn
## or debug/capture teleport. Restoring it in the same frame can interpolate
## over kilometers of unmaterialized chunks before the camera updates.
func _begin_camera_snap(camera: Camera2D) -> void:
	_restore_camera_smoothing = _restore_camera_smoothing or camera.position_smoothing_enabled
	camera.position_smoothing_enabled = false
	_camera_snap_frames = 2
	if world_version >= WorldLayout.V4_VERSION:
		_player.reset_physics_interpolation()
		camera.reset_physics_interpolation()
	_align_camera(camera)


func _align_camera(camera: Camera2D) -> void:
	_player.force_update_transform()
	camera.force_update_transform()
	camera.align()
	camera.reset_smoothing()
	camera.force_update_scroll()


func _finish_camera_snap() -> void:
	if _camera_snap_frames <= 0:
		return
	var camera: Camera2D = _player.get_node("Camera")
	_align_camera(camera)
	_camera_snap_frames -= 1
	if _camera_snap_frames == 0:
		# No jump remains when returning to the ordinary smoothed camera.
		camera.position_smoothing_enabled = _restore_camera_smoothing
		camera.reset_smoothing()
		if world_version >= WorldLayout.V4_VERSION:
			camera.force_update_scroll()
		_restore_camera_smoothing = false


func _materialize(chunk: Vector2i) -> void:
	if _materialized.has(chunk) or not layout._chunk_in_world(chunk):
		return
	var started := Time.get_ticks_usec()
	if world_version >= WorldLayout.V5_VERSION:
		var active := {}
		_materialized[chunk] = active
		for entry in layout.resource_chunk(chunk):
			# Render the tiny numerical apron, but do not place unreachable loot
			# beyond the actual technical collision guard.
			if not layout.playable_bounds().has_point(entry.point):
				continue
			var state: Dictionary = _mutations.get(entry.key, {})
			if state.get("removed", false):
				continue
			var node := _spawn_node(entry.kind, entry.point)
			active[entry.key] = node
			if not state.is_empty():
				node.restore_stream_snapshot(state, _stream_time - float(state.saved_at))
		_stream_loaded_total += 1
		_stream_peak_active = maxi(_stream_peak_active, _materialized.size())
	else:
		_materialized[chunk] = true
		for node in layout.resource_chunk(chunk):
			_spawn_node(node.kind, node.point)
	$Ground.materialize_chunk(chunk)
	var elapsed := Time.get_ticks_usec() - started
	_chunk_total_usec += elapsed
	_chunk_peak_usec = maxi(_chunk_peak_usec, elapsed)


## Original key ownership survives a relocated stick and a permanently removed
## stump. Detach first so a rapid reload cannot see both old and new nodes.
func _retire_chunk(chunk: Vector2i) -> void:
	if not _materialized.has(chunk):
		return
	var active: Dictionary = _materialized[chunk]
	for key in active:
		var node: ResourceNode = active[key] if is_instance_valid(active[key]) else null
		if node == null or node.is_queued_for_deletion():
			_mutations[key] = {"removed": true}
		else:
			var state := node.stream_snapshot()
			if not state.is_empty():
				state.saved_at = _stream_time
				_mutations[key] = state
		if is_instance_valid(node):
			_world.remove_child(node)
			node.queue_free()
	$Ground.unmaterialize_chunk(chunk)
	_materialized.erase(chunk)
	_stream_unloaded_total += 1


func _retire_distant_chunks() -> void:
	var keep := _current_radius + STREAM_KEEP_MARGIN
	var visible := _visible_chunks()
	for chunk: Vector2i in _materialized.keys():
		var distance := chunk - _current_chunk
		if maxi(absi(distance.x), absi(distance.y)) > keep and chunk not in visible:
			_retire_chunk(chunk)


func materialized_chunk_count() -> int:
	return _materialized.size()


## Diagnostics: chunks is active, loaded counts materializations including revisits.
func materialization_stats() -> Dictionary:
	var count := (
		_stream_loaded_total if world_version >= WorldLayout.V5_VERSION else _materialized.size()
	)
	return {
		"chunks": _materialized.size(),
		"mean_usec": float(_chunk_total_usec) / maxi(1, count),
		"peak_usec": _chunk_peak_usec,
		"loaded": count,
		"unloaded": _stream_unloaded_total,
		"peak_active": _stream_peak_active,
		"mutations": _mutations.size(),
		"query_cache": layout.query_cache_size()
	}


## V5 uses the full supported field domain. A camera limit at the true numeric
## guard keeps its view inside valid terrain even near that far-away boundary.
func _set_stream_camera_limits(camera: Camera2D) -> void:
	# Fractional zoom/inverse float32 can overshoot an exact 2^20 limit by
	# one subpixel. The physical guard sits further inside the 16px apron.
	var extent := int(layout.half) - WorldLayout.STREAM_CAMERA_INSET
	camera.limit_left = -extent
	camera.limit_top = -extent
	camera.limit_right = extent
	camera.limit_bottom = extent
	camera.limit_smoothed = false


## The game has no user zoom control, but cap debug zoom/window-induced active
## radius so no malformed view can request the complete coordinate domain.
func _limit_stream_zoom(camera: Camera2D) -> void:
	var size := get_viewport().get_visible_rect().size
	var minimum := maxf(size.x, size.y) / (2.0 * (MAX_STREAM_RADIUS * WorldLayout.CHUNK_PX - 40.0))
	var zoom := Vector2(maxf(camera.zoom.x, minimum), maxf(camera.zoom.y, minimum))
	if zoom != camera.zoom:
		camera.zoom = zoom
		camera.force_update_scroll()


func _note_numeric_limit() -> void:
	var at := _player.position
	var distance_to_limit := layout.playable_half() - maxf(absf(at.x), absf(at.y))
	if distance_to_limit <= WorldLayout.CHUNK_PX and not _at_numeric_limit:
		_at_numeric_limit = true
		var camera: Camera2D = _player.get_node("Camera")
		FloatingText.spawn(
			_world, camera.get_screen_center_position(), "Технический предел координат", Color.WHITE
		)
	elif distance_to_limit > 2.0 * WorldLayout.CHUNK_PX:
		_at_numeric_limit = false


## The actual camera transform can briefly lag a discontinuous spawn/teleport.
## Cover what it shows too, not just the player's chunk. Ordinary movement
## finds these already prefetched, so this is a cheap no-op per render frame.
func _visible_chunks() -> Array[Vector2i]:
	_visible_domain_error = false
	var result: Array[Vector2i] = []
	if world_version < WorldLayout.V4_VERSION:
		return result
	var inverse := get_viewport().get_canvas_transform().affine_inverse()
	var visible := get_viewport().get_visible_rect()
	var first_point := inverse * visible.position
	var last_point := inverse * visible.end
	if world_version >= WorldLayout.V5_VERSION:
		_visible_domain_error = (
			not WorldField.supports(first_point) or not WorldField.supports(last_point)
		)
	var first := WorldLayout.chunk_for(first_point)
	var last := WorldLayout.chunk_for(last_point)
	if (
		world_version >= WorldLayout.V5_VERSION
		and (
			last.x - first.x > 2 * MAX_STREAM_RADIUS + 2
			or last.y - first.y > 2 * MAX_STREAM_RADIUS + 2
		)
	):
		# A stale extreme debug transform must not enumerate the world. The
		# zoom guard will refresh it before the next normal render frame.
		_visible_domain_error = true
		return result
	var lower := floori(-layout.half / WorldLayout.CHUNK_PX)
	var upper := ceili(layout.half / WorldLayout.CHUNK_PX) - 1
	for y in range(maxi(lower, first.y), mini(upper, last.y) + 1):
		for x in range(maxi(lower, first.x), mini(upper, last.x) + 1):
			result.append(Vector2i(x, y))
	return result


func _ensure_visible_chunks() -> void:
	for chunk in _visible_chunks():
		if not _materialized.has(chunk):
			_materialize(chunk)


func missing_visible_chunks() -> int:
	var chunks := _visible_chunks()
	# Do not hide unsupported/oversized views behind a clipped empty list.
	var missing := 1 if _visible_domain_error else 0
	for chunk in chunks:
		if not _materialized.has(chunk):
			missing += 1
	return missing


## V4 has its original finite sandbox; V5 only has the much farther numerical
## guard of the supported field domain. Historical profiles remain unchanged.
func _add_world_border() -> void:
	var bounds := layout.playable_bounds()
	_build_mode.world_bounds = bounds
	var extent := layout.playable_half()
	var width := 256.0
	var span := bounds.size.x + width * 2.0
	for rect in [
		Rect2(-extent - width, -extent - width, width, span),
		Rect2(extent, -extent - width, width, span),
		Rect2(-extent - width, -extent - width, span, width),
		Rect2(-extent - width, extent, span, width)
	]:
		var wall := StaticBody2D.new()
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collision.shape = shape
		wall.position = rect.get_center()
		wall.add_child(collision)
		_world.add_child(wall)
