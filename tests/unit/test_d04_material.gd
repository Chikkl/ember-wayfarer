extends GutTest

const GROUND := preload("res://src/world/ground.gd")
const MAIN := preload("res://src/main.tscn")


func test_actual_art_has_lossless_wrap_and_transparent_patch_borders() -> void:
	for texture: Texture2D in [
		D04GroundMaterial.MEADOW_BASE,
		D04GroundMaterial.FOREST_BASE,
		D04GroundMaterial.STONE_BASE,
		D04GroundMaterial.HEATH_BASE
	]:
		var image := texture.get_image()
		assert_eq(image.get_size(), Vector2i(512, 512))
		var seamless := true
		for i in 512:
			seamless = seamless and image.get_pixel(i, 0) == image.get_pixel(i, 511)
			seamless = seamless and image.get_pixel(0, i) == image.get_pixel(511, i)
		assert_true(seamless)
		assert_true(image.has_mipmaps())
	assert_eq(D04GroundMaterial.PATCHES.size(), 4)
	for kind: String in D04GroundMaterial.PATCHES:
		assert_eq(D04GroundMaterial.PATCHES[kind].size(), 3)
		for texture: Texture2D in D04GroundMaterial.PATCHES[kind]:
			var image := texture.get_image()
			assert_eq(image.get_size(), Vector2i(384, 256))
			var transparent_border := true
			for i in 384:
				transparent_border = transparent_border and image.get_pixel(i, 0).a == 0.0
				transparent_border = transparent_border and image.get_pixel(i, 255).a == 0.0
			for i in 256:
				transparent_border = transparent_border and image.get_pixel(0, i).a == 0.0
				transparent_border = transparent_border and image.get_pixel(383, i).a == 0.0
			assert_true(transparent_border)
			assert_true(image.get_used_rect().has_area())


func test_base_color_uses_all_four_real_source_means_and_soft_mix() -> void:
	var means := [
		D04GroundMaterial.MEADOW_MEAN,
		D04GroundMaterial.FOREST_MEAN,
		D04GroundMaterial.STONE_MEAN,
		D04GroundMaterial.HEATH_MEAN
	]
	var mix_mean := Vector3.ZERO
	for index in 4:
		var weights := Vector4.ZERO
		weights[index] = 1.0
		var sample := {"weights": weights, "ridge": 0.5}
		var mean: Vector3 = means[index]
		assert_eq(GROUND.d04_field_color(sample), Color(mean.x, mean.y, mean.z))
		assert_ne(GROUND.d04_field_color(sample), GROUND.field_color(sample))
		mix_mean += mean / 4.0
	var mixed := {"weights": Vector4(0.25, 0.25, 0.25, 0.25), "ridge": 0.5}
	var color := GROUND.d04_field_color(mixed)
	assert_almost_eq(color.r, mix_mean.x, 0.00001)
	assert_almost_eq(color.g, mix_mean.y, 0.00001)
	assert_almost_eq(color.b, mix_mean.z, 0.00001)


func test_d04_ground_scene_opt_in_is_v5_only_and_old_chunk_pixels_match() -> void:
	var historical := GROUND.new()
	var old := GROUND.new()
	add_child_autofree(historical)
	add_child_autofree(old)
	historical.use_d04_materials = true
	historical.setup(WorldLayout.new(29, WorldLayout.V4_VERSION, false))
	old.setup(WorldLayout.new(29, WorldLayout.V4_VERSION, false))
	var chunk := Vector2i(-1, 0)
	historical.materialize_chunk(chunk)
	old.materialize_chunk(chunk)
	assert_false(historical._d04_active)
	assert_null(historical.get_node_or_null("PatchChunks"))
	assert_null(historical._terrain_chunks[chunk].material)
	assert_eq(
		historical._terrain_chunks[chunk].texture.get_image().get_data(),
		old._terrain_chunks[chunk].texture.get_image().get_data()
	)


