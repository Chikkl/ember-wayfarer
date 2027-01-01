extends GutTest

const MAIN := preload("res://src/main.tscn")
const GROUND := preload("res://src/world/ground.gd")
const METRIC := preload("res://src/world/debug/biome_scale_metrics.gd")


func test_large_field_extent_spacing_and_order() -> void:
	var a := WorldLayout.new(29, WorldLayout.VERSION, false)
	var b := WorldLayout.new(29, WorldLayout.VERSION, false)
	assert_eq(a.half, 12288.0)
	assert_eq(WorldLayout.finite_chunks().size(), 2304)
	assert_eq(a.resource_chunk(Vector2i(-25, 0)), [])
	assert_eq(a.decor_chunk(Vector2i(24, 0)), [])
	assert_eq(a.resource_chunk(Vector2i(8388608, 0)), [])
	assert_eq(a.decor_chunk(Vector2i(-8388608, 0)), [])
	var chunks := [Vector2i(-24, -24), Vector2i(19, -10), Vector2i(20, -10), Vector2i(23, 23)]
	var points := {}
	var expected := {}
	for chunk: Vector2i in chunks:
		expected[chunk] = [a.resource_chunk(chunk), a.decor_chunk(chunk)]
		for entry in expected[chunk][0] + expected[chunk][1]:
			assert_eq(WorldLayout.chunk_for(entry.point), chunk)
			assert_false(points.has(entry.key))
			points[entry.key] = true
	chunks.reverse()
	for chunk: Vector2i in chunks:
		assert_eq([b.resource_chunk(chunk), b.decor_chunk(chunk)], expected[chunk])
	var left := a.terrain_grid(Vector2i(19, -10), 16)
	var right := b.terrain_grid(Vector2i(20, -10), 16)
	for y in 33:
		assert_eq(left[y * 33 + 32], right[y * 33])


func test_decor_over_terrain_draw_order_is_independent_of_chunk_load_order() -> void:
	var a := GROUND.new()
	var b := GROUND.new()
	add_child_autofree(a)
	add_child_autofree(b)
	a.setup(WorldLayout.new(29, WorldLayout.VERSION, false))
	b.setup(WorldLayout.new(29, WorldLayout.VERSION, false))
	var chunks := [Vector2i(-1, 0), Vector2i(0, 0), Vector2i(0, 1)]
	for chunk: Vector2i in chunks:
		a.materialize_chunk(chunk)
	chunks.reverse()
	for chunk: Vector2i in chunks:
		b.materialize_chunk(chunk)
	# A repeated or overlapping request may not append another visual layer.
	a.materialize_chunk(Vector2i(-1, 0))
	b.materialize_chunk(Vector2i(0, 0))
	assert_eq(a.materialized_chunk_count(), 3)
	assert_eq(b.materialized_chunk_count(), 3)
	var ordered := []
	for ground in [a, b]:
		var terrain: Node2D = ground.get_node("TerrainChunks")
		var decor: Node2D = ground.get_node("DecorChunks")
		assert_eq(terrain.z_index, decor.z_index)
		assert_lt(terrain.get_index(), decor.get_index(), "All terrain below all decals")
		assert_eq(terrain.get_child_count(), 3)
		assert_eq(decor.get_child_count(), 3)
		var order := []
		for child in decor.get_children():
			order.append(child.chunk)
			assert_eq(child.position, Vector2(child.chunk) * WorldLayout.CHUNK_PX)
			assert_eq(child.entries, ground.layout.decor_chunk(child.chunk))
		ordered.append(order)
	assert_eq(ordered[0], [Vector2i(-1, 0), Vector2i(0, 0), Vector2i(0, 1)])
	assert_eq(ordered[0], ordered[1], "Cross-edge decal draw order is stable")


func test_distant_stone_decor_triangulates_at_its_chunk_local_coordinates() -> void:
	var layout := WorldLayout.new(99, WorldLayout.VERSION, false)
	var chunk := Vector2i(18, -16)
	var found := false
	for entry in layout.decor_chunk(chunk):
		if entry.seed != 2085523103:
			continue
		found = true
		assert_eq(entry.kind, "stone")
		var rng := RandomNumberGenerator.new()
		rng.seed = entry.seed
		var size := rng.randf_range(3.0, 8.0)
		var local := Vector2(entry.point) - Vector2(chunk) * WorldLayout.CHUNK_PX
		var points := GROUND._oval(local, Vector2(size, size * 0.4), rng)
		assert_gt(Geometry2D.triangulate_polygon(points).size(), 0)
	assert_true(found, "Independent tester's distant stone-decor fixture")


