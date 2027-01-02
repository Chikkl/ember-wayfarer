extends GutTest

const PLAYER_SCENE := preload("res://src/player/player.tscn")


func test_four_textures_and_common_foot_anchor() -> void:
	var seen := {}
	for direction in [
		Player.Facing.DOWN, Player.Facing.UP, Player.Facing.LEFT, Player.Facing.RIGHT
	]:
		var texture := HeroArt.texture_for(direction)
		assert_eq(texture.get_size(), HeroArt.SIZE)
		seen[texture] = true
	assert_eq(seen.size(), 4)
	assert_almost_eq(
		HeroArt.rect().position + HeroArt.ANCHOR * HeroArt.SCALE, Vector2.ZERO, Vector2.ONE * 0.001
	)
	assert_almost_eq(HeroArt.SCALE * 192, 44.0, 0.001)


func test_opt_in_extends_cover_geometry_without_changing_rest_or_collision() -> void:
	var hero: Player = PLAYER_SCENE.instantiate()
	add_child_autofree(hero)
	hero.set_physics_process(false)
	var body: CollisionShape2D = hero.get_node("Feet")
	var shape := body.shape
	var old_head := hero.visual_head()
	var old_body := hero.visual_body()
	assert_false(hero.static_world_art)
	hero.static_world_art = true
	assert_lt(hero.visual_head().y, old_head.y)
	assert_gt(hero.visual_body().size.y, old_body.size.y)
	hero.is_resting = true
	assert_true(hero.is_resting)
	assert_eq(body.shape, shape)
	assert_eq(hero.visual_head(), HeroArt.HEAD)
	assert_eq(hero.facing_for(Vector2.LEFT, hero.facing), Player.Facing.LEFT)
	hero.static_world_art = false
	assert_eq(hero.visual_head(), Vector2(0, -20))


func test_v5_overload_preserves_art_and_slowdown_without_legacy_bundle() -> void:
	var hero: Player = PLAYER_SCENE.instantiate()
	hero.static_world_art = true
	add_child_autofree(hero)
	await wait_physics_frames(2)
	assert_false(hero.has_visible_bundle())
	assert_eq(hero.art_texture(), HeroArt.POSES[Player.Facing.DOWN])
	assert_eq(hero.inventory.carried_weight(), 0.0)
	hero.inventory.add("log", 5)
	assert_eq(hero.inventory.carried_weight(), 50.0)
	assert_eq(hero.inventory.speed_mult(), 1.0)
	assert_false(hero.has_visible_bundle())
	hero.inventory.add("stick")
	assert_eq(hero.inventory.carried_weight(), 51.0)
	assert_lt(hero.inventory.speed_mult(), 1.0)
	assert_false(hero.has_visible_bundle(), "V5 must not draw a placeholder over the sprite")
	assert_eq(hero.art_texture(), HeroArt.POSES[Player.Facing.DOWN])
	assert_eq(hero.visual_body(), HeroArt.BODY)
	hero.inventory.add("stick", 24)
	assert_eq(hero.inventory.carried_weight(), 75.0)
	assert_eq(hero.inventory.carry_amount("stick"), 0)
	assert_almost_eq(hero.inventory.speed_mult(), 0.5, 0.001)
	assert_false(hero.has_visible_bundle())
	assert_eq(InventoryBar.load_geometry(75, 50, 75).state, 2)
	Input.action_press("move_right")
	await wait_physics_frames(12)
	Input.action_release("move_right")
	assert_eq(hero.facing, Player.Facing.RIGHT)
	assert_has(HeroArt.WALK_RIGHT, hero.art_texture())
	assert_almost_eq(hero.velocity.x, 64.0, 0.01)
	assert_false(hero.has_visible_bundle())
	await wait_physics_frames(2)
	# Historical placeholder profiles still have their own distinct overloaded pose.
	hero.static_world_art = false
	assert_true(hero.has_visible_bundle())
	assert_eq(hero.visual_body(), Rect2(-8, -23, 16, 19))
	hero.is_resting = true
	assert_false(hero.has_visible_bundle())
