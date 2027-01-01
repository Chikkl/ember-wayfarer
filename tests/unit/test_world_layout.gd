extends GutTest

const MAIN := preload("res://src/main.tscn")
const METRIC := preload("res://src/world/debug/biome_scale_metrics.gd")


func test_versioned_hash_vectors_and_signed_coordinates() -> void:
	assert_eq(WorldField.keyed_hash(7, 301, -1, 0), 106005177)
	assert_eq(WorldField.keyed_hash(7, 301, 1, 0), 329936493)
	assert_eq(WorldField.keyed_hash(7, 401, -1, 0), 414333479)
	assert_eq(WorldField.keyed_hash(7, 301, -512, 512, 3), 230804926)
	assert_eq(WorldField.keyed_hash(2147483655, 301, -1, 0), 81519798)
	assert_eq(WorldField.keyed_hash(7, 301, -1, 0, 1), 2114278862)
	assert_eq(WorldLayout.chunk_for(Vector2(-1, -1)), Vector2i(-1, -1))
	assert_eq(WorldLayout.chunk_for(Vector2(-512, -512)), Vector2i(-1, -1))
	assert_eq(WorldLayout.chunk_for(Vector2(-513, 512)), Vector2i(-2, 1))
	assert_eq(WorldLayout.chunk_for(Vector2(511, 512)), Vector2i(0, 1))


func test_remote_signed_chunks_cannot_overflow_into_finite_world() -> void:
	var layout := WorldLayout.new(29, WorldLayout.V3_VERSION, false)
	for remote in [
		Vector2i(8388608, 0),
		Vector2i(-8388608, 0),
		Vector2i(0, 8388608),
		Vector2i(2147483647, -2147483648)
	]:
		assert_eq(layout.resource_chunk(remote), [])
		assert_eq(layout.decor_chunk(remote), [])
	assert_eq(layout._make_candidate(Vector2i(67108864, 0)), {})
	assert_eq(layout._make_candidate(Vector2i(-67108864, 0)), {})
	assert_false(layout.decor_allowed(Vector2(4294967296.0, 0)))
	assert_false(layout.decor_allowed(Vector2(-4294967296.0, 0)))
	assert_eq(WorldLayout.chunk_for(Vector2(1e14, -1e14)), Vector2i(2147483647, -2147483648))
	assert_eq(WorldLayout.chunk_for(Vector2(-1280, 0)), Vector2i(-3, 0))
	assert_eq(layout.resource_chunk(Vector2i(-4, 0)), [])
	assert_eq(layout.resource_chunk(Vector2i(3, 0)), [])
	assert_eq(layout.terrain_grid(Vector2i(8388608, 0), 512), [])
	assert_eq(layout.terrain_grid(Vector2i(-8388608, 0), 512), [])
	assert_eq(layout.terrain_grid(Vector2i(2147483647, -2147483648), 512), [])


func test_supported_field_domain_has_finite_samples_and_rejects_invalid_edges() -> void:
	var layout := WorldLayout.new(29, WorldLayout.V3_VERSION, false)
	var limit := WorldField.MAX_COORD_PX
	for point in [
		Vector2(limit, limit),
		Vector2(-limit, -limit),
		Vector2(limit, -limit),
		Vector2(-limit, limit)
	]:
		assert_true(WorldField.supports(point))
		var sample := layout.field.sample(point)
		assert_false(sample.is_empty())
		for key in ["height", "moisture", "temperature", "continentality", "ridge"]:
			assert_true(is_finite(float(sample[key])))
		assert_true(sample.weights.is_finite())
	for point in [
		Vector2(limit + 1, 0),
		Vector2(-limit - 1, 0),
		Vector2(0, limit + 1),
		Vector2(INF, 0),
		Vector2(0, -INF),
		Vector2(NAN, 0)
	]:
		assert_false(WorldField.supports(point))
		assert_eq(layout.field.sample(point), {})
		assert_eq(layout.biome_at(point), "")
	for chunk in [Vector2i(2047, 0), Vector2i(-2048, 0), Vector2i(0, 2047), Vector2i(0, -2048)]:
		var grid := layout.terrain_grid(chunk, 512)
		assert_eq(grid.size(), 4)
		assert_eq(grid[0], layout.field.sample(Vector2(chunk) * WorldLayout.CHUNK_PX))
		assert_ne(grid[0], layout.field.sample(Vector2.ZERO))
		for sample in grid:
			assert_true(sample.weights.is_finite())
	for chunk in [
		Vector2i(2048, 0),
		Vector2i(-2049, 0),
		Vector2i(0, 2048),
		Vector2i(0, -2049),
		Vector2i(2147483647, 2147483647),
		Vector2i(-2147483648, -2147483648)
	]:
		assert_eq(layout.terrain_grid(chunk, 512), [])


