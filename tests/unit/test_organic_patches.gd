extends GutTest
## Synthetic fixtures only. No unapproved production art or game-mode changes.

const GROUND := preload("res://src/world/ground.gd")
const ALL_VARIANTS := {
	"meadow": [Vector2i(128, 128), Vector2i(128, 128)],
	"forest": [Vector2i(128, 128), Vector2i(128, 128)],
	"stone": [Vector2i(128, 128), Vector2i(128, 128)],
	"heath": [Vector2i(128, 128), Vector2i(128, 128)],
}


func _fixture_texture() -> Texture2D:
	var image := Image.create_empty(8, 8, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.7, 0.6, 0.3, 0.5))
	return ImageTexture.create_from_image(image)


func _fixture_config() -> Dictionary:
	var texture := _fixture_texture()
	return {"meadow": [texture], "forest": [texture], "stone": [texture], "heath": [texture]}


func test_half_open_positive_negative_and_corner_clipping_preserves_uv() -> void:
	for boundary in [-512.0, 0.0, 512.0, 1048064.0]:
		var full := Rect2(boundary - 40, -20, 100, 100)
		var left := OrganicPatches.clip_patch(full, Rect2(boundary - 512, -256, 512, 512))
		var right := OrganicPatches.clip_patch(full, Rect2(boundary, -256, 512, 512))
		assert_eq(left.rect.end.x, right.rect.position.x)
		assert_eq(left.uv.end.x, right.uv.position.x)
		assert_eq(left.rect.merge(right.rect), full)
		assert_false(left.rect.intersects(right.rect), "No double-covered area")
		assert_almost_eq(left.uv.end.x, 0.4, 0.00001)
		assert_eq(left.uv.position, Vector2.ZERO)
		assert_almost_eq(right.uv.end.x, 1.0, 0.00001)
	var corner := Rect2(-20, -40, 100, 100)
	var area := 0.0
	for y in [-1, 0]:
		for x in [-1, 0]:
			var clip := OrganicPatches.clip_patch(
				corner, Rect2(Vector2(x, y) * 512, Vector2.ONE * 512)
			)
			area += clip.rect.get_area()
			assert_almost_eq(clip.uv.get_area(), clip.rect.get_area() / corner.get_area(), 0.0001)
	assert_eq(area, corner.get_area())
	assert_eq(OrganicPatches.clip_patch(corner, Rect2(80, 0, 100, 100)), {})


func test_seeded_queries_reproduce_neighbor_fragments_and_have_bounded_halo() -> void:
	var layout := WorldLayout.new(29, WorldLayout.VERSION, false)
	var reverse := WorldLayout.new(29, WorldLayout.VERSION, false)
	var chunks := [Vector2i(-2, -1), Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1)]
	var expected := {}
	var fragments := {}
	var crossings := 0
	for chunk: Vector2i in chunks:
		var result := OrganicPatches.entries_for_chunk(layout, chunk, ALL_VARIANTS)
		expected[chunk] = result
		assert_lte(result.size(), 36, "Only 6×6 possible halo cells")
		var seen := {}
		for entry in result:
			assert_false(seen.has(entry.key))
			seen[entry.key] = true
			assert_true(Rect2(Vector2(chunk) * 512, Vector2.ONE * 512).encloses(entry.rect))
			if fragments.has(entry.key):
				var other: Dictionary = fragments[entry.key]
				assert_eq(entry.full_rect, other.full_rect)
				assert_eq(entry.kind, other.kind)
				assert_eq(entry.variant, other.variant)
				assert_eq(entry.opacity, other.opacity)
				assert_false(entry.rect.intersects(other.rect))
				assert_eq(entry.uv.position.x, other.uv.end.x)
				crossings += 1
			fragments[entry.key] = entry
	chunks.reverse()
	for chunk: Vector2i in chunks:
		assert_eq(OrganicPatches.entries_for_chunk(reverse, chunk, ALL_VARIANTS), expected[chunk])
	assert_gt(crossings, 0, "Actual seeded candidates cross a chunk seam")
	assert_eq(layout.query_cache_size(), 0, "Patch query never uses resource cache")
	assert_eq(reverse.query_cache_size(), 0)


