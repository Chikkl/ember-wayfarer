extends GutTest

const MAIN := preload("res://src/main.tscn")
const EDGE := WorldLayout.LARGE_HALF
const SEED := 3206458436


func _new_main(seed: int, size := Vector2i(1280, 720)) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = size
	viewport.world_2d = World2D.new()
	add_child_autofree(viewport)
	var scene := MAIN.instantiate()
	scene.world_seed = seed
	scene.world_version = WorldLayout.V5_VERSION
	viewport.add_child(scene)
	return scene


func _post_frames(count: int) -> void:
	for frame in count:
		await get_tree().process_frame
		await get_tree().create_timer(0.0).timeout


func _resources(scene: Node2D) -> Array[ResourceNode]:
	var result: Array[ResourceNode] = []
	for child in scene.get_node("World").get_children():
		if child is ResourceNode:
			result.append(child)
	return result


func _find(scene: Node2D, id: String, used: Array) -> Array:
	for chunk: Vector2i in scene._materialized:
		var nodes: Dictionary = scene._materialized[chunk]
		for key in nodes:
			if key in used or not is_instance_valid(nodes[key]):
				continue
			var node: ResourceNode = nodes[key]
			if node.node_id == id:
				used.append(key)
				return [chunk, key, node]
	return []


func _node(scene: Node2D, fixture: Array) -> ResourceNode:
	var active: Dictionary = scene._materialized.get(fixture[0], {})
	return active.get(fixture[1])


func _clear_corridor(layout: WorldLayout, x: float, y_center: float) -> float:
	# Avoid tree/bush collision so actual input can cross an old map edge. The
	# generated resource field still exists unchanged, this is only test setup.
	for y in range(roundi(y_center) - 320, roundi(y_center) + 321, 32):
		var corridor := Rect2(x - 24, y - 16, 460, 32)
		var first := WorldLayout.chunk_for(corridor.position)
		var last := WorldLayout.chunk_for(corridor.end)
		var clear := true
		for cy in range(first.y, last.y + 1):
			for cx in range(first.x, last.x + 1):
				for entry in layout.resource_chunk(Vector2i(cx, cy)):
					if entry.kind in ["tree", "bush"] and corridor.has_point(entry.point):
						clear = false
		if clear:
			return float(y)
	return y_center


func _clear_north_corridor(layout: WorldLayout, y: float) -> float:
	for x in range(-320, 321, 32):
		var corridor := Rect2(x - 16, y - 436, 32, 460)
		var first := WorldLayout.chunk_for(corridor.position)
		var last := WorldLayout.chunk_for(corridor.end)
		var clear := true
		for cy in range(first.y, last.y + 1):
			for cx in range(first.x, last.x + 1):
				for entry in layout.resource_chunk(Vector2i(cx, cy)):
					if entry.kind in ["tree", "bush"] and corridor.has_point(entry.point):
						clear = false
		if clear:
			return float(x)
	return 0.0


func test_v5_uses_same_fields_at_interior_and_no_finite_enumeration() -> void:
	var layout := WorldLayout.new(SEED, WorldLayout.V5_VERSION)
	assert_eq(layout.version, 5)
	assert_eq(layout.half, WorldField.MAX_COORD_PX)
	assert_eq(layout.nodes, [])
	assert_eq(WorldLayout.finite_chunks(), [])
	var v4 := WorldLayout.new(SEED, WorldLayout.V4_VERSION, false)
	assert_eq(layout.camp, v4.camp)
	assert_eq(layout.river, v4.river)
	for chunk in [Vector2i.ZERO, Vector2i(-8, 3), Vector2i(10, -7)]:
		assert_eq(layout.resource_chunk(chunk), v4.resource_chunk(chunk))
		assert_eq(layout.decor_chunk(chunk), v4.decor_chunk(chunk))
		assert_eq(layout.terrain_grid(chunk, 32), v4.terrain_grid(chunk, 32))
		assert_eq(layout.query_cache_size(), 0)


