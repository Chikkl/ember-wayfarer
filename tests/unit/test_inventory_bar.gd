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