func test_v4_coherent_biomes_and_less_clutter_without_losing_useful_density() -> void:
	var old := METRIC.large_profile_summary(METRIC.SEEDS, WorldLayout.V3_VERSION)
	var current := METRIC.large_profile_summary(METRIC.SEEDS, WorldLayout.VERSION)
	assert_gte(current.mean_run_px, 3840.0, "Mean dominant run at 128px/s reaches 30s")
	assert_gte(current.median_run_px, 2500)
	assert_gte(current.seeds_with_30s_route, 8)
	assert_gte(current.spawn_directions_30s, 45)
	assert_lt(
		current.median_spawn_run_px, 3840, "Not a guarantee from every random spawn/direction"
	)
	for entry in current.per_seed:
		assert_eq(entry.kinds, 4)
	assert_lt(float(current.density.decor), float(old.density.decor) / 3.0)
	assert_gt(float(current.density.decor), float(old.density.decor) / 5.0)
	for kind in WorldLayout.RESOURCE_KINDS:
		assert_gte(float(current.density[kind]), float(old.density[kind]) * 0.85)
		assert_lte(float(current.density[kind]), float(old.density[kind]) * 1.15)


func _new_main(seed: int, size := Vector2i(1280, 720)) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.world_2d = World2D.new()
	add_child_autofree(viewport)
	var scene := MAIN.instantiate()
	scene.world_seed = seed
	viewport.add_child(scene)
	return scene


func _resources(scene: Node2D) -> Array[ResourceNode]:
	var result: Array[ResourceNode] = []
	for child in scene.get_node("World").get_children():
		if child is ResourceNode:
			result.append(child)
	return result


func test_actual_main_starters_on_both_banks_and_no_creek() -> void:
	for seed in [0, 3, 29]:
		var scene := _new_main(seed)
		await wait_process_frames(2)
		var layout: WorldLayout = scene.layout
		var expected := {"ground_stone": 4, "ground_stick": 4, "tree": 3, "bush": 3}
		var counts := {"ground_stone": 0, "ground_stick": 0, "tree": 0, "bush": 0}
		assert_eq(layout.river, seed != 29)
		if layout.river:
			assert_eq(layout.camp.x > FirstTrail.RIVER.end.x, seed == 0)
			assert_not_null(scene.get_node_or_null("FirstTrail"))
		else:
			assert_null(scene.get_node_or_null("FirstTrail"))
		for resource in _resources(scene):
			var point := resource.position
			if point.distance_to(layout.camp) <= 300:
				if (
					not layout.river
					or (
						(point.x < FirstTrail.RIVER.position.x)
						== (layout.camp.x < FirstTrail.RIVER.position.x)
					)
				):
					assert_true(not layout.river or not FirstTrail.reserved(point))
					counts[resource.node_id] += 1
		for kind in expected:
			assert_gte(counts[kind], expected[kind], "seed %d %s" % [seed, kind])
		assert_lt(scene.materialized_chunk_count(), 26)
		assert_eq(
			scene.get_node("Ground").materialized_chunk_count(), scene.materialized_chunk_count()
		)
		assert_eq(scene.missing_visible_chunks(), 0)
		scene.get_parent().queue_free()
		await wait_process_frames(2)


