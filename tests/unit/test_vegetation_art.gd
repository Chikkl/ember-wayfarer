extends GutTest

const PLAYER_SCENE := preload("res://src/player/player.tscn")
const RESOURCE_SCENE := preload("res://src/world/resource_node.tscn")


func test_crown_texture_and_polygon_share_exact_alpha_bounds() -> void:
	for radius in [17.0, 20.0, 23.0]:
		var rect := VegetationArt.texture_rect("tree_crown", radius)
		var bounds := VegetationArt.crown_bounds(radius)
		var scale := rect.size.x / 128.0
		assert_almost_eq(
			bounds.position, rect.position + Vector2(12, 24) * scale, Vector2.ONE * 0.001
		)
		assert_almost_eq(bounds.size, Vector2(104, 81) * scale, Vector2.ONE * 0.001)
		var polygon := VegetationArt.crown_polygon(radius)
		var hull := Rect2(polygon[0], Vector2.ZERO)
		for p in polygon:
			hull = hull.expand(p)
		assert_almost_eq(hull.position, bounds.position, Vector2.ONE * 0.001)
		assert_almost_eq(hull.size, bounds.size, Vector2.ONE * 0.001)
		assert_almost_eq(bounds.size.x, 77.0 * radius / 20.0, 0.001)
		var trunk := VegetationArt.texture_rect("tree_trunk", radius)
		assert_almost_eq(
			trunk.position + Vector2(64, 112) * trunk.size.x / 128.0,
			Vector2.ZERO,
			Vector2.ONE * 0.001
		)


func test_bush_state_mapping_keeps_partial_and_depleted_distinct() -> void:
	assert_eq(VegetationArt.bush_id(3, 3), "bush_full")
	assert_eq(VegetationArt.bush_id(2, 3), "bush_partial")
	assert_eq(VegetationArt.bush_id(1, 3), "bush_partial")
	assert_eq(VegetationArt.bush_id(0, 3), "bush_depleted")
	for texture: Texture2D in VegetationArt.TEXTURES.values():
		assert_eq(texture.get_size(), Vector2(128, 128))


func test_v5_tree_fades_behind_only_and_harvest_still_changes_to_stump() -> void:
	var world := Node2D.new()
	world.y_sort_enabled = true
	add_child_autofree(world)
	var hero: Player = PLAYER_SCENE.instantiate()
	hero.static_world_art = true
	world.add_child(hero)
	hero.set_physics_process(false)
	var node: ResourceNode = RESOURCE_SCENE.instantiate()
	node.position = Vector2(0, 0)
	world.add_child(node)
	assert_true(node.static_world_art)
	await wait_physics_frames(2)
	assert_false(node.get_node("Base").disabled)
	assert_true(node.stream_snapshot().is_empty())
	hero.position = Vector2(0, -25)
	node._physics_process(1.0)
	assert_eq(node.crown_alpha(), Occlusion.FADED_ALPHA)
	assert_true(node.stream_snapshot().is_empty())
	hero.position = Vector2(0, 20)
	node._physics_process(1.0)
	assert_eq(node.crown_alpha(), 1.0)
	hero.position = Vector2(120, -25)
	node._physics_process(1.0)
	assert_eq(node.crown_alpha(), 1.0)
	hero.position = Vector2(0, -25)
	node._physics_process(1.0)
	for i in 6:
		node.hit()
	assert_eq(node.node_id, "stump")
	assert_eq(node.crown_alpha(), 1.0)
	assert_false(node.stream_snapshot().is_empty())
	assert_gt(node.comeback_left(), 0.0)
