extends Node2D
## Prototype world: the player wakes up by a burning campfire in a small forest.

const NODE_SCENE := preload("res://src/world/resource_node.tscn")
## -1 means a fresh world. Tests and captures set the legacy seed explicitly.
@export var world_seed := -1
@export var world_version := WorldLayout.VERSION
var layout: WorldLayout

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
	layout = WorldLayout.new(world_seed, world_version)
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
	for node in layout.nodes:
		_spawn_node(node.kind, node.point)
	print("world seed: %d (generation v%d)" % [world_seed, world_version])
	if not take.is_empty():
		_start_capture(take)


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
	director.setup(CaptureTakes.ALL[take], _player, _campfire, _hud)
	add_child(director)


func _spawn_node(node_id: String, point: Vector2) -> void:
	var node: ResourceNode = NODE_SCENE.instantiate()
	node.node_id = node_id
	node.position = point
	_world.add_child(node)
