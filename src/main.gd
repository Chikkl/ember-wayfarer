extends Node2D
## Prototype world: the player wakes up by a burning campfire in a small forest.

const NODE_SCENE := preload("res://src/world/resource_node.tscn")
const INNER_RADIUS := 1
const PREFETCH_RADIUS := 2
## -1 means a fresh world. Tests and captures set the legacy seed explicitly.
@export var world_seed := -1
@export var world_version := WorldLayout.VERSION
var layout: WorldLayout
## Visited chunks stay resident: never recreate a harvested stump/stone.
var _materialized: Dictionary = {}
var _pending_chunks: Array[Vector2i] = []
var _current_chunk := Vector2i(2147483647, 2147483647)
var _current_radius := -1
var _chunk_total_usec := 0
var _chunk_peak_usec := 0
var _camera_snap_frames := 0
var _restore_camera_smoothing := false

@onready var _world: Node2D = $World
@onready var _campfire: Node2D = $World/Campfire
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
	layout = WorldLayout.new(world_seed, world_version, world_version != WorldLayout.VERSION)
	world_version = layout.version
	_campfire.position = layout.camp
	_player.position = layout.camp + Vector2(36, 44)
	var camera: Camera2D = _player.get_node("Camera")
	camera.reset_smoothing()
	camera.force_update_scroll()
	if not layout.river:
		$FirstTrail.free()
		_player.recipe_tree.excluded_recipes.append(FirstTrail.BRIDGE)
	$Ground.setup(layout)
	if world_version == WorldLayout.VERSION:
		# Cover the final viewport transform after other idle callbacks.
		process_priority = 10
		_add_world_border()
		_refresh_nearby_chunks()
		_ensure_visible_chunks()
	else:
		for node in layout.nodes:
			_spawn_node(node.kind, node.point)
	print("world seed: %d (generation v%d)" % [world_seed, world_version])
	if not take.is_empty():
		_start_capture(take)
		if world_version == WorldLayout.VERSION:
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
	if "--world-version=1" in args:
		return WorldLayout.LEGACY_VERSION
	if "--world-version=2" in args:
		return WorldLayout.V2_VERSION
	if "--world-version=3" in args:
		return WorldLayout.V3_VERSION
	if "--world-version=4" in args:
		return WorldLayout.VERSION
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


func _spawn_node(node_id: String, point: Vector2) -> void:
	var node: ResourceNode = NODE_SCENE.instantiate()
	node.node_id = node_id
	node.position = point
	if world_version == WorldLayout.VERSION:
		node.world_art = true
		node.world_bounds = Rect2(-Vector2.ONE * layout.half, Vector2.ONE * layout.half * 2.0)
	_world.add_child(node)


## Synchronously guarantee the whole immediate neighborhood; the outer ring
## has ample lead at 128 px/s and is loaded at most one chunk per render frame.
## Revisited chunks retain their actual nodes and gameplay state.
func _process(_delta: float) -> void:
	if layout == null or world_version != WorldLayout.VERSION:
		return
	_refresh_nearby_chunks()
	_finish_camera_snap()
	_ensure_visible_chunks()
	if not _pending_chunks.is_empty():
		_materialize(_pending_chunks.pop_front())


func _refresh_nearby_chunks() -> void:
	var center := WorldLayout.chunk_for(_player.position)
	# Default viewport at zoom 1.5 fits the 3×3 immediate neighborhood.
	# Larger windows/zoom-out expand that ring, with margin for camera lag.
	var camera: Camera2D = _player.get_node("Camera")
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
	# A zoom/resize can alter the visible canvas transform without moving
	# the player to a different chunk. Force its current value before coverage.
	if radius != _current_radius:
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
	# Camera smoothing and the engine's transform interpolation are different.
	# Discontinuous movement must not interpolate the old player transform.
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
		camera.force_update_scroll()
		_restore_camera_smoothing = false


func _materialize(chunk: Vector2i) -> void:
	if _materialized.has(chunk) or not layout._chunk_in_world(chunk):
		return
	var started := Time.get_ticks_usec()
	_materialized[chunk] = true
	for node in layout.resource_chunk(chunk):
		_spawn_node(node.kind, node.point)
	$Ground.materialize_chunk(chunk)
	var elapsed := Time.get_ticks_usec() - started
	_chunk_total_usec += elapsed
	_chunk_peak_usec = maxi(_chunk_peak_usec, elapsed)


func materialized_chunk_count() -> int:
	return _materialized.size()


## Diagnostic counters; no claim that visited chunks are ever unloaded.
func materialization_stats() -> Dictionary:
	return {
		"chunks": _materialized.size(),
		"mean_usec": float(_chunk_total_usec) / maxi(1, _materialized.size()),
		"peak_usec": _chunk_peak_usec
	}


## The actual camera transform can briefly lag a discontinuous spawn/teleport.
## Cover what it shows too, not just the player's chunk. Ordinary movement
## finds these already prefetched, so this is a cheap no-op per render frame.
func _visible_chunks() -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if world_version != WorldLayout.VERSION:
		return result
	var inverse := get_viewport().get_canvas_transform().affine_inverse()
	var visible := get_viewport().get_visible_rect()
	var first := WorldLayout.chunk_for(inverse * visible.position)
	var last := WorldLayout.chunk_for(inverse * visible.end)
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
	var missing := 0
	for chunk in _visible_chunks():
		if not _materialized.has(chunk):
			missing += 1
	return missing


## The expanded finite resource/terrain extent is a real playable map. A thin
## outboard collision wall prevents walking onto ungenerated ground. Existing
## profiles retain their historical behavior.
func _add_world_border() -> void:
	var bounds := Rect2(-Vector2.ONE * layout.half, Vector2.ONE * layout.half * 2.0)
	_build_mode.world_bounds = bounds
	var width := 256.0
	var span := bounds.size.x + width * 2.0
	for rect in [
		Rect2(-layout.half - width, -layout.half - width, width, span),
		Rect2(layout.half, -layout.half - width, width, span),
		Rect2(-layout.half - width, -layout.half - width, span, width),
		Rect2(-layout.half - width, layout.half, span, width)
	]:
		var wall := StaticBody2D.new()
		var collision := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = rect.size
		collision.shape = shape
		wall.position = rect.get_center()
		wall.add_child(collision)
		_world.add_child(wall)