func test_production_weights_and_bases_match_across_natural_signed_seams() -> void:
	var ground := GROUND.new()
	add_child_autofree(ground)
	ground.use_d04_materials = true
	var layout := WorldLayout.new(29, WorldLayout.VERSION, false)
	ground.setup(layout)
	var chunks := [Vector2i(-1, 0), Vector2i(0, 0), Vector2i(3, -13), Vector2i(4, -13)]
	for chunk: Vector2i in chunks:
		ground.materialize_chunk(chunk)
		var terrain = ground._terrain_chunks[chunk]
		var patches = ground._patch_chunks[chunk]
		assert_eq(terrain.weights, patches.weights, "One shared texture, no duplicate weight bake")
		assert_eq(terrain.material.shader, GROUND.D04_SHADER)
		assert_eq(terrain.material.get_shader_parameter("biome_weights"), terrain.weights)
		assert_eq(
			terrain.material.get_shader_parameter("meadow_detail"), D04GroundMaterial.MEADOW_BASE
		)
		assert_eq(
			terrain.material.get_shader_parameter("forest_detail"), D04GroundMaterial.FOREST_BASE
		)
		assert_eq(
			terrain.material.get_shader_parameter("stone_detail"), D04GroundMaterial.STONE_BASE
		)
		assert_eq(
			terrain.material.get_shader_parameter("heath_detail"), D04GroundMaterial.HEATH_BASE
		)
		assert_eq(terrain.material.get_shader_parameter("stone_mean"), D04GroundMaterial.STONE_MEAN)
		assert_eq(terrain.material.get_shader_parameter("heath_mean"), D04GroundMaterial.HEATH_MEAN)
		assert_eq(terrain.material.get_shader_parameter("stone_phase"), Vector2(199, 149))
		assert_eq(terrain.material.get_shader_parameter("heath_phase"), Vector2(51, 211))
		assert_eq(terrain.material.get_shader_parameter("period_px"), 192.0)
		assert_eq(terrain.material.get_shader_parameter("forest_phase"), Vector2(103, 59))
		assert_almost_eq(terrain.material.get_shader_parameter("detail_strength"), 0.66, 0.001)
		assert_eq(
			ground.get_node("DecorChunks").get_child_count(), ground.materialized_chunk_count()
		)
	for pair in [[chunks[0], chunks[1]], [chunks[2], chunks[3]]]:
		var a = ground._terrain_chunks[pair[0]]
		var b = ground._terrain_chunks[pair[1]]
		var a_base: Image = a.texture.get_image()
		var b_base: Image = b.texture.get_image()
		var a_weights: Image = a.weights.get_image()
		var b_weights: Image = b.weights.get_image()
		for y in 33:
			assert_eq(a_base.get_pixel(32, y), b_base.get_pixel(0, y))
			assert_eq(a_weights.get_pixel(32, y), b_weights.get_pixel(0, y))
	# Existing natural field at second seam, not a special gameplay spawn.
	var a_weight: Vector4 = layout.field.sample(Vector2(2032, -6656)).weights
	var b_weight: Vector4 = layout.field.sample(Vector2(2064, -6656)).weights
	assert_gt(a_weight.y, a_weight.x)
	assert_gt(b_weight.x, b_weight.y)


func test_production_patch_profiles_keep_manifest_widths_and_no_old_decor_change() -> void:
	var layout := WorldLayout.new(29, WorldLayout.VERSION, false)
	var profiles := D04GroundMaterial.patch_profiles(D04GroundMaterial.PATCHES)
	var crossing := 0
	var last := {}
	for x in range(-4, 5):
		var chunk := Vector2i(x, -1)
		var nodes := layout.resource_chunk(chunk)
		var decor := layout.decor_chunk(chunk)
		var entries := OrganicPatches.entries_for_chunk(layout, chunk, profiles)
		assert_eq(layout.resource_chunk(chunk), nodes)
		assert_eq(layout.decor_chunk(chunk), decor)
		assert_lte(entries.size(), 36)
		var now := {}
		for entry in entries:
			var width: Vector2 = D04GroundMaterial.WIDTHS[entry.kind][entry.variant]
			assert_between(entry.full_rect.size.x, width.x, width.y)
			assert_almost_eq(entry.full_rect.size.x / entry.full_rect.size.y, 1.5, 0.0001)
			assert_between(entry.opacity, 0.8, 1.0)
			if last.has(entry.key):
				assert_almost_eq(last[entry.key].uv.end.x, entry.uv.position.x, 0.0001)
				assert_false(last[entry.key].rect.intersects(entry.rect))
				crossing += 1
			now[entry.key] = entry
		last = now
	assert_gt(crossing, 0)


