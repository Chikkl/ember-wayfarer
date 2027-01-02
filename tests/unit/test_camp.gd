extends GutTest
## Local comfort, with real radii from data/comfort_items.csv.


func _place(item_id: String, point: Vector2) -> ComfortItem:
	var item := ComfortItem.new()
	item.item_id = item_id
	item.position = point
	add_child_autofree(item)
	return item


func test_comfort_changes_across_each_items_radius() -> void:
	_place("campfire", Vector2.ZERO)
	_place("bedroll", Vector2(4, 0) * Units.TILE_PX)
	assert_eq(Camp.comfort_at(get_tree(), Vector2.ZERO), 2)
	assert_eq(Camp.comfort_at(get_tree(), Vector2(4, 0) * Units.TILE_PX), 4)
	assert_eq(Camp.comfort_at(get_tree(), Vector2(6.5, 0) * Units.TILE_PX), 2)
	assert_eq(Camp.comfort_at(get_tree(), Vector2(10, 0) * Units.TILE_PX), 0)


func test_item_on_exact_radius_boundary_counts() -> void:
	var fire := _place("campfire", Vector2.ZERO)
	assert_eq(Camp.comfort_at(get_tree(), Vector2(fire.radius_px(), 0)), 2)
	assert_eq(Camp.comfort_at(get_tree(), Vector2(fire.radius_px() + 1, 0)), 0)


func test_a_comfort_item_works_without_a_campfire() -> void:
	var pos := Vector2(500, 300)
	_place("bedroll", pos)
	assert_eq(Camp.comfort_at(get_tree(), pos), 2)
	assert_eq(Camp.comfort_at(get_tree(), Vector2.ZERO), 0)


func test_best_covered_item_per_group() -> void:
	_place("campfire", Vector2.ZERO)
	_place("lean_to", Vector2.ZERO)
	_place("hut", Vector2(6, 0) * Units.TILE_PX)
	assert_eq(Camp.comfort_at(get_tree(), Vector2.ZERO), 4, "Only the lean-to reaches here")
	var overlap := Vector2(2, 0) * Units.TILE_PX
	assert_eq(Camp.comfort_at(get_tree(), overlap), 6, "Hut replaces the lean-to")
	assert_eq(Camp.best_by_group_at(get_tree(), overlap), {"fire": "campfire", "shelter": "hut"})


func test_removing_an_item_removes_its_comfort_immediately() -> void:
	var item := _place("bedroll", Vector2.ZERO)
	assert_eq(Camp.comfort_at(get_tree(), Vector2.ZERO), 2)
	item.queue_free()
	assert_eq(Camp.comfort_at(get_tree(), Vector2.ZERO), 0)
	await wait_process_frames(1)


func test_rest_in_overlap_is_faster_than_at_fire_and_in_forest() -> void:
	_place("campfire", Vector2.ZERO)
	_place("log_seat", Vector2(3, 0) * Units.TILE_PX)
	var params := GameData.params("comfort")
	var forest := CampComfort.rest_rate(Camp.comfort_at(get_tree(), Vector2(500, 0)), params)
	var fire := CampComfort.rest_rate(Camp.comfort_at(get_tree(), Vector2(-100, 0)), params)
	var both := CampComfort.rest_rate(Camp.comfort_at(get_tree(), Vector2(96, 0)), params)
	assert_gt(fire, forest)
	assert_gt(both, fire)
