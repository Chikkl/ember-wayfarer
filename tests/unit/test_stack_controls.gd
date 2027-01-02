extends GutTest

const MAIN := preload("res://src/main.tscn")

var viewport: SubViewport
var scene: Node
var hud: Hud
var bar: InventoryBar
var player: Player


func before_each() -> void:
	viewport = SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.world_2d = World2D.new()
	add_child_autofree(viewport)
	scene = MAIN.instantiate()
	scene.world_seed = WorldLayout.LEGACY_SEED
	scene.world_version = WorldLayout.LEGACY_VERSION
	viewport.add_child(scene)
	hud = scene.get_node("Hud")
	player = hud.player
	bar = hud.inventory_bar()
	player.set_physics_process(false)
	# These input tests drive HUD physics explicitly. Do not let stale
	# just-pressed actions from another test toggle a new scene on a tick.
	hud.set_physics_process(false)
	hud.hide_text()
	player.inventory.add("stick", 5)
	await wait_physics_frames(2)
	await wait_process_frames(2)


func _click(
	at: Vector2, pressed: bool, button := MOUSE_BUTTON_LEFT, ctrl := false, shift := false
) -> void:
	var event := InputEventMouseButton.new()
	event.position = at
	event.global_position = at
	event.button_index = button
	event.pressed = pressed
	event.ctrl_pressed = ctrl
	event.shift_pressed = shift
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	viewport.push_input(event, true)