func test_stream_chunks_beyond_old_edge_independent_order_and_numeric_bounds() -> void:
	var a := WorldLayout.new(SEED, WorldLayout.V5_VERSION, false)
	var b := WorldLayout.new(SEED, WorldLayout.V5_VERSION, false)
	var chunks := [
		Vector2i(23, 0),
		Vector2i(24, 0),
		Vector2i(-25, -2),
		Vector2i(511, -477),
		Vector2i(-2048, 0),
		Vector2i(2047, 0)
	]
	var expected := {}
	var keys := {}
	for chunk: Vector2i in chunks:
		expected[chunk] = [a.resource_chunk(chunk), a.decor_chunk(chunk)]
		for entry in expected[chunk][0] + expected[chunk][1]:
			assert_eq(WorldLayout.chunk_for(entry.point), chunk)
			assert_false(keys.has(entry.key))
			keys[entry.key] = true
		assert_eq(a.query_cache_size(), 0)
	chunks.reverse()
	for chunk: Vector2i in chunks:
		assert_eq([b.resource_chunk(chunk), b.decor_chunk(chunk)], expected[chunk])
		assert_eq(b.query_cache_size(), 0)
	var left := a.terrain_grid(Vector2i(23, 0), 16)
	var right := b.terrain_grid(Vector2i(24, 0), 16)
	for y in 33:
		assert_eq(left[y * 33 + 32], right[y * 33])
	for invalid in [Vector2i(2048, 0), Vector2i(-2049, 0), Vector2i(8388608, 0)]:
		assert_eq(a.resource_chunk(invalid), [])
		assert_eq(a.decor_chunk(invalid), [])
		assert_eq(a.terrain_grid(invalid), [])


func test_actual_v5_walks_through_the_old_v4_edge() -> void:
	var scene := _new_main(SEED)
	var player: Player = scene.get_node("World/Player")
	var camera: Camera2D = player.get_node("Camera")
	var x := EDGE - 120.0
	player.position = Vector2(x, _clear_corridor(scene.layout, x, 0.0))
	await _post_frames(5)
	Input.action_press("move_right")
	for index in 6:
		await wait_physics_frames(30)
		await _post_frames(1)
		assert_eq(scene.missing_visible_chunks(), 0)
		assert_true(camera.position_smoothing_enabled)
	Input.action_release("move_right")
	assert_gt(player.position.x, EDGE + 100.0)
	assert_gte(scene.materialized_chunk_count(), 9)
	assert_lte(scene.materialized_chunk_count(), 49)
	assert_true(scene._materialized.has(WorldLayout.chunk_for(player.position)))
	# The user's gray area was specifically the northern edge.
	var north := -EDGE + 120.0
	player.position = Vector2(_clear_north_corridor(scene.layout, north), north)
	await _post_frames(5)
	Input.action_press("move_up")
	for index in 6:
		await wait_physics_frames(30)
		await _post_frames(1)
		assert_eq(scene.missing_visible_chunks(), 0)
	Input.action_release("move_up")
	assert_lt(player.position.y, -EDGE - 100.0)


func test_streaming_keeps_only_nearby_generated_objects_after_many_chunks() -> void:
	var scene := _new_main(99)
	var player: Player = scene.get_node("World/Player")
	await _post_frames(20)
	assert_eq(scene.materialized_chunk_count(), 25)
	for step in range(1, 25):
		# Technical jump stress test, not a feature or a claim of actual walking.
		player.position = Vector2(step * 4 * WorldLayout.CHUNK_PX, 1024)
		await _post_frames(3)
		assert_eq(scene.missing_visible_chunks(), 0)
		assert_lte(scene.materialized_chunk_count(), 49)
		assert_eq(
			scene.get_node("Ground").materialized_chunk_count(), scene.materialized_chunk_count()
		)
		assert_eq(scene.layout.query_cache_size(), 0)
	var stats: Dictionary = scene.materialization_stats()
	assert_gt(int(stats.loaded), 200)
	assert_gt(int(stats.unloaded), 150)
	assert_eq(int(stats.mutations), 0, "Pristine distant chunks need no saved state")
	assert_eq(int(stats.loaded) - int(stats.unloaded), int(stats.chunks))
	var ground = scene.get_node("Ground")
	assert_eq(ground.get_node("TerrainChunks").get_child_count(), int(stats.chunks))
	assert_eq(ground.get_node("DecorChunks").get_child_count(), int(stats.chunks))