func test_patch_queries_do_not_change_sparse_object_candidates_or_versions() -> void:
	var layout := WorldLayout.new(99, WorldLayout.VERSION, false)
	for chunk in [Vector2i(-1, 0), Vector2i(1, 1)]:
		var nodes := layout.resource_chunk(chunk)
		var decor := layout.decor_chunk(chunk)
		var result := OrganicPatches.entries_for_chunk(layout, chunk, ALL_VARIANTS)
		assert_eq(layout.resource_chunk(chunk), nodes)
		assert_eq(layout.decor_chunk(chunk), decor)
		assert_eq(OrganicPatches.entries_for_chunk(layout, chunk, ALL_VARIANTS), result)
	assert_eq(OrganicPatches.entries_for_chunk(layout, Vector2i(8388608, 0), ALL_VARIANTS), [])
	assert_eq(OrganicPatches.entries_for_chunk(layout, Vector2i.ZERO, {}), [])
	var old := WorldLayout.new(29, WorldLayout.V4_VERSION, false)
	assert_eq(OrganicPatches.entries_for_chunk(old, Vector2i.ZERO, ALL_VARIANTS), [])


func test_ground_default_is_unchanged_and_old_profile_never_creates_patches() -> void:
	var ground := GROUND.new()
	add_child_autofree(ground)
	var layout := WorldLayout.new(29, WorldLayout.VERSION, false)
	ground.setup(layout)
	ground.materialize_chunk(Vector2i.ZERO)
	assert_null(ground.get_node_or_null("PatchChunks"))
	assert_eq(ground._patch_chunks.size(), 0)
	assert_eq(ground.materialized_chunk_count(), 1)
	ground.organic_patch_textures = _fixture_config()
	ground.setup(WorldLayout.new(29, WorldLayout.V4_VERSION, false))
	await wait_process_frames(2)
	ground.materialize_chunk(Vector2i.ZERO)
	assert_null(ground.get_node_or_null("PatchChunks"))
	assert_eq(ground._patch_chunks.size(), 0)


func test_configured_patch_layer_clips_releases_and_reconstructs_with_same_weights() -> void:
	var ground := GROUND.new()
	add_child_autofree(ground)
	ground.organic_patch_textures = _fixture_config()
	var layout := WorldLayout.new(29, WorldLayout.VERSION, false)
	ground.setup(layout)
	var left := Vector2i(-1, 0)
	var right := Vector2i(0, 0)
	ground.materialize_chunk(right)
	ground.materialize_chunk(left)
	ground.materialize_chunk(left)
	var patch_root: Node2D = ground.get_node("PatchChunks")
	assert_eq(patch_root.get_child_count(), 2)
	assert_lt(ground.get_node("TerrainChunks").get_index(), patch_root.get_index())
	assert_lt(patch_root.get_index(), ground.get_node("DecorChunks").get_index())
	var a = ground._patch_chunks[left]
	var b = ground._patch_chunks[right]
	var a_weights: Image = a.weights.get_image()
	var b_weights: Image = b.weights.get_image()
	for y in 33:
		var pixel := a_weights.get_pixel(32, y)
		assert_eq(pixel, b_weights.get_pixel(0, y))
		var sample := layout.field.sample(Vector2(0, y * 16))
		var expected := OrganicPatches.weight_color(sample)
		for channel in 4:
			assert_almost_eq(pixel[channel], expected[channel], 1.0 / 255.0)
	var material: ShaderMaterial = a.material
	assert_eq(material.get_shader_parameter("biome_weights"), a.weights)
	assert_eq(material.get_shader_parameter("chunk_origin"), Vector2(-512, 0))
	assert_eq(material.get_shader_parameter("lattice_size"), 33.0)
	var entries: Array = a.entries.duplicate(true)
	var old_data := a_weights.get_data()
	var base_data: PackedByteArray = ground._terrain_chunks[left].texture.get_image().get_data()
	ground.unmaterialize_chunk(left)
	assert_false(ground._patch_chunks.has(left))
	assert_eq(patch_root.get_child_count(), 1)
	assert_eq(ground.materialized_chunk_count(), 1)
	await wait_process_frames(2)
	assert_false(is_instance_valid(a), "Retired patch node is actually freed")
	ground.materialize_chunk(left)
	var rebuilt = ground._patch_chunks[left]
	assert_eq(rebuilt.entries, entries)
	assert_eq(rebuilt.weights.get_image().get_data(), old_data)
	assert_eq(ground._terrain_chunks[left].texture.get_image().get_data(), base_data)
	assert_eq(patch_root.get_child_count(), 2)
	ground.setup(layout)
	await wait_process_frames(2)
	assert_eq(ground._patch_chunks.size(), 0)
	assert_eq(ground.get_node("PatchChunks").get_child_count(), 0)


