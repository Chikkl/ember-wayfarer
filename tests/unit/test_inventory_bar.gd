extends GutTest
## Clicks on the inventory bar find the slot under the mouse.

var bar: InventoryBar


func before_each() -> void:
	bar = InventoryBar.new()
	add_child_autofree(bar)
	bar.setup(Inventory.new(GameData.params("gathering"), GameData.table("items")))


func test_slot_at_finds_every_slot() -> void:
	bar.set_expanded(true)
	var found := []
	for i in bar.inventory.slots.size():
		found.append(bar.slot_at(bar.slot_rect(i).get_center()))
	assert_eq(found, range(bar.inventory.slots.size()))


func test_slot_at_misses_the_load_bar_and_gaps() -> void:
	assert_eq(bar.slot_at(Vector2(5, 5)), -1, "The load bar is above the slots")
	var gap := bar.slot_rect(0).end + Vector2(SlotGrid.GAP_PX / 2.0, 0)
	assert_eq(bar.slot_at(Vector2(gap.x, bar.slot_rect(0).get_center().y)), -1)


func test_hotbar_slots_keep_screen_positions_and_hidden_indices_are_not_targets() -> void:
	var position_0 := bar.slot_center(0)
	var position_7 := bar.slot_center(7)
	assert_eq(bar.visible_slot_indices(), range(8))
	assert_eq(bar.slot_rect(8), Rect2())
	assert_eq(bar.slot_at(Vector2.ZERO), -1)
	bar.set_expanded(true)
	assert_eq(bar.visible_slot_indices(), range(8, 16) + range(8))
	assert_eq(bar.slot_center(0), position_0)
	assert_eq(bar.slot_center(7), position_7)
	assert_eq(bar.slot_at(bar.slot_rect(8).get_center()), 8)
	assert_lt(bar.slot_center(8).y, position_0.y)
	bar.set_expanded(false)
	assert_eq(bar.slot_center(7), position_7)
	assert_eq(bar.slot_rect(15), Rect2())


func test_polished_load_geometry_exact_limit_overflow_and_cap() -> void:
	for weight in [0.0, 36.0, 50.0, 51.0, 62.0, 75.0]:
		var data := InventoryBar.load_geometry(weight, 50, 75)
		var fill: float = 318.0 * float(weight) / 75.0
		assert_almost_eq(data.fill, fill, 0.001)
		assert_almost_eq(data.limit, 212.0, 0.001)
		assert_almost_eq(data.normal, minf(fill, 212.0), 0.001)
		assert_almost_eq(data.overflow, maxf(0, fill - 212.0), 0.001)
		assert_eq(data.state, 2 if weight >= 75 else (1 if weight > 50 else 0))
	var clamped := InventoryBar.load_geometry(100, 50, 75)
	assert_eq(clamped.fill, 318.0)
	assert_eq(clamped.state, 2)
	assert_eq(InventoryBar.load_geometry(-1, 50, 75).fill, 0.0)
	assert_eq(InventoryBar.load_geometry(30, 50, 0).fill, 0.0)
	assert_eq(InventoryBar.load_geometry(INF, 50, 75).fill, 0.0)
	assert_eq(InventoryBar.load_geometry(20, INF, 75).fill, 0.0)
	assert_eq(InventoryBar.load_geometry(20, 50, -1).fill, 0.0)


func test_polished_hidden_slots_still_contribute_to_load_and_geometry_is_exact() -> void:
	bar.polished = true
	bar.inventory.slots[0] = {"item_id": "stick", "count": 6}
	bar.inventory.slots[8] = {"item_id": "log", "count": 3}
	assert_eq(bar.inventory.carried_weight(), 36.0)
	assert_eq(bar.inventory.carry_limit(), 50.0)
	assert_eq(bar.inventory.carry_cap(), 75.0)
	assert_eq(bar.size.x, 348.0)
	var quick_centers := []
	for i in 8:
		quick_centers.append(bar.slot_center(i))
	assert_eq(bar.visible_slot_indices(), range(8))
	assert_eq(bar.slot_rect(8), Rect2())
	assert_eq(bar.slot_at(InventoryBar.POLISHED_TRACK.get_center()), -1)
	bar.set_expanded(true)
	assert_eq(bar.visible_slot_indices(), range(8, 16) + range(8))
	for i in 8:
		assert_eq(bar.slot_center(i), quick_centers[i])
		assert_eq(bar.slot_center(i + 8), quick_centers[i] - Vector2(0, 44))
		assert_eq(bar.slot_at(bar.slot_rect(i).get_center()), i)
		assert_eq(bar.slot_at(bar.slot_rect(i + 8).get_center()), i + 8)
	assert_eq(bar.inventory.carried_weight(), 36.0)
	bar.set_expanded(false)
	assert_eq(bar.inventory.carried_weight(), 36.0)
