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