func _move(at: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = at
	event.global_position = at
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	viewport.push_input(event, true)


func _drag_start(ctrl := false) -> void:
	var point := bar.slot_center(0)
	_click(point, true, MOUSE_BUTTON_LEFT, ctrl)
	_move(point + Vector2(20, -20))


func _release(at: Vector2) -> void:
	_move(at)
	_click(at, false)


func _piles() -> Array:
	var result := []
	for pile in get_tree().get_nodes_in_group(GroundItem.GROUP):
		if pile.get_parent() == player.get_parent():
			result.append(pile)
	return result


func test_amount_helpers_round_up_and_clamp() -> void:
	assert_eq(SlotGrid.starting_amount(5, true), 3)
	assert_eq(SlotGrid.starting_amount(1, true), 1)
	assert_eq(SlotGrid.adjust_amount(1, -1, 5), 1)
	assert_eq(SlotGrid.adjust_amount(5, 1, 5), 5)
	assert_eq(SlotGrid.adjust_amount(1, 1, 1), 1)


func test_real_input_split_wheel_move_and_direct_full_drop() -> void:
	_drag_start(true)
	assert_eq(bar._selected, 3)
	var at := bar.slot_center(1)
	_move(at)
	_click(at, true, MOUSE_BUTTON_WHEEL_UP)
	assert_eq(bar._selected, 4)
	_release(at)
	assert_eq(player.inventory.slots[0].count, 1)
	assert_eq(player.inventory.slots[1].count, 4)
	_click(at, true, MOUSE_BUTTON_RIGHT, false, true)
	_click(at, false, MOUSE_BUTTON_RIGHT, false, true)
	assert_eq(player.inventory.count("stick"), 1)
	assert_eq(_piles().size(), 1)
	if _piles().size() == 1:
		assert_eq(_piles()[0].count, 4)


func test_release_in_gap_and_offscreen_never_drops() -> void:
	_drag_start()
	var gap := bar.get_global_transform() * (bar.slot_rect(0).end + Vector2(2, -10))
	_release(gap)
	assert_eq(player.inventory.count("stick"), 5)
	assert_eq(_piles().size(), 0)
	_drag_start()
	_release(Vector2(-10, -10))
	assert_eq(player.inventory.count("stick"), 5)
	assert_eq(_piles().size(), 0)


func test_release_over_hud_cancel_and_world_drop_exact() -> void:
	_drag_start()
	_release(hud.comfort_badge().center())
	assert_eq(player.inventory.count("stick"), 5)
	_drag_start()
	var escape := InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	viewport.push_input(escape, true)
	_release(Vector2(640, 350))
	assert_eq(player.inventory.count("stick"), 5)
	assert_eq(_piles().size(), 0)
	_drag_start(true)
	_release(Vector2(640, 350))
	assert_eq(player.inventory.count("stick"), 2)
	assert_eq(_piles().size(), 1)
	if _piles().size() == 1:
		assert_eq(_piles()[0].count, 3)


func test_focus_exit_modal_and_changed_source_cancel() -> void:
	_drag_start()
	bar.get_window().focus_exited.emit()
	_release(Vector2(640, 350))
	assert_eq(player.inventory.count("stick"), 5)
	_drag_start()
	hud.tree_screen().show()
	_release(Vector2(640, 350))
	hud.tree_screen().hide()
	assert_eq(player.inventory.count("stick"), 5)
	_drag_start()
	player.inventory.add("stick", 1)
	_release(Vector2(640, 350))
	assert_eq(player.inventory.count("stick"), 6)
	assert_eq(_piles().size(), 0)


func test_basket_switch_and_shift_priority() -> void:
	var basket := Building.blueprint("basket", Vector2(50, 50))
	player.get_parent().add_child(basket)
	basket.complete()
	player.open_basket = basket
	hud._open_basket(basket)
	_click(bar.slot_center(0), true, MOUSE_BUTTON_LEFT, true, true)
	_click(bar.slot_center(0), false)
	assert_eq(basket.storage.count("stick"), 5)
	var panel := hud.basket_panel()
	var point := panel.slot_center(0)
	_click(point, true)
	_move(point + Vector2(20, -20))
	assert_eq(panel._selected, 5)
	hud._close_basket()
	var second := Building.blueprint("basket", Vector2(100, 50))
	player.get_parent().add_child(second)
	second.complete()
	player.open_basket = second
	hud._open_basket(second)
	_release(Vector2(640, 350))
	assert_eq(basket.storage.count("stick"), 5)
	assert_eq(second.storage.count("stick"), 0)
	assert_eq(_piles().size(), 0)


func test_window_leave_and_unlike_slot_release_never_drops() -> void:
	player.inventory.add("stone", 2)
	_drag_start(true)
	_release(bar.slot_center(1))
	assert_eq(player.inventory.slots[0], {"item_id": "stick", "count": 5})
	assert_eq(player.inventory.slots[1], {"item_id": "stone", "count": 2})
	_drag_start()
	bar.get_window().mouse_exited.emit()
	_release(Vector2(640, 350))
	_drag_start()
	_move(Vector2(-10, -10))
	_release(Vector2(640, 350))
	assert_eq(player.inventory.count("stick"), 5)
	assert_eq(_piles().size(), 0)


func test_plain_right_click_and_full_drag_remain_compatible() -> void:
	_click(bar.slot_center(0), true, MOUSE_BUTTON_RIGHT)
	_click(bar.slot_center(0), false, MOUSE_BUTTON_RIGHT)
	assert_eq(player.inventory.count("stick"), 4)
	_drag_start()
	_release(bar.slot_center(1))
	assert_true(player.inventory.slots[0].is_empty())
	assert_eq(player.inventory.slots[1].count, 4)
	assert_eq(_piles().size(), 1)


func test_partial_cross_grid_drag_and_basket_full_drop_via_mouse() -> void:
	var basket := Building.blueprint("basket", Vector2(50, 50))
	player.get_parent().add_child(basket)
	basket.complete()
	player.open_basket = basket
	hud._open_basket(basket)
	var panel := hud.basket_panel()
	var target := panel.slot_center(0)
	_drag_start(true)
	_move(target)
	_click(target, true, MOUSE_BUTTON_WHEEL_UP)
	_release(target)
	assert_eq(player.inventory.count("stick"), 1)
	assert_eq(basket.storage.count("stick"), 4)
	_click(target, true, MOUSE_BUTTON_RIGHT, false, true)
	_click(target, false, MOUSE_BUTTON_RIGHT, false, true)
	assert_eq(basket.storage.count("stick"), 0)
	assert_eq(_piles().size(), 1)
	if _piles().size() == 1:
		assert_eq(_piles()[0].count, 4)


func test_preview_stays_inside_viewport_at_every_edge() -> void:
	var screen := Rect2(0, 0, 1280, 720)
	for cursor in [
		Vector2(0, 0), Vector2(1279, 0), Vector2(0, 719), Vector2(1279, 719), Vector2(640, 719)
	]:
		var origin := SlotGrid.preview_position(cursor, screen)
		assert_true(screen.encloses(Rect2(origin, SlotGrid.PREVIEW_SIZE)))
	assert_eq(SlotGrid.preview_position(Vector2(640, 350), screen), Vector2(650, 354))


func test_preview_geometry_follows_pointer_at_bottom_right() -> void:
	_drag_start(true)
	var cursor := Vector2(1279, 719)
	_move(cursor)
	assert_not_null(bar._preview)
	if bar._preview != null:
		var bounds := Rect2(bar._preview.global_position, SlotGrid.PREVIEW_SIZE)
		assert_true(viewport.get_visible_rect().encloses(bounds))
	bar.cancel_drag()


func test_f1_cancels_drag_before_hud_physics_and_help_blocks_slots() -> void:
	_drag_start(true)
	assert_true(bar.is_dragging())
	var f1 := InputEventKey.new()
	f1.keycode = KEY_F1
	f1.pressed = true
	viewport.push_input(f1, true)
	assert_false(bar.is_dragging(), "Cancellation is immediate")
	f1.pressed = false
	viewport.push_input(f1, true)
	_release(Vector2(640, 350))
	assert_eq(player.inventory.count("stick"), 5)
	assert_eq(_piles().size(), 0)
	hud.toggle_help()
	assert_true(hud.get_node("Help").visible)
	_drag_start()
	assert_false(bar.is_dragging(), "Help gates even clicks outside its panel")
	_release(Vector2(640, 350))
	hud.toggle_help()
	assert_eq(player.inventory.count("stick"), 5)
	assert_eq(_piles().size(), 0)


func test_help_button_and_direct_help_visibility_cancel_active_drag() -> void:
	_drag_start()
	hud.get_node("HelpButton").pressed.emit()
	assert_false(bar.is_dragging())
	_release(Vector2(640, 350))
	hud.toggle_help()
	_drag_start()
	hud.get_node("Help").show()
	assert_false(bar.is_dragging())
	_release(Vector2(640, 350))
	hud.get_node("Help").hide()
	assert_eq(player.inventory.count("stick"), 5)
	assert_eq(_piles().size(), 0)


func test_meter_and_comfort_hover_suppressed_during_drag_and_meter_blocks_release() -> void:
	var meter: StaminaMeter = hud.get_node("Stamina")
	var badge := hud.comfort_badge()
	assert_eq(meter.tooltip_text, StaminaMeter.TOOLTIP)
	_drag_start()
	assert_eq(meter.tooltip_text, "")
	assert_true(badge._drag_active)
	badge.mouse_entered.emit()
	assert_false(badge._hovered)
	_release(meter.get_global_rect().get_center())
	assert_eq(player.inventory.count("stick"), 5)
	assert_eq(_piles().size(), 0)
	assert_eq(meter.tooltip_text, StaminaMeter.TOOLTIP)
	assert_false(badge._drag_active)
	badge.mouse_entered.emit()
	assert_true(badge._hovered)


func test_hotbar_backpack_ui_drag_preserves_absolute_slots_and_items() -> void:
	hud.toggle_inventory()
	assert_true(bar.expanded)
	_drag_start(true)
	var at := bar.slot_center(8)
	_move(at)
	_click(at, true, MOUSE_BUTTON_WHEEL_UP)
	_release(at)
	assert_eq(player.inventory.slots[0].count, 1)
	assert_eq(player.inventory.slots[8].count, 4)
	hud.toggle_inventory()
	assert_false(bar.expanded)
	assert_eq(bar.slot_rect(8), Rect2())
	assert_eq(player.inventory.count("stick"), 5)
	hud.toggle_inventory()
	var backpack := bar.slot_center(8)
	_click(backpack, true)
	_move(backpack + Vector2(20, -20))
	_release(bar.slot_center(0))
	assert_true(player.inventory.slots[8].is_empty())
	assert_eq(player.inventory.slots[0].count, 5)
	assert_eq(_piles().size(), 0)


func test_inventory_key_cancels_drag_before_physics_and_collapses() -> void:
	hud.toggle_inventory()
	_drag_start()
	var key := InputEventKey.new()
	key.physical_keycode = KEY_I
	key.keycode = KEY_I
	key.pressed = true
	viewport.push_input(key, true)
	assert_false(bar.is_dragging())
	key.pressed = false
	viewport.push_input(key, true)
	_release(Vector2(640, 350))
	Input.action_press("inventory")
	hud._physics_process(0.0)
	Input.action_release("inventory")
	assert_false(bar.expanded)
	assert_eq(player.inventory.count("stick"), 5)
	assert_eq(_piles().size(), 0)


func test_basket_expands_and_restores_prior_state_or_i_closes_both() -> void:
	var basket := Building.blueprint("basket", Vector2(50, 50))
	player.get_parent().add_child(basket)
	basket.complete()
	assert_false(bar.expanded)
	player._open_basket(basket)
	assert_true(bar.expanded)
	assert_true(hud.basket_panel().visible)
	assert_lt(hud.basket_panel().get_global_rect().end.y, bar.get_global_rect().position.y)
	player.close_basket()
	assert_false(bar.expanded)
	hud.toggle_inventory()
	player._open_basket(basket)
	var old_position := player.position
	player.position = Vector2(300, 300)
	player._keep_basket_open()
	assert_null(player.open_basket)
	assert_true(bar.expanded, "Walking away restores an already-open backpack")
	player.position = old_position
	player._open_basket(basket)
	hud.toggle_inventory()
	assert_false(bar.expanded)
	assert_null(player.open_basket)
	assert_false(hud.basket_panel().visible)


func test_help_escape_and_other_screens_close_backpack_and_basket() -> void:
	var basket := Building.blueprint("basket", Vector2(50, 50))
	player.get_parent().add_child(basket)
	basket.complete()
	for action in ["help", "ui_cancel", "tree", "craft", "build"]:
		if not bar.expanded:
			hud.toggle_inventory()
		player._open_basket(basket)
		assert_true(bar.expanded)
		Input.action_press(action)
		hud._physics_process(0.0)
		Input.action_release(action)
		assert_false(bar.expanded, action)
		assert_null(player.open_basket, action)
		assert_false(hud.basket_panel().visible, action)


func test_polished_v5_style_preserves_real_split_transfer_basket_cancel_and_drop() -> void:
	hud.set_polished_bars(true)
	viewport.size = Vector2i(880, 495)
	await wait_process_frames(3)
	assert_true(bar.polished)
	assert_true(hud.basket_panel().polished)
	var basket := Building.blueprint("basket", Vector2(50, 50))
	player.get_parent().add_child(basket)
	basket.complete()
	player.open_basket = basket
	hud._open_basket(basket)
	await wait_process_frames(2)
	assert_true(bar.expanded)
	var panel := hud.basket_panel()
	assert_false(bar.get_global_rect().intersects(panel.get_global_rect()))
	assert_false(hud.get_node("Stamina").get_global_rect().intersects(bar.get_global_rect()))
	_drag_start(true)
	assert_true(bar.is_dragging())
	assert_true(bar._preview.polished)
	var at := panel.slot_center(0)
	_move(at)
	_click(at, true, MOUSE_BUTTON_WHEEL_UP)
	_release(at)
	assert_eq(player.inventory.count("stick"), 1)
	assert_eq(basket.storage.count("stick"), 4)
	_drag_start()
	hud.toggle_help()
	assert_false(bar.is_dragging())
	_release(Vector2(440, 220))
	assert_eq(player.inventory.count("stick"), 1)
	assert_eq(_piles().size(), 0)
	hud.toggle_help()
	player.open_basket = basket
	hud._open_basket(basket)
	var target := panel.slot_center(0)
	_click(target, true, MOUSE_BUTTON_RIGHT, false, true)
	_click(target, false, MOUSE_BUTTON_RIGHT, false, true)
	assert_eq(basket.storage.count("stick"), 0)
	assert_eq(_piles().size(), 1)
	assert_eq(_piles()[0].count, 4)
