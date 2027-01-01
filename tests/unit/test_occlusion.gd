extends GutTest

const PLAYER_SCENE := preload("res://src/player/player.tscn")
const NODE_SCENE := preload("res://src/world/resource_node.tscn")

var world: Node2D
var hero: Player


func before_each() -> void:
	world = Node2D.new()
	world.y_sort_enabled = true
	add_child_autofree(world)
	hero = PLAYER_SCENE.instantiate()
	world.add_child(hero)
	hero.set_physics_process(false)


func _tree(at: Vector2) -> ResourceNode:
	var tree: ResourceNode = NODE_SCENE.instantiate()
	tree.position = at
	world.add_child(tree)
	return tree


func _building(id: String, at: Vector2, completed: bool) -> Building:
	var building := Building.blueprint(id, at)
	world.add_child(building)
	if completed:
		building.complete()
	return building


func test_circle_rect_excludes_corner_near_miss() -> void:
	var rect := Rect2(-8, -8, 16, 16)
	assert_false(Occlusion.circle_rect(Vector2(12, 12), 5, rect))
	assert_true(Occlusion.circle_rect(Vector2(12, 12), 6, rect))


func test_crown_fades_only_when_overlapping_hero_behind() -> void:
	var tree := _tree(Vector2.ZERO)
	hero.position = Vector2(0, -20)
	tree._physics_process(1.0)
	assert_eq(tree.crown_alpha(), Occlusion.FADED_ALPHA)
	hero.position = Vector2(0, 20)
	tree._physics_process(1.0)
	assert_eq(tree.crown_alpha(), 1.0)
	hero.position = Vector2(50, -20)
	tree._physics_process(1.0)
	assert_eq(tree.crown_alpha(), 1.0)
	hero.position = Vector2(0, -100)
	tree._physics_process(1.0)
	assert_eq(tree.crown_alpha(), 1.0)


func test_fade_is_progressive_and_multiple_covers_act_independently() -> void:
	var left := _tree(Vector2(-4, 0))
	var right := _tree(Vector2(4, 0))
	hero.position = Vector2(0, -20)
	left._physics_process(0.01)
	assert_gt(left.crown_alpha(), Occlusion.FADED_ALPHA)
	assert_lt(left.crown_alpha(), 1.0)
	left._physics_process(1.0)
	right._physics_process(1.0)
	assert_eq(left.crown_alpha(), Occlusion.FADED_ALPHA)
	assert_eq(right.crown_alpha(), Occlusion.FADED_ALPHA)
	hero.position = Vector2(100, -20)
	left._physics_process(0.01)
	assert_lt(left.crown_alpha(), 1.0)
	left._physics_process(1.0)
	assert_eq(left.crown_alpha(), 1.0)


func test_felled_tree_resets_fade() -> void:
	var tree := _tree(Vector2.ZERO)
	hero.position = Vector2(0, -20)
	tree._physics_process(1.0)
	assert_eq(tree.crown_alpha(), Occlusion.FADED_ALPHA)
	for i in 6:
		tree.hit()
	assert_eq(tree.node_id, "stump")
	assert_eq(tree.crown_alpha(), 1.0)
	assert_false(tree.is_physics_processing())


func test_roof_fades_but_blueprints_and_other_buildings_do_not() -> void:
	hero.position = Vector2(0, -50)
	var shelter := _building("lean_to", Vector2.ZERO, true)
	var blueprint := _building("hut", Vector2.ZERO, false)
	var basket := _building("basket", Vector2.ZERO, true)
	shelter._physics_process(1.0)
	blueprint._physics_process(1.0)
	basket._physics_process(1.0)
	assert_eq(shelter.roof_alpha(), Occlusion.FADED_ALPHA)
	assert_eq(blueprint.roof_alpha(), 1.0)
	assert_eq(basket.roof_alpha(), 1.0)
	hero.position = Vector2(80, -50)
	shelter._physics_process(1.0)
	assert_eq(shelter.roof_alpha(), 1.0)


func test_hut_upper_polygon_excludes_empty_corner_and_base() -> void:
	var hut := _building("hut", Vector2.ZERO, true)
	hero.position = Vector2(0, -75)
	hut._physics_process(1.0)
	assert_eq(hut.roof_alpha(), Occlusion.FADED_ALPHA)
	hero.position = Vector2(44, -80)
	hut._physics_process(1.0)
	assert_eq(hut.roof_alpha(), 1.0)
	hero.position = Vector2(0, 0)
	hut._physics_process(1.0)
	assert_eq(hut.roof_alpha(), 1.0)


func test_v4_world_art_preserves_crown_fade_and_tree_state() -> void:
	var tree := _tree(Vector2.ZERO)
	tree.world_art = true
	hero.position = Vector2(0, -20)
	tree._physics_process(1.0)
	assert_eq(tree.crown_alpha(), Occlusion.FADED_ALPHA)
	hero.position = Vector2(0, 20)
	tree._physics_process(1.0)
	assert_eq(tree.crown_alpha(), 1.0)
	for i in 6:
		tree.hit()
	assert_eq(tree.node_id, "stump")
	assert_eq(tree.crown_alpha(), 1.0)
	assert_false(tree.is_physics_processing())
