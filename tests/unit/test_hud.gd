extends GutTest

const MAIN := preload("res://src/main.tscn")

var hud: Hud


func before_each() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.world_2d = World2D.new()
	add_child_autofree(viewport)
	var scene := MAIN.instantiate()
	scene.world_seed = WorldLayout.LEGACY_SEED
	scene.world_version = WorldLayout.LEGACY_VERSION
	viewport.add_child(scene)
	hud = scene.get_node("Hud")


func after_each() -> void:
	for action in ["help", "ui_cancel", "move_up", "rest", "interact", "ui_page_down"]:
		Input.action_release(action)
	await wait_physics_frames(2)
	await wait_process_frames(2)


func test_help_is_discoverable_and_toggles() -> void:
	assert_true(InputMap.has_action("help"))
	var key := InputMap.action_get_events("help")[0] as InputEventKey
	assert_eq(key.keycode, KEY_F1)
	assert_false(hud.get_node("Help").visible)
	hud.get_node("HelpButton").pressed.emit()
	assert_true(hud.get_node("Help").visible)
	hud.toggle_help()
	assert_false(hud.get_node("Help").visible)


func test_help_closes_other_menus_and_build_mode() -> void:
	hud.tree_screen().show()
	hud.craft_menu().show()
	hud.build_mode.start_dismantle()
	hud.toggle_help()
	assert_false(hud.tree_screen().visible)
	assert_false(hud.craft_menu().visible)
	assert_false(hud.build_mode.active)
	assert_true(hud.get_node("Help").visible)


func test_capture_hides_help_but_keeps_meter() -> void:
	hud.toggle_help()
	hud.hide_text()
	assert_false(hud.get_node("Help").visible)
	assert_false(hud.get_node("HelpButton").visible)
	assert_true(hud.get_node("Stamina").visible)
	assert_eq(hud.get_node("Stamina").stamina, hud.player.stamina)
	assert_null(hud.player.get_node_or_null("StaminaRing"))


func test_help_action_and_escape() -> void:
	Input.action_press("help")
	hud._physics_process(0.0)
	Input.action_release("help")
	assert_true(hud.get_node("Help").visible)
	Input.action_press("ui_cancel")
	hud._physics_process(0.0)
	Input.action_release("ui_cancel")
	assert_false(hud.get_node("Help").visible)


func test_meter_and_help_button_fit_the_viewport() -> void:
	await wait_process_frames(2)
	var screen := hud.get_viewport().get_visible_rect()
	var meter: Control = hud.get_node("Stamina")
	var button: Control = hud.get_node("HelpButton")
	assert_true(
		screen.encloses(meter.get_global_rect()), str(screen, " meter ", meter.get_global_rect())
	)
	assert_true(
		screen.encloses(button.get_global_rect()), str(screen, " button ", button.get_global_rect())
	)
	hud.toggle_help()
	await wait_process_frames(2)
	var help: Control = hud.get_node("Help")
	assert_true(
		screen.encloses(help.get_global_rect()), str(screen, " help ", help.get_global_rect())
	)
	assert_false(
		help.get_global_rect().intersects(meter.get_global_rect()),
		str(help.get_global_rect(), " meter ", meter.get_global_rect())
	)


func test_help_scroll_and_footer_fit_at_multiple_sizes() -> void:
	var help: HelpScreen = hud.get_node("Help")
	var viewport := hud.get_viewport() as SubViewport
	for dimensions in [Vector2i(1280, 720), Vector2i(800, 600), Vector2i(400, 340)]:
		viewport.size = dimensions
		hud.toggle_help()
		await wait_process_frames(3)
		var screen := viewport.get_visible_rect()
		assert_true(
			screen.encloses(help.get_global_rect()), str(dimensions, help.get_global_rect())
		)
		assert_true(help.get_global_rect().encloses(help.footer.get_global_rect()))
		assert_gt(help.scroll.get_v_scroll_bar().max_value, help.scroll.size.y)
		assert_false(help.scroll.get_h_scroll_bar().visible)
		assert_eq(help.scroll.scroll_vertical, 0)
		Input.action_press("ui_page_down")
		await wait_physics_frames(2)
		Input.action_release("ui_page_down")
		assert_gt(help.scroll.scroll_vertical, 0)
		await wait_physics_frames(2)
		assert_true(help.get_global_rect().encloses(help.footer.get_global_rect()))
		hud.toggle_help()


func test_help_prevents_world_actions_while_open() -> void:
	hud.toggle_help()
	var player := hud.player
	var position_before := player.position
	var rest_before := player.is_resting
	Input.action_press("move_up")
	Input.action_press("rest")
	Input.action_press("interact")
	await wait_physics_frames(2)
	Input.action_release("move_up")
	Input.action_release("rest")
	Input.action_release("interact")
	await wait_physics_frames(2)
	assert_eq(player.position, position_before)
	assert_eq(player.is_resting, rest_before)
	assert_true(player.help_open)
	hud.toggle_help()
	assert_false(player.help_open)


func test_f1_opening_tick_blocks_interaction_rest_and_build_click() -> void:
	var player := hud.player
	var basket := Building.blueprint("basket", player.position + Vector2(0, 40))
	player.get_parent().add_child(basket)
	basket.complete()
	await wait_physics_frames(2)
	Input.action_press("help")
	Input.action_press("rest")
	Input.action_press("interact")
	watch_signals(player)
	watch_signals(hud.build_mode)
	hud.build_mode.start("basket")
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = Vector2(150, 150)
	hud.build_mode._unhandled_input(click)
	assert_signal_not_emitted(hud.build_mode, "placed")
	await wait_physics_frames(2)
	Input.action_release("help")
	Input.action_release("rest")
	Input.action_release("interact")
	assert_true(player.help_open)
	assert_false(player.is_resting)
	assert_signal_not_emitted(player, "basket_opened")
	assert_null(player.open_basket)
	assert_false(hud.build_mode.active)
