extends GutTest

const PLAYER_SCENE := preload("res://src/player/player.tscn")
const RESOURCE_SCENE := preload("res://src/world/resource_node.tscn")


func test_visual_hash_is_signed_order_independent_and_membership_weighted() -> void:
	var field := WorldField.new(29)
	var points: Array[Vector2] = []
	var expected := {}
	var kinds := {}
	for y in range(-9, 10):
		for x in range(-9, 10):
			var point := Vector2(x * 1387 + 0.25, y * 891 - 0.125)
			points.append(point)
			var sample := field.sample(point)
			var species := TreeSpeciesArt.choose(field, point)
			assert_eq(species, TreeSpeciesArt.choose_weighted(field.seed, point, sample.weights))
			expected[point] = species
			kinds[species] = true
	assert_eq(kinds.size(), 3)
	points.reverse()
	for point in points:
		assert_eq(TreeSpeciesArt.choose(field, point), expected[point])
	var meadow_conifer := 0
	var stone_conifer := 0
	for point in points:
		var low := TreeSpeciesArt.choose_weighted(29, point, Vector4(1, 0, 0, 0))
		var high := TreeSpeciesArt.choose_weighted(29, point, Vector4(0, 0, 1, 0))
		if low == TreeSpeciesArt.FALLBACK:
			assert_eq(high, low)
		if low == TreeSpeciesArt.CONIFER:
			meadow_conifer += 1
		if high == TreeSpeciesArt.CONIFER:
			stone_conifer += 1
	assert_gt(stone_conifer, meadow_conifer * 2)
	assert_eq(TreeSpeciesArt.choose(WorldField.new(29, 4), Vector2.ZERO), TreeSpeciesArt.FALLBACK)
	assert_eq(TreeSpeciesArt.choose(field, Vector2.INF), TreeSpeciesArt.FALLBACK)


func test_tree_assets_share_anchor_scale_and_exact_scaled_alpha_hulls() -> void:
	for species in [TreeSpeciesArt.BROADLEAF, TreeSpeciesArt.CONIFER]:
		for layer in ["trunk", "crown"]:
			var tex: Texture2D = TreeSpeciesArt.TEXTURES[species + "_" + layer]
			assert_eq(tex.get_size(), TreeSpeciesArt.SOURCE_SIZE)
		for radius in [17.0, 20.0, 23.0]:
			var rect := TreeSpeciesArt.texture_rect(radius)
			var scale := TreeSpeciesArt.species_scale(radius)
			assert_almost_eq(
				rect.position + TreeSpeciesArt.ANCHOR * scale, Vector2.ZERO, Vector2.ONE * 0.001
			)
			var polygon := TreeSpeciesArt.crown_polygon(species, radius)
			var hull := Rect2(polygon[0], Vector2.ZERO)
			for p in polygon:
				hull = hull.expand(p)
			var bounds := TreeSpeciesArt.crown_bounds(species, radius)
			assert_almost_eq(hull.position, bounds.position, Vector2.ONE * 0.001)
			assert_almost_eq(hull.size, bounds.size, Vector2.ONE * 0.001)
			var width := 104.0 if species == TreeSpeciesArt.BROADLEAF else 64.0
			assert_almost_eq(bounds.size.x, width * radius / 20.0, 0.001)


func test_two_visual_species_fade_only_when_behind_and_have_identical_resource_state() -> void:
	var world := Node2D.new()
	world.y_sort_enabled = true
	add_child_autofree(world)
	var hero: Player = PLAYER_SCENE.instantiate()
	hero.static_world_art = true
	world.add_child(hero)
	hero.set_physics_process(false)
	var snapshots := []
	var loot := []
	for species in [TreeSpeciesArt.BROADLEAF, TreeSpeciesArt.CONIFER]:
		var tree: ResourceNode = RESOURCE_SCENE.instantiate()
		tree.tree_art_species = species
		world.add_child(tree)
		await wait_physics_frames(2)
		assert_eq(tree.get_node("Base").shape.radius, 7.0)
		assert_true(tree.stream_snapshot().is_empty())
		hero.position = Vector2(0, -40)
		tree._physics_process(1.0)
		assert_eq(tree.crown_alpha(), Occlusion.FADED_ALPHA)
		assert_true(tree.stream_snapshot().is_empty())
		hero.position = Vector2(0, 20)
		tree._physics_process(1.0)
		assert_eq(tree.crown_alpha(), 1.0)
		hero.position = Vector2(140, -40)
		tree._physics_process(1.0)
		assert_eq(tree.crown_alpha(), 1.0)
		loot.append(tree.hit(6.0))
		assert_eq(tree.node_id, "stump")
		assert_eq(tree.tree_art_species, species, "Regrowth keeps original art selection")
		assert_eq(tree.crown_alpha(), 1.0)
		snapshots.append(tree.stream_snapshot())
		tree.free()
	assert_eq(loot[0], loot[1])
	assert_eq(snapshots[0], snapshots[1], "Art selection never mutates resource snapshot or RNG")
	assert_false(snapshots[0].has("tree_art_species"))