func test_seed_reproduces_fields_and_soft_borders() -> void:
	var all_kinds := {}
	for seed in [0, 3, 7, 17, 81, 1002]:
		var a := WorldLayout.new(seed, WorldLayout.V3_VERSION, false)
		var b := WorldLayout.new(seed, WorldLayout.V3_VERSION, false)
		assert_eq(a.camp, b.camp)
		assert_eq(a.river, b.river)
		var kinds := {}
		for y in range(-1024, 1025, 128):
			for x in range(-1024, 1025, 128):
				var point := Vector2(x, y)
				var sample := a.field.sample(point)
				assert_eq(sample, b.field.sample(point))
				var weights: Vector4 = sample.weights
				assert_almost_eq(weights.x + weights.y + weights.z + weights.w, 1.0, 0.00001)
				var neighbor := a.field.sample(point + Vector2(1, 0))
				assert_lt(absf(sample.height - neighbor.height), 0.05)
				assert_lt(absf(sample.moisture - neighbor.moisture), 0.05)
				kinds[sample.biome] = true
				all_kinds[sample.biome] = true
		assert_gte(kinds.size(), 3)
	assert_eq(all_kinds.size(), 4)
	var layout := WorldLayout.new(7, WorldLayout.V3_VERSION, false)
	var west := layout.terrain_grid(Vector2i(-1, -1), 32)
	var east := layout.terrain_grid(Vector2i(0, -1), 32)
	var south := layout.terrain_grid(Vector2i(-1, 0), 32)
	for i in 17:
		assert_eq(west[i * 17 + 16], east[i * 17])
		assert_eq(west[16 * 17 + i], south[i])


func test_chunk_queries_are_order_independent_and_own_every_point_once() -> void:
	for seed in [7, 12]:
		var chunks := WorldLayout.finite_chunks(WorldLayout.V3_VERSION)
		var a := WorldLayout.new(seed, WorldLayout.V3_VERSION, false)
		var b := WorldLayout.new(seed, WorldLayout.V3_VERSION, false)
		var forward := {}
		var decor_forward := {}
		for chunk in chunks:
			forward[chunk] = a.resource_chunk(chunk)
			decor_forward[chunk] = a.decor_chunk(chunk)
		chunks.reverse()
		var points := {}
		var decoration := {}
		var keys := {}
		var bad := 0
		for chunk in chunks:
			var resources := b.resource_chunk(chunk)
			var accents := b.decor_chunk(chunk)
			assert_eq(resources, forward[chunk])
			assert_eq(accents, decor_forward[chunk])
			for node in resources:
				if points.has(node.point) or WorldLayout.chunk_for(node.point) != chunk:
					bad += 1
				if keys.has(node.key):
					bad += 1
				keys[node.key] = true
				points[node.point] = node.kind
			for entry in accents:
				if decoration.has(entry.point) or WorldLayout.chunk_for(entry.point) != chunk:
					bad += 1
				if keys.has(entry.key):
					bad += 1
				keys[entry.key] = true
				decoration[entry.point] = true
		assert_eq(bad, 0)
		var full := WorldLayout.new(seed, WorldLayout.V3_VERSION)
		assert_eq(points.size(), full.nodes.size())
		for node in full.nodes:
			assert_eq(points[node.point], node.kind)
		var positions := points.keys()
		var overlap := 0
		for i in positions.size():
			for j in range(i + 1, positions.size()):
				if positions[i].distance_to(positions[j]) < WorldLayout.MIN_SPACING - 0.001:
					overlap += 1
		assert_eq(overlap, 0, "No cross-chunk resource overlap")
		assert_gt(points.size(), 100)
		assert_gt(decoration.size(), 100)


func test_legacy_fixture_is_explicit_and_retains_published_seed_7() -> void:
	var old := WorldLayout.new(7, WorldLayout.LEGACY_VERSION)
	assert_eq(old.camp, Vector2.ZERO)
	assert_true(old.river)
	assert_eq(old.nodes.size(), 223)
	assert_eq(old.nodes, LegacyWorldLayout.new(7).nodes)
	var current := WorldLayout.new(7, WorldLayout.V3_VERSION)
	assert_eq(current.version, WorldLayout.V3_VERSION)
	assert_not_null(current.field)
	assert_ne(current.nodes, old.nodes)


func test_many_new_seeds_have_dry_spawn_and_basic_resources() -> void:
	var camps := {}
	var west := false
	var east := false
	var dry := false
	for seed in range(0, 50):
		var layout := WorldLayout.new(seed, WorldLayout.V3_VERSION)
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