func test_texture_config_rejects_malformed_and_bounds_variant_count() -> void:
	var valid := _fixture_texture()
	var non_square_image := Image.create_empty(8, 4, false, Image.FORMAT_RGBA8)
	var non_square := ImageTexture.create_from_image(non_square_image)
	var many := [null, 1, non_square]
	for i in 12:
		many.append(valid)
	var config := OrganicPatches.valid_textures({"forest": many, "unknown": [valid], "stone": 3})
	assert_eq(config.keys(), ["forest"])
	assert_eq(config.forest.size(), OrganicPatches.MAX_VARIANTS)
	assert_eq(OrganicPatches.variant_sizes(config).forest[0], Vector2i(8, 4))


func test_configured_patch_layer_does_not_change_base_or_existing_decor() -> void:
	var before := GROUND.new()
	var after := GROUND.new()
	add_child_autofree(before)
	add_child_autofree(after)
	after.organic_patch_textures = _fixture_config()
	before.setup(WorldLayout.new(29, WorldLayout.VERSION, false))
	after.setup(WorldLayout.new(29, WorldLayout.VERSION, false))
	var chunk := Vector2i(-1, 0)
	before.materialize_chunk(chunk)
	after.materialize_chunk(chunk)
	assert_eq(
		before._terrain_chunks[chunk].texture.get_image().get_data(),
		after._terrain_chunks[chunk].texture.get_image().get_data()
	)
	assert_eq(
		before.get_node("DecorChunks").get_child(0).entries,
		after.get_node("DecorChunks").get_child(0).entries
	)


func test_v5_streamer_keeps_only_current_patch_layers_with_synthetic_textures() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.world_2d = World2D.new()
	add_child_autofree(viewport)
	var scene := preload("res://src/main.tscn").instantiate()
	scene.world_seed = 99
	var ground = scene.get_node("Ground")
	ground.organic_patch_textures = _fixture_config()
	viewport.add_child(scene)
	var player: Player = scene.get_node("World/Player")
	for step in range(1, 17):
		player.position = Vector2(step * 4 * WorldLayout.CHUNK_PX, 1024)
		for frame in 3:
			await get_tree().process_frame
			await get_tree().create_timer(0.0).timeout
		var active: int = scene.materialized_chunk_count()
		assert_eq(scene.missing_visible_chunks(), 0)
		assert_lte(active, 49)
		assert_eq(ground._patch_chunks.size(), active)
		assert_eq(ground.get_node("PatchChunks").get_child_count(), active)
		assert_eq(scene.layout.query_cache_size(), 0)
	var stats: Dictionary = scene.materialization_stats()
	assert_gt(int(stats.loaded), 150)
	assert_gt(int(stats.unloaded), 100)
	assert_eq(int(stats.mutations), 0)


func test_native_three_by_two_art_crosses_actual_chunk_seams_without_stretch() -> void:
	var layout := WorldLayout.new(29, WorldLayout.VERSION, false)
	var image := Image.create_empty(384, 256, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	var texture := ImageTexture.create_from_image(image)
	var config := OrganicPatches.valid_textures(
		{"meadow": [texture], "forest": [texture], "stone": [texture], "heath": [texture]}
	)
	var sizes := OrganicPatches.variant_sizes(config)
	var previous := {}
	var crossings := 0
	for x in range(-4, 5):
		var entries := OrganicPatches.entries_for_chunk(layout, Vector2i(x, -1), sizes)
		var fresh := {}
		for entry in entries:
			assert_almost_eq(entry.full_rect.size.x / entry.full_rect.size.y, 1.5, 0.0001)
			assert_lte(maxf(entry.full_rect.size.x, entry.full_rect.size.y), 160.001)
			if previous.has(entry.key):
				var other: Dictionary = previous[entry.key]
				assert_eq(other.full_rect, entry.full_rect)
				assert_almost_eq(other.rect.end.x, entry.rect.position.x, 0.0001)
				assert_almost_eq(other.uv.end.x, entry.uv.position.x, 0.0001)
				# Pixel-space source intervals join at the exact same art column.
				assert_almost_eq(other.uv.end.x * 384.0, entry.uv.position.x * 384.0, 0.001)
				assert_false(other.rect.intersects(entry.rect))
				crossings += 1
			fresh[entry.key] = entry
		previous = fresh
	assert_gt(crossings, 0)
