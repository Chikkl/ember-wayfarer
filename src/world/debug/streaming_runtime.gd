extends Node
## Developer-only actual Input walk across the former v4 edge; never used by F5
## and not a staged user-facing playtest. Headless measurements are CPU only.

const MAIN := preload("res://src/main.tscn")
const SEED := 3206458436
const WALK_SECONDS := 90.0

var _main: Node2D
var _player: Player
var _elapsed := 0.0
var _distance := 0.0
var _previous := Vector2.ZERO
var _stall := 0.0
var _detour_left := 0.0
var _detour_sign := 1.0
var _missing_peak := 0
var _active_peak := 0
var _resource_peak := 0
var _frame := 0
var _starting_memory := 0.0
var _node_peak := 0.0
var _memory_peak := 0.0
var _basket: Building
var _loot: GroundItem


func _ready() -> void:
	process_priority = 20
	process_physics_priority = -1
	_main = MAIN.instantiate()
	_main.world_seed = SEED
	add_child(_main)
	_player = _main.get_node("World/Player")
	_player.position = Vector2(WorldLayout.LARGE_HALF - 120.0, 0.0)
	_main._refresh_nearby_chunks()
	_previous = _player.position
	# Representative global changed entities remain live, not generated again.
	_basket = Building.blueprint("basket", _previous + Vector2(0, 128))
	_player.get_parent().add_child(_basket)
	_basket.complete()
	_basket.storage.add("stick", 4)
	_loot = GroundItem.new()
	_loot.position = _previous + Vector2(0, 192)
	_loot.land_at = _loot.position
	_loot.item_id = "log"
	_loot.count = 3
	_loot.wait_for_player_to_leave = true
	_player.get_parent().add_child(_loot)
	_starting_memory = Performance.get_monitor(Performance.MEMORY_STATIC)


func _physics_process(delta: float) -> void:
	if _player == null:
		return
	_elapsed += delta
	var movement := _player.position - _previous
	_distance += movement.length()
	_previous = _player.position
	if _elapsed >= WALK_SECONDS:
		_finish()
		return
	if _detour_left > 0.0:
		_detour_left -= delta
		_hold(Vector2(0, _detour_sign))
		return
	_stall = _stall + delta if movement.x < 0.25 else 0.0
	if _stall > 0.25:
		# Step around a trunk instead of bypassing gameplay by teleporting.
		_detour_sign = -_detour_sign
		_detour_left = 0.55
		_stall = 0.0
		_hold(Vector2(0, _detour_sign))
	else:
		_hold(Vector2.RIGHT)


func _hold(direction: Vector2) -> void:
	for action: String in CaptureDirector.move_strengths(direction):
		var strength: float = CaptureDirector.move_strengths(direction)[action]
		if strength > 0.0:
			Input.action_press(action, strength)
		else:
			Input.action_release(action)


func _process(_delta: float) -> void:
	if _main == null:
		return
	_missing_peak = maxi(_missing_peak, _main.missing_visible_chunks())
	_active_peak = maxi(_active_peak, _main.materialized_chunk_count())
	_frame += 1
	if _frame % 60 == 0:
		var count := 0
		for child in _player.get_parent().get_children():
			if child is ResourceNode:
				count += 1
		_resource_peak = maxi(_resource_peak, count)
		_node_peak = maxf(_node_peak, Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		_memory_peak = maxf(_memory_peak, Performance.get_monitor(Performance.MEMORY_STATIC))


func _finish() -> void:
	_hold(Vector2.ZERO)
	var stats: Dictionary = _main.materialization_stats()
	var result := {
		"elapsed_s": _elapsed,
		"distance_px": _distance,
		"final_x": _player.position.x,
		"active_peak_post_frame": _active_peak,
		"natural_resource_peak": _resource_peak,
		"missing_visible_peak": _missing_peak,
		"engine_node_peak": _node_peak,
		"engine_static_start_bytes": _starting_memory,
		"engine_static_peak_bytes": _memory_peak,
		"basket_retained": is_instance_valid(_basket) and _basket.storage.count("stick") == 4,
		"loot_retained": is_instance_valid(_loot) and _loot.count == 3,
		"stream": stats
	}
	print("streaming runtime: ", result)
	var good := _missing_peak == 0 and _player.position.x > WorldLayout.LARGE_HALF + 2000.0
	good = good and _active_peak <= 49 and int(stats.unloaded) > 0
	good = good and bool(result.basket_retained) and bool(result.loot_retained)
	get_tree().quit(0 if good else 1)