func test_streamed_damage_respawn_tombstone_and_pristine_rng_survive_revisits() -> void:
	var scene := _new_main(99)
	var player: Player = scene.get_node("World/Player")
	var origin := player.position
	await _post_frames(20)
	var used := []
	var partial := _find(scene, "tree", used)
	var fallen := _find(scene, "tree", used)
	var uprooted := _find(scene, "tree", used)
	var untouched := _find(scene, "tree", used)
	var stone := _find(scene, "ground_stone", used)
	var bush := _find(scene, "bush", used)
	for fixture in [partial, fallen, uprooted, untouched, stone, bush]:
		assert_eq(fixture.size(), 3)
		if fixture.size() != 3:
			return
	var tree_species := {}
	for fixture in [partial, fallen, untouched]:
		var node: ResourceNode = fixture[2]
		tree_species[fixture[1]] = node.tree_art_species
		assert_eq(node.tree_art_species, TreeSpeciesArt.choose(scene.layout.field, node.position))
	partial[2].hit(1.0)
	fallen[2].hit(6.0)
	fallen[2].hit(1.0)
	uprooted[2].hit(6.0)
	uprooted[2].hit(2.0)
	stone[2].hit(1.0)
	bush[2].hit(1.0)
	var stone_home: Vector2 = stone[2]._home
	var collected_stones := player.inventory.count("stone")
	var untouched_rng: int = untouched[2]._rng.state
	var untouched_point: Vector2 = untouched[2].global_position
	var partial_rng: int = partial[2]._rng.state
	var building := Building.blueprint("basket", origin + Vector2(64, 64))
	player.get_parent().add_child(building)
	building.complete()
	building.storage.add("stick", 4)
	var blueprint := Building.blueprint("basket", origin + Vector2(96, 64))
	player.get_parent().add_child(blueprint)
	player.inventory.add("stick", 3)
	blueprint.deliver_from(player.inventory)
	var delivered := blueprint.delivered.duplicate()
	var pile := GroundItem.new()
	pile.position = origin + Vector2(200, 0)
	pile.land_at = pile.position
	pile.item_id = "log"
	pile.count = 3
	pile.wait_for_player_to_leave = true
	player.get_parent().add_child(pile)
	player.position = origin + Vector2(8192, 8192)
	await _post_frames(4)
	for fixture in [partial, fallen, uprooted, untouched, stone, bush]:
		assert_false(scene._materialized.has(fixture[0]))
		assert_false(is_instance_valid(fixture[2]))
	assert_true(scene._mutations[uprooted[1]].removed)
	assert_false(scene._mutations.has(untouched[1]))
	assert_eq(scene._mutations.size(), 5)
	assert_true(is_instance_valid(building))
	assert_true(is_instance_valid(pile))
	# Return before the timer expires: the stone must still be depleted, and
	# no second pickup/loot may appear simply by rematerializing.
	player.position = origin
	await _post_frames(20)
	assert_false(_node(scene, stone).visible)
	assert_false(_node(scene, stone).is_workable())
	assert_gt(_node(scene, stone).comeback_left(), 110.0)
	assert_eq(player.inventory.count("stone"), collected_stones)
	assert_true(blueprint.is_blueprint)
	assert_eq(blueprint.delivered, delivered)
	player.position = origin + Vector2(8192, 8192)
	await _post_frames(4)
	# Advance the in-session streaming clock without a two-minute test wait.
	scene._process(121.0)
	player.position = origin
	await _post_frames(25)
	assert_not_null(_node(scene, partial))
	assert_eq(_node(scene, partial).harvest.hits_left, 5.0)
	assert_eq(_node(scene, partial)._rng.state, partial_rng)
	assert_eq(_node(scene, fallen).node_id, "stump")
	assert_eq(_node(scene, fallen).harvest.hits_left, 1.0)
	assert_gt(_node(scene, fallen).comeback_left(), 150.0)
	assert_lt(_node(scene, fallen).comeback_left(), 190.0)
	assert_null(_node(scene, uprooted))
	assert_eq(_node(scene, untouched)._rng.state, untouched_rng)
	assert_eq(_node(scene, untouched).global_position, untouched_point)
	for fixture in [partial, fallen, untouched]:
		assert_eq(_node(scene, fixture).tree_art_species, tree_species[fixture[1]])
	assert_eq(_node(scene, stone)._home, stone_home)
	assert_true(_node(scene, stone).visible)
	assert_true(_node(scene, stone).is_workable())
	assert_ne(_node(scene, stone).global_position, stone_home)
	assert_eq(_node(scene, bush).harvest.hits_left, 2.0)
	assert_eq(building.storage.count("stick"), 4)
	assert_true(is_instance_valid(pile))
	assert_eq(pile.count, 3)
	# Second unload retains relocated resource state and allows a completed
	# offscreen tree comeback, without ever reviving the uprooted stump.
	var moved_stone: Vector2 = _node(scene, stone).global_position
	player.position = origin + Vector2(-8192, 8192)
	await _post_frames(4)
	scene._process(310.0)
	player.position = origin
	await _post_frames(25)
	assert_eq(_node(scene, fallen).node_id, "tree")
	assert_eq(_node(scene, fallen).harvest.hits_left, 6.0)
	assert_null(_node(scene, uprooted))
	assert_eq(_node(scene, stone).global_position, moved_stone)
	assert_eq(building.storage.count("stick"), 4)
	assert_eq(blueprint.delivered, delivered)


