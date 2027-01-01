extends GutTest

const MAIN := preload("res://src/main.tscn")


func test_seed_reproduces_terrain_and_resource_plan() -> void:
	for seed in [0, 3, 7, 17, 81, 1002]:
		var a := WorldLayout.new(seed)
		var b := WorldLayout.new(seed)
		assert_eq(a.camp, b.camp)
		assert_eq(a.river, b.river)
		assert_eq(a.regions, b.regions)
		assert_eq(a.nodes, b.nodes)
		var kinds := []
		for region in a.regions:
			if region.kind not in kinds:
				kinds.append(region.kind)
		assert_eq(kinds.size(), 4)
		var before := a.nodes.duplicate(true)
		# Terrain/decor lookup must not consume or mutate resource RNG state.
		for i in 30:
			a.biome_at(a.camp + Vector2(i * 19, -i * 3))
			a.decor_allowed(a.camp + Vector2(i * 19, -i * 3))
		assert_eq(a.nodes, before)


func test_many_new_seeds_have_dry_spawn_and_basic_resources() -> void:
	var camps := {}
	var west := false
	var east := false
	var dry := false
	for seed in range(0, 50):
		if seed == WorldLayout.LEGACY_SEED:
			continue
		var layout := WorldLayout.new(seed)
		camps[layout.camp] = true
		if layout.river:
			west = west or layout.camp.x < FirstTrail.RIVER.position.x
			east = east or layout.camp.x > FirstTrail.RIVER.end.x
		else:
			dry = true
		var nearby := {"ground_stone": 0, "ground_stick": 0, "tree": 0, "bush": 0}
		var bad := 0
		var spawn := layout.camp + Vector2(36, 44)
		for node in layout.nodes:
			var point: Vector2 = node.point
			if absf(point.x) > WorldLayout.HALF or absf(point.y) > WorldLayout.HALF:
				bad += 1
			if point.distance_to(spawn) < 30:
				bad += 1
			if layout.river and FirstTrail.reserved(point):
				bad += 1
			if point.distance_to(layout.camp) <= 300:
				if (
					not layout.river
					or (
						(point.x < FirstTrail.RIVER.position.x)
						== (layout.camp.x < FirstTrail.RIVER.position.x)
					)
				):
					nearby[node.kind] += 1
		assert_eq(bad, 0, "seed %d safe bounds/start/reservations" % seed)
		assert_gte(nearby.ground_stone, 4, "seed %d" % seed)
		assert_gte(nearby.ground_stick, 4, "seed %d" % seed)
		assert_gte(nearby.tree, 3, "seed %d" % seed)
		assert_gte(nearby.bush, 3, "seed %d" % seed)
	assert_gt(camps.size(), 30)
	assert_true(west and east and dry, "Both creek banks and dry worlds occur")


func test_actual_main_respects_seed_spawn_and_optional_creek_recipe() -> void:
	for seed in [1, 4, 7, 12]:
		var viewport := SubViewport.new()
		viewport.size = Vector2i(1280, 720)
		viewport.world_2d = World2D.new()
		add_child_autofree(viewport)
		var scene := MAIN.instantiate()
		scene.world_seed = seed
		viewport.add_child(scene)
		await wait_physics_frames(2)
		var layout: WorldLayout = scene.layout
		var player: Player = scene.get_node("World/Player")
		assert_eq(scene.get_node("World/Campfire").position, layout.camp)
		assert_eq(player.position, layout.camp + Vector2(36, 44))
		assert_eq(scene.get_node_or_null("FirstTrail") != null, layout.river)
		assert_eq(scene.get_node("Ground").layout, layout)
		player.progression.points = 2
		assert_true(player.recipe_tree.open("stonework", player.progression))
		assert_true(player.recipe_tree.open("carpentry", player.progression))
		assert_eq(FirstTrail.BRIDGE in player.crafting.available(), layout.river)
		viewport.queue_free()
		await wait_process_frames(2)
