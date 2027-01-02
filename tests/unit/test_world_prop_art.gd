extends GutTest

const PLAYER_SCENE := preload("res://src/player/player.tscn")
const RESOURCE_SCENE := preload("res://src/world/resource_node.tscn")


func test_world_art_is_separate_from_ui_and_preserves_anchors() -> void:
	for id in ["stick", "stone", "basket"]:
		var art := WorldPropArt.texture_for(id)
		assert_not_null(art)
		assert_eq(art.get_size(), Vector2(128, 128))
		var at := Vector2(-123, 456)
		var rect := WorldPropArt.rect(id, at)
		var scale := rect.size.x / 128.0
		assert_almost_eq(
			rect.position + Vector2(64, WorldPropArt.ANCHOR_Y[id]) * scale, at, Vector2.ONE * 0.001
		)
		assert_almost_eq(scale * WorldPropArt.ALPHA_WIDTH[id], WorldPropArt.WIDTH[id], 0.001)
		assert_eq(rect.size.x, rect.size.y)
		assert_ne(art, ItemIcon.texture_for(id))
	assert_null(WorldPropArt.texture_for("leaves"))


func test_v5_props_do_not_change_harvest_loot_or_basket_storage() -> void:
	var world := Node2D.new()
	add_child_autofree(world)
	var player: Player = PLAYER_SCENE.instantiate()
	player.static_world_art = true
	world.add_child(player)
	player.set_physics_process(false)
	var node: ResourceNode = RESOURCE_SCENE.instantiate()
	node.node_id = "ground_stone"
	node.position = Vector2(20, 0)
	world.add_child(node)
	assert_true(node.static_world_art)
	await wait_physics_frames(2)
	assert_true(node.get_node("Base").disabled)
	node.hit()
	assert_eq(player.inventory.count("stone"), 1)
	assert_false(node.visible)
	var pile := GroundItem.new()
	pile.item_id = "stick"
	pile.count = 2
	pile.land_at = Vector2(0, 0)
	world.add_child(pile)
	simulate(pile, 30, 0.05, true)
	assert_eq(player.inventory.count("stick"), 2)
	var basket := Building.blueprint("basket", Vector2(100, 100))
	world.add_child(basket)
	assert_eq(basket.footprint(), Rect2(84, 68, 32, 32))
	assert_true(basket.is_blueprint)
	basket.complete()
	assert_not_null(basket.storage)
	basket.storage.add("stone", 1)
	assert_eq(basket.storage.count("stone"), 1)
	assert_false(basket.can_dismantle())
