extends GutTest

const PLAYER_SCENE := preload("res://src/player/player.tscn")
const ACTIONS := ["move_down", "move_up", "move_left", "move_right"]
const DIRECTIONS := [Vector2.DOWN, Vector2.UP, Vector2.LEFT, Vector2.RIGHT]


func after_each() -> void:
	for action in ACTIONS:
		Input.action_release(action)


func test_four_direction_cycles_use_same_pivot_and_6fps() -> void:
	var seen := {}
	for direction in 4:
		for i in 4:
			var texture := HeroArt.texture_for(direction, (i + 0.1) / 6.0)
			assert_eq(texture, HeroArt.WALK_CYCLES[direction][i])
			assert_eq(texture.get_size(), HeroArt.SIZE)
			seen[texture] = true
		assert_eq(HeroArt.texture_for(direction), HeroArt.POSES[direction])
	assert_eq(seen.size(), 16)
	assert_eq(HeroArt.next_walk_time(-1, true, 0.05), 0.0)
	assert_eq(HeroArt.next_walk_time(0.5, false, 0.05), HeroArt.IDLE_TIME)
	assert_almost_eq(HeroArt.next_walk_time(0.6, true, 0.1), 0.7 - 4.0 / 6.0, 0.001)
	assert_almost_eq(
		HeroArt.rect().position + HeroArt.ANCHOR * HeroArt.SCALE, Vector2.ZERO, Vector2.ONE * 0.001
	)


func test_actual_all_direction_motion_changes_cycle_and_resets_phase() -> void:
	var hero: Player = PLAYER_SCENE.instantiate()
	hero.static_world_art = true
	add_child_autofree(hero)
	await wait_physics_frames(2)
	assert_eq(hero.art_texture(), HeroArt.POSES[0])
	var last := -1
	for direction in [0, 3, 1, 2]:
		if last >= 0:
			Input.action_release(ACTIONS[last])
		var start := hero.position
		Input.action_press(ACTIONS[direction])
		# Acceleration may preserve the old displacement briefly. New direction
		# must start idle or at frame 0, not inherit the previous phase.
		var first: Texture2D = null
		for i in 12:
			await wait_physics_frames(1)
			if hero.art_texture() in HeroArt.WALK_CYCLES[direction]:
				first = hero.art_texture()
				break
		assert_eq(first, HeroArt.WALK_CYCLES[direction][0])
		assert_eq(int(hero.facing), direction)
		await wait_physics_frames(12)
		assert_has(HeroArt.WALK_CYCLES[direction], hero.art_texture())
		assert_ne(hero.art_texture(), HeroArt.WALK_CYCLES[direction][0])
		assert_gt((hero.position - start).dot(DIRECTIONS[direction]), 0.0)
		if direction in [Player.Facing.LEFT, Player.Facing.RIGHT]:
			assert_eq(hero.visual_body(), HeroArt.WALK_SIDE_BODY)
		last = direction
	Input.action_release(ACTIONS[last])
	await wait_physics_frames(1)
	assert_eq(hero.art_texture(), HeroArt.POSES[last])
	assert_eq(hero.visual_body(), HeroArt.BODY)


func test_help_rest_idle_reset_walk() -> void:
	var hero: Player = PLAYER_SCENE.instantiate()
	hero.static_world_art = true
	add_child_autofree(hero)
	await wait_physics_frames(2)
	Input.action_press("move_down")
	await wait_physics_frames(12)
	assert_has(HeroArt.WALK_DOWN, hero.art_texture())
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


func test_all_direction_inputs_against_solid_walls_are_idle_without_displacement() -> void:
	var world := Node2D.new()
	add_child_autofree(world)
	var hero: Player = PLAYER_SCENE.instantiate()
	hero.static_world_art = true
	world.add_child(hero)
	for direction: Vector2 in DIRECTIONS:
		var wall := StaticBody2D.new()
		wall.position = direction * 48.0
		var collider := CollisionShape2D.new()
		var shape := RectangleShape2D.new()
		shape.size = Vector2(240, 16) if direction.x == 0.0 else Vector2(16, 240)
		collider.shape = shape
		wall.add_child(collider)
		world.add_child(wall)
	await wait_physics_frames(2)
	for direction in 4:
		hero.position = Vector2.ZERO
		hero.velocity = Vector2.ZERO
		await wait_physics_frames(2)
		Input.action_press(ACTIONS[direction])
		await wait_physics_frames(60)
		assert_almost_eq(hero.get_position_delta(), Vector2.ZERO, Vector2.ONE * 0.001)
		assert_eq(hero.art_texture(), HeroArt.POSES[direction])
		assert_gt(hero.position.dot(DIRECTIONS[direction]), 10.0)
		Input.action_release(ACTIONS[direction])


func test_legacy_actual_movement_never_advances_art_clock() -> void:
	var hero: Player = PLAYER_SCENE.instantiate()
	add_child_autofree(hero)
	Input.action_press("move_up")
	await wait_physics_frames(12)
	assert_lt(hero.position.y, 0.0)
	assert_eq(hero.art_texture(), HeroArt.POSES[Player.Facing.UP])


func test_left_corrected_passing_frames_preserve_cycle_and_game_scale() -> void:
	var hero: Player = PLAYER_SCENE.instantiate()
	hero.static_world_art = true
	add_child_autofree(hero)
	await wait_physics_frames(2)
	Input.action_press("move_left")
	var phases: Array[int] = []
	for frame in 55:
		await wait_physics_frames(1)
		var texture := hero.art_texture()
		var phase := HeroArt.WALK_LEFT.find(texture)
		if phase >= 0 and (phases.is_empty() or phases[-1] != phase):
			phases.append(phase)
			assert_eq(hero.visual_body(), HeroArt.WALK_SIDE_BODY)
			assert_eq(texture.get_size(), Vector2(256, 256))
			assert_almost_eq(
				HeroArt.rect().position + HeroArt.ANCHOR * HeroArt.SCALE,
				Vector2.ZERO,
				Vector2.ONE * 0.001
			)
		if phases.size() >= 5:
			break
	assert_eq(phases, [0, 1, 2, 3, 0])
	assert_lt(hero.position.x, 0.0)
