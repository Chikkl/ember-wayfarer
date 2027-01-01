extends GutTest

const MAIN := preload("res://src/main.tscn")

var scene: Node2D
var player: Player
var trail: FirstTrail
var mode: BuildMode


func before_each() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.world_2d = World2D.new()
	add_child_autofree(viewport)
	scene = MAIN.instantiate()
	scene.world_seed = WorldLayout.LEGACY_SEED
	scene.world_version = WorldLayout.LEGACY_VERSION
	viewport.add_child(scene)
	player = scene.get_node("World/Player")
	trail = scene.get_node("FirstTrail")
	mode = scene.get_node("World/BuildMode")
	player.position = Vector2(198, 32)
	await wait_physics_frames(3)


func after_each() -> void:
	for action in ["move_left", "move_right", "move_down", "move_up", "interact"]:
		Input.action_release(action)
	await wait_physics_frames(2)


func _walk(action: String, axis: int, goal: float) -> void:
	var direction := 1.0 if goal > player.position[axis] else -1.0
	Input.action_press(action)
	for i in 200:
		if (goal - player.position[axis]) * direction <= 2.0:
			break
		await wait_physics_frames(1)
	Input.action_release(action)
	await wait_physics_frames(5)


func test_water_blocks_both_banks_but_ford_is_open_without_progression() -> void:
	assert_eq(player.progression.level, 1)
	assert_false(player.crafting.available().has(FirstTrail.BRIDGE))
	Input.action_press("move_right")
	await wait_physics_frames(70)
	Input.action_release("move_right")
	await wait_physics_frames(5)
	assert_lt(player.position.x, FirstTrail.RIVER.position.x)
	await _walk("move_left", 0, 196)
	await _walk("move_down", 1, 288)
	assert_almost_eq(player.position.y, 288.0, 8.0)
	await _walk("move_right", 0, 360)
	assert_gt(player.position.x, FirstTrail.RIVER.end.x)
	await _walk("move_up", 1, 32)
	assert_almost_eq(player.position.y, 32.0, 8.0)
	Input.action_press("move_left")
	await wait_physics_frames(70)
	Input.action_release("move_left")
	await wait_physics_frames(5)
	assert_gt(player.position.x, FirstTrail.RIVER.end.x)
	assert_eq(player.progression.xp, 0)
	await _walk("move_right", 0, 448)
	assert_gt(player.position.x, 420.0)
	assert_false(trail.bridge_complete())
	await _walk("move_left", 0, 360)
	await _walk("move_down", 1, 288)
	await _walk("move_left", 0, 196)
	assert_lt(player.position.x, FirstTrail.RIVER.position.x)
	await _walk("move_up", 1, 32)
	assert_almost_eq(player.position.y, 32.0, 8.0)


func test_bridge_uses_normal_build_workflow_and_shortens_route_both_ways() -> void:
	player.progression.points = 2
	assert_true(player.recipe_tree.open("stonework", player.progression))
	assert_true(player.recipe_tree.open("carpentry", player.progression))
	assert_has(player.crafting.available(), FirstTrail.BRIDGE)
	mode.start("basket")
	assert_false(mode.can_place(Rect2(256, 96, 32, 32)))
	mode.start(FirstTrail.BRIDGE)
	assert_false(
		mode.can_place(Rect2(FirstTrail.SITE.position + Vector2(0, 32), FirstTrail.SITE.size))
	)
	assert_true(mode.can_place(FirstTrail.SITE))
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = player.get_viewport().get_canvas_transform() * FirstTrail.SITE.get_center()
	mode._unhandled_input(click)
	var bridge: Building = get_tree().get_first_node_in_group(Building.BUILDINGS_GROUP)
	assert_not_null(bridge)
	if bridge == null:
		return
	assert_true(bridge.is_blueprint)
	assert_false(trail.bridge_complete())
	Input.action_press("move_right")
	await wait_physics_frames(50)
	Input.action_release("move_right")
	await wait_physics_frames(5)
	assert_lt(player.position.x, FirstTrail.RIVER.position.x, "Unfinished bridge cannot be crossed")
	await _walk("move_left", 0, 198)
	player.inventory.add("log", 2)
	player.inventory.add("stick", 4)
	player.inventory.add("plait", 2)
	Input.action_press("interact")
	await wait_physics_frames(200)
	Input.action_release("interact")
	await wait_physics_frames(3)
	assert_false(bridge.is_blueprint)
	assert_true(trail.bridge_complete())
	assert_eq(player.inventory.count("log"), 0)
	assert_eq(player.inventory.count("stick"), 0)
	assert_eq(player.inventory.count("plait"), 0)
	assert_eq(player.progression.xp, 0)
	await _walk("move_right", 0, 360)
	assert_gt(player.position.x, FirstTrail.RIVER.end.x)
	await _walk("move_left", 0, 288)
	assert_false(bridge.can_dismantle(), "Cannot remove crossing under hero")
	await _walk("move_left", 0, 198)
	assert_lt(player.position.x, FirstTrail.RIVER.position.x)
	assert_true(bridge.can_dismantle())
	mode.start_dismantle()
	Input.action_press("interact")
	await wait_physics_frames(75)
	Input.action_release("interact")
	await wait_physics_frames(3)
	assert_false(trail.bridge_complete())
	assert_eq(player.inventory.count("log"), 2)
	await _walk("move_right", 0, 360)
	assert_lt(player.position.x, FirstTrail.RIVER.position.x)


