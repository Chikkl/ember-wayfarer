extends GutTest

const PLAYER_SCENE := preload("res://src/player/player.tscn")
const RESOURCE_SCENE := preload("res://src/world/resource_node.tscn")
var progression: Progression
var player: Player
var world: Node2D


func before_each() -> void:
	world = Node2D.new()
	add_child_autofree(world)
	player = PLAYER_SCENE.instantiate()
	world.add_child(player)
	progression = player.progression
	progression.mastery_enabled = true


func after_each() -> void:
	Input.action_release("interact")


func test_exact_formula_first_discovery_and_independent_categories() -> void:
	assert_eq(progression.mastery_quote("craft", "stone_axe", 10), 10)
	assert_eq(progression.mastery_count("craft_tools"), 0)
	assert_eq(progression.record_mastery("craft", "stone_axe", 10), 10)
	var previous := 10
	for i in range(1, 16):
		var reward := progression.record_mastery("craft", "stone_axe", 10)
		assert_between(reward, 1, previous)
		previous = reward
		if i == 8:
			assert_eq(reward, 6)
	assert_eq(progression.mastery_count("craft_tools"), 16)
	assert_eq(progression.mastery_quote("craft", "stone_axe", 10), 5)
	assert_eq(progression.mastery_quote("craft", "chopper", 4), 4, "New recipe keeps base")
	assert_eq(progression.mastery_count("craft_components"), 0)
	assert_eq(progression.record_mastery("craft", "plait", 2), 2)
	assert_eq(progression.mastery_quote("craft", "stone_axe", 10), 5)
	assert_eq(progression.record_mastery("gather", "ground_stone", 1), 1)
	for i in 32:
		assert_eq(progression.record_mastery("gather", "ground_stone", 1), 1)
	assert_eq(progression.mastery_count("gather_stone"), 33)
	assert_eq(progression.mastery_count("gather_wood"), 0)


func test_craft_only_records_successful_consumption_and_building_never_repeats() -> void:
	var craft := player.crafting
	player.inventory.add("stone", 6)
	assert_true(craft.start("chopper"))
	craft.cancel()
	assert_eq(craft.update(9.0), {})
	assert_eq(progression.mastery_count("craft_tools"), 0)
	assert_true(craft.start("chopper"))
	player.inventory.remove("stone", 5)
	assert_eq(craft.update(2.0), {})
	assert_eq(progression.mastery_count("craft_tools"), 0)
	player.inventory.add("stone", 5)
	for expected in [4, 4, 3]:
		assert_true(craft.start("chopper"))
		assert_eq(craft.preview_xp("chopper"), expected)
		var count_before := progression.mastery_count("craft_tools")
		assert_eq(craft.preview_xp("chopper"), expected)
		assert_eq(progression.mastery_count("craft_tools"), count_before)
		var result := craft.update(2.0)
		assert_eq(result.xp, expected)
		assert_eq(result.first, count_before == 0)
		player._finish_craft(result)
	assert_eq(player.inventory.count("stone"), 0)
	assert_eq(player.inventory.count("chopper"), 3)
	assert_eq(progression.xp, 11)
	assert_eq(progression.mastery_count("craft_tools"), 3)
	assert_eq(craft.finish_building("hut"), 25)
	for i in 5:
		assert_eq(craft.finish_building("hut"), 0)
	assert_eq(progression.mastery_count("craft_tools"), 3)


func _place(id: String) -> ResourceNode:
	var node: ResourceNode = RESOURCE_SCENE.instantiate()
	node.node_id = id
	node.position = Vector2(15, 0)
	world.add_child(node)
	return node


func _hold(seconds: float) -> void:
	Input.action_press("interact")
	await wait_physics_frames(roundi(60 * seconds))
	Input.action_release("interact")
	await wait_physics_frames(2)