func test_resident_chunks_keep_node_damage_respawn_building_and_loot() -> void:
	var scene := _new_main(99)
	var player: Player = scene.get_node("World/Player")
	var origin := player.position
	await wait_process_frames(20)
	assert_eq(scene.materialized_chunk_count(), 25)
	var original_nodes := _resources(scene)
	var tree: ResourceNode
	var stone: ResourceNode
	for resource in original_nodes:
		if resource.node_id == "tree" and tree == null:
			tree = resource
		if resource.node_id == "ground_stone" and stone == null:
			stone = resource
	assert_not_null(tree)
	assert_not_null(stone)
	if tree == null or stone == null:
		return
	tree.hit(1.0)
	var remaining := tree.harvest.hits_left
	stone.hit(1.0)
	assert_false(stone.visible)
	var respawn := stone.comeback_left()
	assert_gt(respawn, 0.0)
	var building := Building.blueprint("basket", origin + Vector2(64, 64))
	player.get_parent().add_child(building)
	building.complete()
	building.storage.add("stick", 4)
	player.inventory.add("stick", 3)
	for i in player.inventory.slots.size():
		if player.inventory.slots[i].get("item_id") == "stick":
			player.drop_from_slot_amount(i, 3)
			break
	var piles := player.get_tree().get_nodes_in_group(GroundItem.GROUP)
	assert_eq(piles.size(), 1)
	# Rapid near/far traversals should never reinstantiate a visited chunk.
	for point in [
		origin + Vector2(4000, 4000), origin + Vector2(-4500, 3500), origin + Vector2(0, 160)
	]:
		player.position = point
		scene._refresh_nearby_chunks()
		await wait_process_frames(2)
	assert_eq(scene.get_node("Ground").materialized_chunk_count(), scene.materialized_chunk_count())
	for resource in original_nodes:
		assert_true(is_instance_valid(resource) and resource in _resources(scene))
	assert_eq(tree.harvest.hits_left, remaining)
	assert_false(stone.visible)
	assert_lte(stone.comeback_left(), respawn)
	assert_gt(stone.comeback_left(), 0.0)
	assert_true(is_instance_valid(building))
	assert_eq(building.storage.count("stick"), 4)
	assert_true(is_instance_valid(piles[0]))
	assert_eq(piles[0].count, 3)
	var count: int = _resources(scene).size()
	var materialized: int = scene.materialized_chunk_count()
	scene._materialize(WorldLayout.chunk_for(origin))
	assert_eq(_resources(scene).size(), count)
	assert_eq(scene.materialized_chunk_count(), materialized)


func test_large_viewport_and_border_are_covered_and_finite() -> void:
	var scene := _new_main(99, Vector2i(1920, 1080))
	var player: Player = scene.get_node("World/Player")
	var half: float = scene.layout.half
	await wait_process_frames(2)
	assert_gte(scene.materialized_chunk_count(), 25, "Wider viewport expands immediate coverage")
	assert_eq(scene.missing_visible_chunks(), 0)
	player.position = Vector2(half - 12, 0)
	var camera: Camera2D = player.get_node("Camera")
	camera.reset_smoothing()
	camera.force_update_scroll()
	scene._refresh_nearby_chunks()
	await wait_process_frames(25)
	assert_eq(scene.missing_visible_chunks(), 0)
	assert_false(scene.get_node("World/BuildMode").can_place(Rect2(half + 1, 0, 32, 32)))
	for resource in _resources(scene):
		assert_false(resource._is_free(Vector2(half + 1, 0)))
	Input.action_press("move_right")
	await wait_physics_frames(20)
	Input.action_release("move_right")
	assert_lt(player.position.x, half)


func test_boundary_dismantle_overflow_lands_inside_and_can_be_picked_up() -> void:
	var scene := _new_main(99)
	var player: Player = scene.get_node("World/Player")
	var mode: BuildMode = scene.get_node("World/BuildMode")
	var half: float = scene.layout.half
	player.position = Vector2(16, half - 44)
	scene._refresh_nearby_chunks()
	var seat := Building.blueprint("log_seat", Vector2(16, half))
	player.get_parent().add_child(seat)
	seat.complete()
	assert_eq(seat.footprint().end.y, half)
	assert_true(mode.world_bounds.encloses(seat.footprint()))
	player.inventory.add("log", 7)
	player.inventory.add("stone", 2)
	player.inventory.add("stick", 1)
	assert_almost_eq(player.inventory.carried_weight(), 75.0, 0.001)
	mode.start_dismantle()
	Input.action_press("interact")
	await wait_physics_frames(75)
	Input.action_release("interact")
	assert_false(is_instance_valid(seat))
	var piles := player.get_parent().get_children().filter(
		func(node: Node) -> bool: return node is GroundItem
	)
	assert_eq(piles.size(), 1)
	if piles.size() != 1:
		return
	var pile: GroundItem = piles[0]
	assert_eq(pile.item_id, "log")
	assert_eq(pile.count, 1)
	assert_true(mode.world_bounds.has_point(pile.position))
	assert_lt(pile.land_at.y, half)
	assert_true(mode.world_bounds.has_point(pile.land_at))
	# Actual GroundItem landing/reclaim path, not just its carry_amount. The
	# player leaves pickup radius, frees one log's weight, then approaches.
	player.position = Vector2(16, half - 120)
	await wait_seconds(0.5)
	assert_true(pile.is_landed())
	assert_false(pile.wait_for_player_to_leave)
	player.inventory.remove("log", 1)
	player.position = pile.land_at + Vector2(0, -20)
	await wait_seconds(0.5)
	assert_eq(player.inventory.count("log"), 7)
	assert_false(is_instance_valid(pile))


