extends GutTest

const PLAYER_SCENE := preload("res://src/player/player.tscn")


func after_each() -> void:
	Input.action_release("move_down")
	Input.action_release("move_right")


func test_four_down_frames_use_same_pivot_and_6fps() -> void:
	var seen := {}
	for i in 4:
		var texture := HeroArt.texture_for(Player.Facing.DOWN, (i + 0.1) / 6.0)
		assert_eq(texture, HeroArt.WALK_DOWN[i])
		assert_eq(texture.get_size(), HeroArt.SIZE)
		seen[texture] = true
	assert_eq(seen.size(), 4)
	assert_eq(HeroArt.texture_for(Player.Facing.UP, 0.2), HeroArt.POSES[1])
	assert_eq(HeroArt.texture_for(Player.Facing.DOWN), HeroArt.POSES[0])
	assert_eq(HeroArt.next_walk_time(-1, true, 0.05), 0.0)
	assert_eq(HeroArt.next_walk_time(0.5, false, 0.05), HeroArt.IDLE_TIME)
	assert_almost_eq(HeroArt.next_walk_time(0.6, true, 0.1), 0.7 - 4.0 / 6.0, 0.001)
	assert_almost_eq(
		HeroArt.rect().position + HeroArt.ANCHOR * HeroArt.SCALE, Vector2.ZERO, Vector2.ONE * 0.001
	)


func test_actual_down_movement_animates_but_idle_help_rest_and_right_do_not() -> void:
	var hero: Player = PLAYER_SCENE.instantiate()
	hero.static_world_art = true
	add_child_autofree(hero)
	await wait_physics_frames(2)
	assert_eq(hero.art_texture(), HeroArt.POSES[0])
	Input.action_press("move_down")
	await wait_physics_frames(5)
	assert_gt(hero.position.y, 0.0)
	assert_has(HeroArt.WALK_DOWN, hero.art_texture())
	await wait_physics_frames(12)
	assert_ne(hero.art_texture(), HeroArt.WALK_DOWN[0])
	hero.help_open = true
	await wait_physics_frames(2)
	assert_eq(hero.art_texture(), HeroArt.POSES[0])
	hero.help_open = false
	Input.action_release("move_down")
	hero.is_resting = true
	await wait_physics_frames(2)
	assert_true(hero.is_resting)
	assert_eq(hero.art_texture(), HeroArt.POSES[0])
	Input.action_press("move_down")
	await wait_physics_frames(2)
	assert_false(hero.is_resting)
	assert_eq(hero.art_texture(), HeroArt.WALK_DOWN[0])
	Input.action_release("move_down")
	Input.action_press("move_right")
	await wait_physics_frames(2)
	assert_eq(hero.art_texture(), HeroArt.POSES[Player.Facing.RIGHT])


func test_down_input_against_solid_wall_is_idle_without_displacement() -> void:
	var world := Node2D.new()
	add_child_autofree(world)
	var hero: Player = PLAYER_SCENE.instantiate()
	hero.static_world_art = true
	world.add_child(hero)
	var wall := StaticBody2D.new()
	wall.position = Vector2(0, 48)
	var collider := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = Vector2(240, 16)
	collider.shape = shape
	wall.add_child(collider)
	world.add_child(wall)
	await wait_physics_frames(2)
	Input.action_press("move_down")
	await wait_physics_frames(60)
	assert_almost_eq(hero.get_position_delta().y, 0.0, 0.001)
	assert_eq(hero.art_texture(), HeroArt.POSES[0])
	assert_gt(hero.position.y, 10.0)