func test_normal_main_enables_d04_and_stream_retirement_reconstructs_material() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.world_2d = World2D.new()
	add_child_autofree(viewport)
	var scene := MAIN.instantiate()
	scene.world_seed = 29
	viewport.add_child(scene)
	var ground = scene.get_node("Ground")
	var player: Player = scene.get_node("World/Player")
	assert_true(ground._d04_active)
	var origin := player.position
	var chunk := WorldLayout.chunk_for(origin)
	var start_base = ground._terrain_chunks[chunk]
	var start_patch = ground._patch_chunks[chunk]
	var base_data: PackedByteArray = start_base.texture.get_image().get_data()
	var weights_data: PackedByteArray = start_base.weights.get_image().get_data()
	var patch_entries: Array = start_patch.entries.duplicate(true)
	for offset in [Vector2(8192, 8192), Vector2.ZERO]:
		player.position = origin + offset
		for frame in 5:
			await get_tree().process_frame
			await get_tree().create_timer(0.0).timeout
		assert_eq(scene.missing_visible_chunks(), 0)
		assert_lte(scene.materialized_chunk_count(), 49)
		assert_eq(ground._patch_chunks.size(), scene.materialized_chunk_count())
		assert_eq(
			ground.get_node("PatchChunks").get_child_count(), scene.materialized_chunk_count()
		)
	assert_false(is_instance_valid(start_base))
	assert_false(is_instance_valid(start_patch))
	assert_eq(ground._terrain_chunks[chunk].texture.get_image().get_data(), base_data)
	assert_eq(ground._terrain_chunks[chunk].weights.get_image().get_data(), weights_data)
	assert_eq(ground._patch_chunks[chunk].entries, patch_entries)
	assert_eq(scene.materialization_stats().mutations, 0)


func test_all_four_actual_patch_families_use_native_widths_and_cross_real_seams() -> void:
	var layout := WorldLayout.new(29, WorldLayout.VERSION, false)
	var profiles := D04GroundMaterial.patch_profiles(D04GroundMaterial.PATCHES)
	var seen := {}
	var crossings := {}
	# Technical field queries only, no special player spawn or route.
	for y in range(-24, 25, 3):
		var last := {}
		for x in range(-24, 25):
			var chunk := Vector2i(x, y)
			var entries := OrganicPatches.entries_for_chunk(layout, chunk, profiles)
			assert_lte(entries.size(), 36)
			var now := {}
			for entry in entries:
				var width: Vector2 = D04GroundMaterial.WIDTHS[entry.kind][entry.variant]
				assert_between(entry.full_rect.size.x, width.x, width.y)
				assert_almost_eq(entry.full_rect.size.x / entry.full_rect.size.y, 1.5, 0.0001)
				assert_between(entry.opacity, 0.8, 1.0)
				assert_true(Rect2(Vector2(chunk) * 512, Vector2.ONE * 512).encloses(entry.rect))
				seen[entry.kind] = true
				if last.has(entry.key):
					assert_eq(last[entry.key].full_rect, entry.full_rect)
					assert_almost_eq(last[entry.key].uv.end.x, entry.uv.position.x, 0.0001)
					assert_false(last[entry.key].rect.intersects(entry.rect))
					crossings[entry.kind] = true
				now[entry.key] = entry
			last = now
			if seen.size() == 4 and crossings.size() == 4:
				break
		if seen.size() == 4 and crossings.size() == 4:
			break
	assert_eq(seen.size(), 4)
	assert_eq(crossings.size(), 4, "Every actual material family crosses a chunk boundary")
	assert_eq(layout.query_cache_size(), 0)