func test_rapid_discontinuous_camera_moves_and_zoom_cover_the_actual_view() -> void:
	var scene := _new_main(99, Vector2i(1920, 1080))
	var player: Player = scene.get_node("World/Player")
	var camera: Camera2D = player.get_node("Camera")
	var origin := player.position
	await wait_process_frames(25)
	for offset in [Vector2(5000, 3500), Vector2(-8500, 7200), Vector2(9000, -7700), Vector2.ZERO]:
		player.position = origin + offset
		for frame in 3:
			await get_tree().process_frame
			await get_tree().create_timer(0.0).timeout
			assert_eq(scene.missing_visible_chunks(), 0, "post-process discontinuous view")
	camera.zoom = Vector2(0.8, 0.8)
	for frame in 3:
		await get_tree().process_frame
		await get_tree().create_timer(0.0).timeout
		assert_eq(scene.missing_visible_chunks(), 0, "post-process wider camera")
	assert_true(camera.position_smoothing_enabled, "Ordinary walking smoothing restored")


func test_detail_weight_textures_match_across_signed_chunk_seams() -> void:
	var ground := GROUND.new()
	add_child_autofree(ground)
	var layout := WorldLayout.new(29, WorldLayout.VERSION, false)
	ground.setup(layout)
	var chunks := [Vector2i(-1, -1), Vector2i(0, -1), Vector2i(-1, 0)]
	for chunk: Vector2i in chunks:
		ground.materialize_chunk(chunk)
	var left = ground._terrain_chunks[chunks[0]]
	var right = ground._terrain_chunks[chunks[1]]
	var lower = ground._terrain_chunks[chunks[2]]
	var a: Image = left.weights.get_image()
	var b: Image = right.weights.get_image()
	var c: Image = lower.weights.get_image()
	for i in 33:
		assert_eq(a.get_pixel(32, i), b.get_pixel(0, i))
		assert_eq(a.get_pixel(i, 32), c.get_pixel(i, 0))
		var sample := layout.field.sample(left.position + Vector2(32, i) * 16)
		var packed := a.get_pixel(32, i)
		assert_almost_eq(packed.r, sample.weights.x, 1.0 / 255.0)
		assert_almost_eq(packed.g, sample.weights.y, 1.0 / 255.0)
	# Materials share the global detail textures; only the weight lattice differs.
	var edge := Vector2(0, -256)
	assert_eq(left.position + Vector2(512, 256), edge)
	assert_eq(right.position + Vector2(0, 256), edge)
	for layer in [left, right, lower]:
		var shader_material := layer.material as ShaderMaterial
		assert_eq(shader_material.shader, GROUND.TERRAIN_DETAIL)
		assert_eq(shader_material.get_shader_parameter("biome_weights"), layer.weights)
		assert_eq(shader_material.get_shader_parameter("meadow_detail"), GROUND.MEADOW_DETAIL)
		assert_eq(shader_material.get_shader_parameter("woodland_detail"), GROUND.WOODLAND_DETAIL)
		assert_eq(shader_material.get_shader_parameter("period_px"), GROUND.DETAIL_PERIOD)


func test_detail_weights_are_actual_meadow_and_woodland_membership() -> void:
	assert_eq(GROUND.detail_weights({"weights": Vector4(1, 0, 0, 0)}), Color.RED)
	assert_eq(GROUND.detail_weights({"weights": Vector4(0, 1, 0, 0)}), Color(0, 1, 0))
	assert_eq(GROUND.detail_weights({"weights": Vector4(0, 0, 0.6, 0.4)}), Color.BLACK)
	assert_eq(
		GROUND.detail_weights({"weights": Vector4(0.35, 0.45, 0.1, 0.1)}), Color(0.35, 0.45, 0.0)
	)
