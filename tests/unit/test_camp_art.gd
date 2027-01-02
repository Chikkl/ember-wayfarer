extends GutTest

const FIRE_SCENE := preload("res://src/camp/campfire.tscn")
const PLAYER_SCENE := preload("res://src/player/player.tscn")


func test_textures_match_visible_sizes_and_anchors() -> void:
	var visible_source := {
		"campfire_base": Vector2(112, 72),
		"campfire_flame": Vector2(75, 96),
		"log_seat": Vector2(112, 51),
		"bedroll": Vector2(112, 39)
	}
	var world_sizes := {
		"campfire_base": Vector2(31, 17),
		"campfire_flame": Vector2(17, 22),
		"log_seat": Vector2(28, 13),
		"bedroll": Vector2(58, 26)
	}
	for id: String in visible_source:
		assert_eq(CampArt.TEXTURES[id].get_size(), Vector2(128, 128))
		var rect := CampArt.rect(id)
		var scale := rect.size / 128.0
		assert_almost_eq(visible_source[id] * scale, world_sizes[id], Vector2.ONE * 0.001)
		assert_almost_eq(
			rect.position + CampArt.ANCHORS[id] * scale, CampArt.OFFSETS[id], Vector2.ONE * 0.001
		)


func test_flame_flicker_has_fixed_foot_and_bounded_height() -> void:
	for time in [0.0, 0.1, 0.2, 0.3, 10.0, 10.1]:
		var mult := CampArt.flame_height_mult(time)
		assert_between(mult, 0.9, 1.1)
		var rect := CampArt.rect("campfire_flame", mult)
		assert_almost_eq(
			rect.position + Vector2(64, 112) * rect.size / 128.0,
			Vector2(0, -4),
			Vector2.ONE * 0.001
		)


func test_art_profile_preserves_fire_and_building_gameplay() -> void:
	var world := Node2D.new()
	add_child_autofree(world)
	var player: Player = PLAYER_SCENE.instantiate()
	player.static_world_art = true
	world.add_child(player)
	player.set_physics_process(false)
	var fire: Campfire = FIRE_SCENE.instantiate()
	fire.position = Vector2(300, 0)
	world.add_child(fire)
	assert_false(fire.static_world_art)
	var radius := fire.radius_px()
	fire.static_world_art = true
	assert_eq(fire.radius_px(), radius)
	assert_eq(fire.get_node("Body/Shape").shape.radius, 12.0)
	assert_eq(Camp.comfort_at(get_tree(), fire.position), 2)
	var seat := Building.blueprint("log_seat", Vector2(700, 0))
	world.add_child(seat)
	var bed := Building.blueprint("bedroll", Vector2(1000, 0))
	world.add_child(bed)
	assert_eq(seat.footprint(), Rect2(684, -32, 32, 32))
	assert_eq(bed.footprint(), Rect2(968, -32, 64, 32))
	assert_eq(Camp.comfort_at(get_tree(), seat.position), 0)
	assert_eq(Camp.comfort_at(get_tree(), bed.position), 0)
	seat.complete()
	bed.complete()
	await wait_physics_frames(2)
	assert_eq(Camp.comfort_at(get_tree(), seat.position), 1)
	assert_eq(Camp.comfort_at(get_tree(), bed.position), 2)
	var query := PhysicsPointQueryParameters2D.new()
	query.position = seat.position + Vector2(0, -16)
	assert_true(world.get_world_2d().direct_space_state.intersect_point(query).is_empty())
	query.position = bed.position + Vector2(0, -16)
	assert_false(world.get_world_2d().direct_space_state.intersect_point(query).is_empty())
