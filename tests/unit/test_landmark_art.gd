extends GutTest

const GROUND := preload("res://src/world/ground.gd")
const MAIN := preload("res://src/main.tscn")
const METRICS := preload("res://src/world/debug/resource_profile_metrics.gd")
const DIR := "res://assets/environment/p08-landmarks/"


func test_exact_painted_assets_and_signed_candidate_geometry() -> void:
	var manifest: Dictionary = JSON.parse_string(
		FileAccess.get_file_as_string(DIR + "manifest.json")
	)
	for asset: Dictionary in manifest.assets:
		assert_eq(FileAccess.get_sha256(DIR + asset.file), asset.sha256)
		var texture: Texture2D = LandmarkArt.TEXTURES[asset.biome_key]
		assert_eq(texture.get_size(), LandmarkArt.SOURCE_SIZE)
		assert_eq(Vector2(asset.anchor_px[0], asset.anchor_px[1]), LandmarkArt.ANCHOR)
		var bounds := LandmarkArt.VISIBLE_RECTS[asset.biome_key] as Rect2
		assert_eq(
			bounds.position, Vector2(asset.visible_world_bounds[0], asset.visible_world_bounds[1])
		)
		assert_eq(bounds.end, Vector2(asset.visible_world_bounds[2], asset.visible_world_bounds[3]))
	var layout := WorldLayout.new(29, WorldLayout.V6_VERSION, false)
	for chunk in [Vector2i(-2049, 0), Vector2i(2048, 0), Vector2i(8388608, 0)]:
		assert_eq(LandmarkArt.proposal(layout, chunk), {})


func test_sparse_landmarks_preserve_resource_and_decor_queries() -> void:
	var kinds := {"stone": 0, "heath": 0}
	var rolls := 0
	var attempts := 0
	var accepted := 0
	var chunks: Array[Vector2i] = []
	for y in METRICS.AXES:
		for x in METRICS.AXES:
			chunks.append(Vector2i(x, y))
	# Also near camp/river and guarded signed extremes.
	chunks.append_array(
		[Vector2i.ZERO, Vector2i(-1, 0), Vector2i(1, 0), Vector2i(-2048, 0), Vector2i(2047, 0)]
	)
	for seed in METRICS.SEEDS:
		var layout := WorldLayout.new(seed, WorldLayout.V6_VERSION, false)
		var replay := WorldLayout.new(seed, WorldLayout.V6_VERSION, false)
		var historical := WorldLayout.new(seed, WorldLayout.V5_VERSION, false)
		var expected := {}
		for chunk in chunks:
			var decor := layout.decor_chunk(chunk)
			var resources := layout.resource_chunk(chunk)
			var entry := LandmarkArt.entry_for_chunk(layout, chunk, decor)
			expected[chunk] = entry
			assert_eq(LandmarkArt.entry_for_chunk(historical, chunk, []), {})
			assert_eq(layout.query_cache_size(), 0)
			assert_eq(layout.resource_chunk(chunk), resources)
			assert_eq(layout.decor_chunk(chunk), decor)
			attempts += 1
			if layout.field.unit(LandmarkArt.DOMAIN, chunk) < LandmarkArt.PROBABILITY:
				rolls += 1
			if entry.is_empty():
				continue
			accepted += 1
			kinds[entry.kind] += 1
			assert_eq(entry.key, Vector3i(LandmarkArt.DOMAIN, chunk.x, chunk.y))
			assert_eq(WorldLayout.chunk_for(entry.point), chunk)
			var chunk_rect := Rect2(Vector2(chunk) * 512.0, Vector2.ONE * 512.0)
			assert_true(chunk_rect.encloses(entry.clearance))
			assert_true(chunk_rect.encloses(entry.rect))
			var sample := layout.field.sample(entry.point)
			assert_eq(entry.kind, sample.biome)
			assert_gte(sample.weights[WorldField.KINDS.find(entry.kind)], LandmarkArt.MIN_CORE)
			assert_gte(entry.point.distance_to(layout.camp), LandmarkArt.CAMP_MARGIN)
			if layout.river:
				assert_true(FirstTrail.placement_allowed(entry.clearance, ""))
				assert_false(entry.clearance.intersects(FirstTrail.GROVE))
			for point in resources + decor:
				assert_false(entry.clearance.has_point(point.point))
			var occupied: Array[Dictionary] = [{"point": entry.point}]
			assert_eq(LandmarkArt.entry_for_chunk(layout, chunk, occupied), {})
		for i in range(chunks.size() - 1, -1, -1):
			var chunk := chunks[i]
			assert_eq(
				LandmarkArt.entry_for_chunk(replay, chunk, replay.decor_chunk(chunk)),
				expected[chunk]
			)
			assert_eq(replay.query_cache_size(), 0)
	assert_between(float(rolls) / attempts, 0.12, 0.28)
	assert_lt(accepted, rolls)
	assert_gt(kinds.stone, 0)
	assert_gt(kinds.heath, 0)
	print(
		(
			"P08 sampled %d/%d accepted, prefilters %d, families %s"
			% [accepted, attempts, rolls, kinds]
		)
	)


func test_actual_ground_streaming_recreates_same_landmark_below_world() -> void:
	var actual_seed := 0
	var found := {}
	var piece := Vector2i.ZERO
	for seed in METRICS.SEEDS:
		var layout := WorldLayout.new(seed, WorldLayout.V6_VERSION, false)
		for y in METRICS.AXES:
			for x in METRICS.AXES:
				var chunk := Vector2i(x, y)
				var entry := LandmarkArt.entry_for_chunk(layout, chunk, layout.decor_chunk(chunk))
				if not entry.is_empty() and entry.kind == "stone":
					found = entry
					piece = chunk
					actual_seed = seed
					break
			if not found.is_empty():
				break
		if not found.is_empty():
			break
	assert_false(found.is_empty())
	if found.is_empty():
		return
	var scene := MAIN.instantiate()
	var viewport := SubViewport.new()
	viewport.size = Vector2i(880, 495)
	viewport.world_2d = World2D.new()
	add_child_autofree(viewport)
	scene.world_seed = actual_seed
	viewport.add_child(scene)
	var player: Player = scene.get_node("World/Player")
	var ground = scene.get_node("Ground")
	assert_true(ground.get_index() < player.get_parent().get_index())
	var origin := player.position
	var crossing := Vector2(found.point) + Vector2(-43, -15)
	player.position = crossing
	for i in 5:
		await get_tree().process_frame
		await get_tree().create_timer(0.0).timeout
	var layer: Node2D = ground._decor_root.get_child(ground._decor_order.find(piece))
	assert_eq(layer.landmark, found)
	assert_eq(layer.get_child_count(), 0)
	assert_eq(layer.position, Vector2(piece) * 512.0)
	print("P08 actual rock QA fixture seed %d: %s (%s)" % [actual_seed, found.point, piece])
	Input.action_press("move_right")
	await wait_physics_frames(50)
	Input.action_release("move_right")
	assert_gt(player.position.x, found.point.x + 39.0, "walk over bedrock without new collider")
	player.position = origin
	for i in 4:
		await get_tree().process_frame
		await get_tree().create_timer(0.0).timeout
	assert_false(ground._decor_order.has(piece))
	player.position = crossing
	for i in 6:
		await get_tree().process_frame
		await get_tree().create_timer(0.0).timeout
	var revisited: Node2D = ground._decor_root.get_child(ground._decor_order.find(piece))
	assert_eq(revisited.landmark, found)
	assert_eq(revisited.get_child_count(), 0)
	assert_eq(scene.missing_visible_chunks(), 0)
