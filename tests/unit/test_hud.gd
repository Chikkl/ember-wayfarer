extends GutTest

const MAIN := preload("res://src/main.tscn")

var hud: Hud


func before_each() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	viewport.world_2d = World2D.new()
	add_child_autofree(viewport)
	var scene := MAIN.instantiate()
	viewport.add_child(scene)
	hud = scene.get_node("Hud")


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