func test_seeded_grove_has_resources_and_water_and_paths_stay_clear() -> void:
	var grove_count := 0
	for node: ResourceNode in get_tree().get_nodes_in_group(ResourceNode.GROUP):
		assert_false(FirstTrail.reserved(node.global_position), str(node.global_position))
		if FirstTrail.GROVE.has_point(node.global_position):
			grove_count += 1
	assert_gte(grove_count, 10)


func test_bridge_overflow_refunds_are_recoverable_from_either_bank() -> void:
	# Exercise completed and unfinished, both banks, and a slot-full or
	# weight-full inventory (the latter has free slots).
	for finished in [false, true]:
		for east in [false, true]:
			for weight_full in [false, true]:
				await _check_bridge_refund(finished, east, weight_full)


func _check_bridge_refund(finished: bool, east: bool, weight_full: bool) -> void:
	var bridge := Building.blueprint(FirstTrail.BRIDGE, Vector2(288, 64))
	player.get_parent().add_child(bridge)
	bridge.delivered = bridge.materials() if finished else {"log": 1, "stick": 2, "plait": 1}
	if finished:
		bridge.complete()
	var expected := bridge.refund(1.0)
	player.position = Vector2(370 if east else 206, 32)
	player.inventory.slots.fill({})
	if weight_full:
		player.inventory.add("stone", 37)
		player.inventory.add("stick", 1)
	else:
		# Every occupied slot contains a valid non-refund item.
		for i in player.inventory.slots.size():
			player.inventory.slots[i] = {"item_id": "chopper", "count": 1}
	mode.start_dismantle()
	await wait_physics_frames(3)
	Input.action_press("interact")
	await wait_physics_frames(75)
	Input.action_release("interact")
	await wait_physics_frames(3)
	assert_false(is_instance_valid(bridge))
	var piles := get_tree().get_nodes_in_group(GroundItem.GROUP)
	assert_eq(piles.size(), expected.size())
	var returned := {}
	for pile: GroundItem in piles:
		var land: Vector2 = pile.get_parent().to_global(pile.land_at)
		assert_false(FirstTrail.RIVER.has_point(land))
		assert_true(
			land.x > FirstTrail.RIVER.end.x if east else land.x < FirstTrail.RIVER.position.x
		)
		assert_true(FirstTrail.reserved(land), "Refund remains on the protected path")
		returned[pile.item_id] = pile.count
	assert_eq(returned, expected)
	player.inventory.slots.fill({})
	# Walk away first so dropped piles are eligible for normal pickup.
	player.position = Vector2(370 if east else 206, 108)
	await wait_seconds(0.5)
	player.position = Vector2(360 if east else 216, 32)
	await wait_seconds(0.8)
	for item_id: String in expected:
		assert_eq(player.inventory.count(item_id), expected[item_id], item_id)
	assert_eq(get_tree().get_nodes_in_group(GroundItem.GROUP).size(), 0)
	mode.stop()
	await wait_physics_frames(2)