func test_streaming_camera_guard_uses_only_supported_terrain() -> void:
	var scene := _new_main(99, Vector2i(1920, 1080))
	var player: Player = scene.get_node("World/Player")
	var camera: Camera2D = player.get_node("Camera")
	var half: float = scene.layout.half
	player.position = Vector2(half - 32, -half + 64)
	await _post_frames(5)
	assert_eq(scene.missing_visible_chunks(), 0)
	var view := scene.get_viewport().get_visible_rect()
	var inverse := scene.get_viewport().get_canvas_transform().affine_inverse()
	assert_true(WorldField.supports(inverse * view.position))
	assert_true(WorldField.supports(inverse * view.end))
	assert_eq(camera.limit_right, int(half) - WorldLayout.STREAM_CAMERA_INSET)
	assert_eq(
		scene.get_node("World/BuildMode").world_bounds.end.x, half - WorldLayout.STREAM_GUARD_MARGIN
	)
	assert_true(scene._at_numeric_limit)
	Input.action_press("move_right")
	await wait_physics_frames(35)
	Input.action_release("move_right")
	assert_lt(player.position.x, half - WorldLayout.STREAM_GUARD_MARGIN)
	camera.zoom = Vector2(0.8, 0.8)
	await _post_frames(4)
	assert_eq(scene.missing_visible_chunks(), 0)
	assert_lte(scene.materialized_chunk_count(), 169)
	inverse = scene.get_viewport().get_canvas_transform().affine_inverse()
	assert_true(WorldField.supports(inverse * view.position))
	assert_true(WorldField.supports(inverse * view.end))


func test_streaming_rapid_teleports_zoom_and_collected_loot_do_not_duplicate() -> void:
	var scene := _new_main(99, Vector2i(1920, 1080))
	var player: Player = scene.get_node("World/Player")
	var camera: Camera2D = player.get_node("Camera")
	var origin := player.position
	await _post_frames(20)
	var pile := GroundItem.new()
	pile.position = origin + Vector2(12, 0)
	pile.land_at = pile.position
	pile.item_id = "leaves"
	pile.count = 3
	player.get_parent().add_child(pile)
	await wait_seconds(1.0)
	assert_eq(player.inventory.count("leaves"), 3)
	assert_false(is_instance_valid(pile))
	for offset in [Vector2(5000, 3500), Vector2(-8500, 7200), Vector2(9000, -7700), Vector2.ZERO]:
		player.position = origin + offset
		for frame in 3:
			await _post_frames(1)
			assert_eq(scene.missing_visible_chunks(), 0)
	camera.zoom = Vector2(0.8, 0.8)
	await _post_frames(4)
	assert_eq(scene.missing_visible_chunks(), 0)
	assert_true(camera.position_smoothing_enabled)
	assert_eq(player.inventory.count("leaves"), 3)
	var loot := player.get_parent().get_children().filter(
		func(node: Node) -> bool: return node is GroundItem
	)
	assert_eq(loot.size(), 0)


func test_streaming_preserves_both_starter_banks_and_optional_local_river() -> void:
	for seed in [0, 3, 29]:
		var scene := _new_main(seed)
		await _post_frames(2)
		var layout: WorldLayout = scene.layout
		assert_eq(layout.river, seed != 29)
		if layout.river:
			assert_eq(layout.camp.x > FirstTrail.RIVER.end.x, seed == 0)
			assert_not_null(scene.get_node_or_null("FirstTrail"))
		else:
			assert_null(scene.get_node_or_null("FirstTrail"))
		var counts := {"ground_stone": 0, "ground_stick": 0, "tree": 0, "bush": 0}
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
					counts[resource.node_id] += 1
		assert_gte(counts.ground_stone, 4)
		assert_gte(counts.ground_stick, 4)
		assert_gte(counts.tree, 3)
		assert_gte(counts.bush, 3)
		assert_false(layout.reserved(Vector2(288, 3000)), "No infinite authored barrier")
		scene.get_parent().queue_free()
		await _post_frames(2)