func test_natural_tree_result_uses_original_source_and_unproductive_hits_do_not_count() -> void:
	var tree := _place("tree")
	# Earlier useful wood collection may train the category but not the first tree.
	for i in 8:
		progression.record_mastery("gather", "ground_stick", 1)
	await _hold(0.1)
	assert_eq(progression.mastery_count("gather_wood"), 8, "Missing tool")
	assert_eq(progression.xp, 0)
	player.inventory.add("stone_axe")
	await _hold(0.1)
	assert_eq(progression.mastery_count("gather_wood"), 8, "Strike without loot")
	await _hold(3.2)
	assert_eq(tree.node_id, "stump")
	assert_eq(progression.xp, 14)
	assert_eq(progression.mastery_count("gather_wood"), 9)
	assert_eq(progression.mastery_quote("gather", "tree", 14), 8)
	assert_eq(progression.mastery_quote("gather", "stump", 2), 2, "Stump not falsely marked seen")


func test_fresh_stone_only_once_and_recollection_never_awards_xp() -> void:
	var stone := _place("ground_stone")
	await _hold(0.05)
	assert_false(stone.is_workable())
	assert_eq(progression.xp, 1)
	assert_eq(progression.mastery_count("gather_stone"), 1)
	assert_eq(player.inventory.count("stone"), 1)
	player.drop_from_slot(0, true)
	assert_eq(player.inventory.count("stone"), 0)
	assert_eq(progression.xp, 1)
	var piles := world.get_children().filter(func(node: Node) -> bool: return node is GroundItem)
	assert_eq(piles.size(), 1)
	var pile: GroundItem = piles[0]
	await wait_seconds(0.4)
	player.position = Vector2(300, 0)
	await wait_physics_frames(3)
	player.position = pile.position
	await wait_seconds(0.3)
	assert_eq(player.inventory.count("stone"), 1)
	assert_eq(progression.xp, 1)
	assert_eq(progression.mastery_count("gather_stone"), 1)


func test_legacy_and_zero_results_ignore_mastery() -> void:
	progression.mastery_enabled = false
	assert_eq(progression.record_mastery("gather", "tree", 14), 14)
	assert_eq(progression.record_mastery("gather", "tree", 14), 14)
	assert_eq(progression.mastery_count("gather_wood"), 0)
	progression.mastery_enabled = true
	assert_eq(progression.record_mastery("gather", "tree", 0), 0)
	assert_eq(progression.record_mastery("gather", "tree", -1), 0)
	assert_eq(progression.mastery_count("gather_wood"), 0)


func test_real_player_craft_completion_repeats_and_preview_matches() -> void:
	player.inventory.add("leaves", 8)
	assert_true(player.start_craft("plait"))
	await wait_seconds(1.1)
	assert_eq(player.inventory.count("plait"), 1)
	assert_eq(progression.xp, 2)
	assert_eq(progression.mastery_count("craft_components"), 1)
	var expected := player.crafting.preview_xp("plait")
	assert_gt(expected, 0)
	assert_true(player.start_craft("plait"))
	await wait_seconds(1.1)
	assert_eq(player.inventory.count("plait"), 2)
	assert_eq(player.inventory.count("leaves"), 0)
	assert_eq(progression.xp, 2 + expected)
	assert_eq(progression.mastery_count("craft_components"), 2)


func test_actual_partial_bush_yield_awards_each_fresh_result_once() -> void:
	for i in 24:
		progression.record_mastery("gather", "bush", 2)
	var bush := _place("bush")
	await _hold(1.5)
	assert_false(bush.is_workable())
	assert_eq(progression.mastery_count("gather_plants"), 27)
	assert_eq(progression.xp, 3, "Three fresh 2-leaf results at the 1 XP floor")
	await _hold(1.0)
	assert_eq(progression.mastery_count("gather_plants"), 27, "Bare bush cannot pay again")
	assert_eq(progression.xp, 3)


func test_configured_but_free_recipe_does_not_award_repeat_xp() -> void:
	var rows := GameData.table("recipes").duplicate(true)
	rows.chopper.materials = "stone:0"
	var craft := Crafting.new(rows, player.inventory, player.recipe_tree, progression)
	assert_true(craft.start("chopper"))
	assert_eq(craft.update(2.0), {"item_id": "chopper", "xp": 4})
	assert_true(craft.start("chopper"))
	assert_eq(craft.update(2.0), {"item_id": "chopper", "xp": 0})
	assert_eq(progression.mastery_count("craft_tools"), 0)
