extends GutTest

const METRICS := preload("res://src/world/debug/resource_profile_metrics.gd")
const MAIN := preload("res://src/main.tscn")
const FIXTURE := "res://tests/unit/fixtures/resource_profile_v5.json"


func test_v5_exact_replay_and_v6_regional_distribution() -> void:
	var baseline: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(FIXTURE))
	var totals := {}
	for kind in WorldLayout.KINDS:
		totals[kind] = {
			"chunks": 0, "core_chunks": 0, "counts": [0, 0, 0, 0], "core_counts": [0, 0, 0, 0]
		}
	for seed in METRICS.SEEDS:
		var old := WorldLayout.new(seed, WorldLayout.V5_VERSION, false)
		var fresh := WorldLayout.new(seed, WorldLayout.V6_VERSION, false)
		assert_eq(fresh.camp, old.camp)
		assert_eq(fresh.river, old.river)
		assert_eq(fresh._anchors, old._anchors)
		var entries := []
		for chunk in [
			Vector2i(-25, 3), Vector2i.ZERO, Vector2i(24, -4), Vector2i(-2048, 0), Vector2i(2047, 0)
		]:
			entries.append(old.resource_chunk(chunk))
			assert_eq(fresh.terrain_grid(chunk, 128), old.terrain_grid(chunk, 128))
		assert_eq(var_to_str(entries).sha256_text(), baseline.snapshots[str(seed)])
		for y in METRICS.AXES:
			for x in METRICS.AXES:
				var chunk := Vector2i(x, y)
				var sample := fresh.field.sample(Vector2(chunk) * 512.0 + Vector2.ONE * 256.0)
				var row: Dictionary = totals[sample.biome]
				var core: bool = sample.weights[WorldLayout.KINDS.find(sample.biome)] >= 0.60
				row.chunks += 1
				if core:
					row.core_chunks += 1
				for entry in fresh.resource_chunk(chunk):
					var index := WorldLayout.RESOURCE_KINDS.find(entry.kind)
					row.counts[index] += 1
					if core:
						row.core_counts[index] += 1
	var old_total := 0
	var new_total := 0
	var focus := {"meadow": 2, "forest": 0, "stone": 3, "heath": 1}
	for kind in WorldLayout.KINDS:
		var before: Dictionary = baseline.rows[kind]
		var after: Dictionary = totals[kind]
		assert_eq(after.chunks, int(before.chunks))
		assert_eq(after.core_chunks, int(before.core_chunks))
		var index: int = focus[kind]
		assert_gt(after.core_counts[index], int(before.core_counts[index] * 1.10), kind)
		for i in 4:
			assert_gt(after.core_counts[i], 0, "No exclusive resources: " + kind)
			old_total += int(before.counts[i])
			new_total += after.counts[i]
	assert_between(float(new_total) / old_total, 0.90, 1.10)


func test_cluster_signed_boundaries_and_resource_ownership() -> void:
	var a := WorldLayout.new(29, WorldLayout.V6_VERSION, false)
	var b := WorldLayout.new(29, WorldLayout.V6_VERSION, false)
	assert_eq(a._cluster_multiplier(a.camp + Vector2(500, 0)), 1.0)
	for x in [-3840.0, -768.0, 768.0, 3840.0]:
		var left := a._cluster_multiplier(Vector2(x - 0.01, 9000))
		var right := a._cluster_multiplier(Vector2(x + 0.01, 9000))
		assert_almost_eq(left, right, 0.001)
		assert_between(left, 0.98, 1.20)
	var chunks := [
		Vector2i(-25, -2),
		Vector2i(-24, -2),
		Vector2i(23, 3),
		Vector2i(24, 3),
		Vector2i(-2048, 0),
		Vector2i(2047, 0)
	]
	var snapshots := {}
	var keys := {}
	var points: Array[Vector2] = []
	for chunk in chunks:
		var entries := a.resource_chunk(chunk)
		snapshots[chunk] = entries
		for entry in entries:
			assert_eq(WorldLayout.chunk_for(entry.point), chunk)
			assert_false(keys.has(entry.key))
			keys[entry.key] = true
			for point in points:
				assert_gte(point.distance_to(entry.point), WorldLayout.MIN_SPACING - 0.01)
			points.append(entry.point)
		assert_eq(a.query_cache_size(), 0)
	chunks.reverse()
	for chunk in chunks:
		assert_eq(b.resource_chunk(chunk), snapshots[chunk])
		assert_eq(b.resource_chunk(chunk), snapshots[chunk])
	for invalid in [Vector2i(2048, 0), Vector2i(-2049, 0), Vector2i(8388608, 0)]:
		assert_eq(b.resource_chunk(invalid), [])


func test_default_v6_main_uses_art_mastery_and_streams_mutations() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(880, 495)
	viewport.world_2d = World2D.new()
	add_child_autofree(viewport)
	var scene := MAIN.instantiate()
	scene.world_seed = 29
	viewport.add_child(scene)
	assert_eq(scene.world_version, WorldLayout.V6_VERSION)
	assert_eq(
		scene._choose_version(PackedStringArray(["--world-version=5"]), ""), WorldLayout.V5_VERSION
	)
	var player: Player = scene.get_node("World/Player")
	assert_true(player.static_world_art)
	assert_true(player.progression.mastery_enabled)
	assert_true(scene.get_node("Ground")._d04_active)
	var origin := player.position
	var anchor: Dictionary = scene.layout._anchors[8]
	var chunk := WorldLayout.chunk_for(anchor.point)
	var node: ResourceNode = scene._materialized[chunk][anchor.key]
	node.hit(1.0)
	var hits := node.harvest.hits_left
	player.position = origin + Vector2(8192, 8192)
	for i in 4:
		await get_tree().process_frame
		await get_tree().create_timer(0.0).timeout
	assert_false(scene._materialized.has(chunk))
	assert_eq(scene.missing_visible_chunks(), 0)
	player.position = origin
	for i in 5:
		await get_tree().process_frame
		await get_tree().create_timer(0.0).timeout
	assert_eq(scene._materialized[chunk][anchor.key].harvest.hits_left, hits)
	assert_eq(scene.missing_visible_chunks(), 0)
