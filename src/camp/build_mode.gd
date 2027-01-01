class_name BuildMode
extends Node2D
## Build mode: a preview of the chosen building follows the cursor, snapped to
## tiles; a left click puts a blueprint there, a right click leaves the mode.
## Without a chosen building it is the mode for taking buildings down (B).
## The cursor comes from mouse events, so capture mode can place buildings too.
## Rules: docs/systems/crafting.md, "Постройки". Values: data/crafting.json.

signal placed(building: Building)

const VALID_COLOR := Color(0.55, 0.95, 0.45, 0.35)
const INVALID_COLOR := Color(1.0, 0.35, 0.3, 0.35)
const COMFORT_BORDER_COLOR := Color(1.0, 0.7, 0.35, 0.6)
const TEARDOWN_OUTLINE_COLOR := Color(1.0, 0.6, 0.3, 0.8)

var active := false
## Empty in old profiles; v4 prevents building outside finite playable map.
var world_bounds := Rect2()
## The building to place, "" in the mode for taking buildings down.
var recipe_id := ""

var _player: Player
var _cursor_screen := Vector2.ZERO
var _valid := false
var _build_radius_px: float


func setup(player: Player) -> void:
	_player = player
	_build_radius_px = float(GameData.params("crafting").build_radius) * Units.TILE_PX
	z_index = 20


func start(building_id: String) -> void:
	recipe_id = building_id
	active = true
	queue_redraw()


## The mode for taking buildings down: no preview, buildings are outlined.
func start_dismantle() -> void:
	recipe_id = ""
	active = true
	queue_redraw()


func is_dismantling() -> bool:
	return active and recipe_id.is_empty()


func stop() -> void:
	active = false
	recipe_id = ""
	queue_redraw()


## The ground the preview takes, in world coordinates, snapped to tiles.
func preview_rect() -> Rect2:
	var cursor := get_viewport().get_canvas_transform().affine_inverse() * _cursor_screen
	var size: Dictionary = GameData.table("buildings")[recipe_id]
	var size_px := Vector2(int(size.width), int(size.height)) * Units.TILE_PX
	var top_left := ((cursor - size_px / 2.0) / Units.TILE_PX).round() * Units.TILE_PX
	return Rect2(top_left, size_px)


## Whether a blueprint fits at [param rect]: close enough to the player and
## clear of trees, stumps, bushes, buildings, the fire, the player, sticks,
## stones and piles.
func can_place(rect: Rect2) -> bool:
	if world_bounds.has_area() and not world_bounds.encloses(rect):
		return false
	if rect.get_center().distance_to(_player.global_position) > _build_radius_px:
		return false
	var trail := get_tree().get_first_node_in_group(FirstTrail.GROUP) as FirstTrail
	if trail != null and not FirstTrail.placement_allowed(rect, recipe_id):
		return false
	if recipe_id == FirstTrail.BRIDGE and trail == null:
		return false
	if _covers_ground_things(rect) or _overlaps_building(rect):
		return false
	var shape := RectangleShape2D.new()
	shape.size = rect.size - Vector2(2, 2)
	var query := PhysicsShapeQueryParameters2D.new()
	query.shape = shape
	query.transform = Transform2D(0.0, rect.get_center())
	if recipe_id == FirstTrail.BRIDGE and trail != null:
		query.exclude = [trail.gate_rid()]
	return get_world_2d().direct_space_state.intersect_shape(query, 1).is_empty()


## Sticks, stones and piles have no bodies, so the physics query misses them,
## and under a building they could not be picked up.
func _covers_ground_things(rect: Rect2) -> bool:
	for node: ResourceNode in get_tree().get_nodes_in_group(ResourceNode.GROUP):
		if node.visible and rect.has_point(node.global_position):
			return true
	for item: GroundItem in get_tree().get_nodes_in_group(GroundItem.GROUP):
		if rect.has_point(item.global_position):
			return true
	return false


## A building takes all its tiles, though only its base has a body and a seat
## has none.
func _overlaps_building(rect: Rect2) -> bool:
	for building: Building in get_tree().get_nodes_in_group(Building.BUILDINGS_GROUP):
		if building.footprint().intersects(rect):
			return true
	return false


## Puts a blueprint at the preview and leaves the mode. Null if it does not fit.
func place() -> Building:
	var rect := preview_rect()
	if not can_place(rect):
		return null
	var building := Building.blueprint(recipe_id, Vector2(rect.get_center().x, rect.end.y))
	get_parent().add_child(building)
	stop()
	placed.emit(building)
	return building


func _unhandled_input(event: InputEvent) -> void:
	if not active or _player.help_blocks_input():
		return
	if event is InputEventMouseMotion:
		_cursor_screen = event.position
	var click := event as InputEventMouseButton
	if click == null or not click.pressed:
		return
	_cursor_screen = click.position
	if click.button_index == MOUSE_BUTTON_LEFT and not recipe_id.is_empty():
		place()
		get_viewport().set_input_as_handled()
	elif click.button_index == MOUSE_BUTTON_RIGHT:
		stop()
		get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	if active:
		_valid = not recipe_id.is_empty() and can_place(preview_rect())
		queue_redraw()


func _draw() -> void:
	if not active:
		return
	for item: ComfortItem in get_tree().get_nodes_in_group(ComfortItem.GROUP):
		if not item.is_queued_for_deletion():
			_draw_radius(item.global_position, item.radius_px(), COMFORT_BORDER_COLOR)
	if recipe_id.is_empty():
		for building: Building in get_tree().get_nodes_in_group(Building.BUILDINGS_GROUP):
			draw_rect(building.footprint().grow(2.0), TEARDOWN_OUTLINE_COLOR, false, 2.0)
		return
	var rect := preview_rect()
	draw_rect(rect, VALID_COLOR if _valid else INVALID_COLOR)
	draw_rect(rect, Color(1, 1, 1, 0.6), false, 1.5)

	var preview_anchor := Vector2(rect.get_center().x, rect.end.y)
	var preview_color := Color(0.55, 0.95, 0.45, 0.6) if _valid else Color(1.0, 0.35, 0.3, 0.6)
	_draw_radius(preview_anchor, ComfortItem.radius_px_for(recipe_id), preview_color)


func _draw_radius(at: Vector2, radius: float, color: Color) -> void:
	if radius > 0.0:
		draw_arc(to_local(at), radius, 0.0, TAU, 96, color, 2.0, true)