func test_cli_seed_is_signed_and_version_is_not_implied_by_seed() -> void:
	var scene := MAIN.instantiate()
	autofree(scene)
	assert_eq(scene._choose_seed(PackedStringArray(["--seed=-123"]), ""), -123)
	assert_eq(scene._choose_version(PackedStringArray(["--seed=7"]), ""), WorldLayout.VERSION)
	assert_eq(
		scene._choose_version(PackedStringArray(["--world-version=1"]), ""),
		WorldLayout.LEGACY_VERSION
	)
	assert_eq(
		scene._choose_version(PackedStringArray(["--world-version=2"]), ""), WorldLayout.V2_VERSION
	)
	assert_eq(
		scene._choose_version(PackedStringArray(["--world-version=3"]), ""), WorldLayout.V3_VERSION
	)
	assert_eq(
		scene._choose_version(PackedStringArray(["--world-version=4"]), ""), WorldLayout.V4_VERSION
	)


func test_v3_macro_profile_preserves_v2_seed_identity_but_enlarges_fields() -> void:
	var before := WorldLayout.new(29, WorldLayout.V2_VERSION)
	var after := WorldLayout.new(29, WorldLayout.V3_VERSION)
	assert_eq(before.version, 2)
	assert_eq(after.version, 3)
	assert_eq(before.camp, Vector2(-64, 160))
	assert_eq(before.camp, after.camp)
	assert_eq(before.river, after.river)
	assert_ne(before.nodes, after.nodes)
	for point in [Vector2(-992, 576), Vector2(192, -384), Vector2(0, 0), Vector2(544, 736)]:
		var macro := after.field.sample(point)
		var previous := before.field.sample(point / WorldField.MACRO_SCALE)
		assert_false(previous.has("surface"))
		assert_true(macro.has("surface"))
		assert_lt(absf(macro.height - previous.height), 0.001)
		assert_lt(absf(macro.moisture - previous.moisture), 0.001)
		assert_lt(absf(macro.temperature - previous.temperature), 0.001)
		assert_eq(
			macro.weights, WorldField.classify(macro.height, macro.moisture, macro.temperature)
		)
		assert_eq(macro.biome, previous.biome)


func test_macro_profile_reduces_transitions_across_twelve_seeds() -> void:
	var before := METRIC.aggregate(METRIC.SEEDS, WorldField.V2_VERSION)
	var after := METRIC.aggregate(METRIC.SEEDS, WorldField.V3_VERSION)
	assert_lt(float(after.transitions), float(before.transitions) * 0.55)
	assert_gt(after.mean_run_px, before.mean_run_px * 1.9)
	assert_gte(float(after.median_run_px), float(before.median_run_px) * 1.8)
	assert_gt(after.largest_fraction_mean, before.largest_fraction_mean * 2.5)
	assert_eq(after.kinds, 4)
	for i in METRIC.SEEDS.size():
		assert_lt(after.per_seed[i].transitions, before.per_seed[i].transitions)
		assert_gte(after.per_seed[i].kinds, 2)


func test_before_after_capture_pin_same_seed_and_walk_but_different_profile() -> void:
	var before: Dictionary = CaptureTakes.ALL["worldgen-coordinates"]
	var after: Dictionary = CaptureTakes.ALL["worldgen-biome-scale"]
	assert_eq(before.world_seed, after.world_seed)
	assert_eq(before.steps, after.steps)
	assert_eq(before.world_version, WorldLayout.V2_VERSION)
	assert_eq(after.world_version, WorldLayout.V3_VERSION)


func test_actual_main_respects_seed_spawn_and_optional_creek_recipe() -> void:
	for seed in [1, 4, 7, 12]:
		var viewport := SubViewport.new()
		viewport.size = Vector2i(1280, 720)
		viewport.world_2d = World2D.new()
		add_child_autofree(viewport)
		var scene := MAIN.instantiate()
		scene.world_seed = seed
		scene.world_version = WorldLayout.V4_VERSION
		viewport.add_child(scene)
		await wait_physics_frames(2)
		var layout: WorldLayout = scene.layout
		var player: Player = scene.get_node("World/Player")
		assert_eq(scene.get_node("World/Campfire").position, layout.camp)
		assert_eq(player.position, layout.camp + Vector2(36, 44))
		assert_eq(scene.get_node_or_null("FirstTrail") != null, layout.river)
		assert_eq(scene.get_node("Ground").layout, layout)
		assert_eq(layout.version, WorldLayout.V4_VERSION)
		assert_not_null(layout.field)
		player.progression.points = 2
		assert_true(player.recipe_tree.open("stonework", player.progression))
		assert_true(player.recipe_tree.open("carpentry", player.progression))
		assert_eq(FirstTrail.BRIDGE in player.crafting.available(), layout.river)
		viewport.queue_free()
		await wait_process_frames(2)
