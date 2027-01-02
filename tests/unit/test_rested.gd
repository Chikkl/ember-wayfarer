extends GutTest

const MAIN := preload("res://src/main.tscn")
const EPS := 0.0001


func _stamina() -> Stamina:
	var stamina := Stamina.new(GameData.params("player"))
	assert_true(stamina.configure_rested(GameData.params("comfort")))
	return stamina


func test_configuration_opt_in_and_invalid_parameters_fail_closed() -> void:
	var stamina := Stamina.new(GameData.params("player"))
	assert_false(stamina.rested_enabled())
	stamina.update(180.0, 0.0, 1.0, 9)
	assert_eq(stamina.rested_seconds, 0.0)
	assert_eq(stamina.work_cost(8.0), 8.0)
	for key in ["qualify_seconds", "min_stamina_ratio", "work_cost_mult", "min_comfort"]:
		var params := GameData.params("comfort").duplicate(true)
		params.rested[key] = -1.0
		assert_false(stamina.configure_rested(params))
		assert_false(stamina.rested_enabled())
	assert_false(stamina.configure_rested({}))
	assert_true(stamina.configure_rested(GameData.params("comfort")))


func test_three_seconds_continuous_rest_and_actual_comfort_durations() -> void:
	for comfort in [0, 1]:
		var stamina := _stamina()
		stamina.update(100.0, 0.0, 1.0, comfort)
		assert_false(stamina.is_rested())
	for comfort in [2, 4, 9, 20]:
		var stamina := _stamina()
		stamina.update(2.99, 0.0, 1.0, comfort)
		assert_false(stamina.is_rested())
		stamina.update(0.01, 0.0, 1.0, comfort)
		assert_true(stamina.is_rested())
		assert_almost_eq(stamina.rested_seconds, minf(180.0, 45.0 + comfort * 15.0), EPS)
		assert_almost_eq(stamina.rested_work_discount(), 0.2, EPS)
		assert_almost_eq(stamina.work_cost(8.0), 6.4, EPS)
		stamina.update(1.0, 0.0, 1.0, comfort)
		assert_almost_eq(stamina.rested_seconds, minf(180.0, 45.0 + comfort * 15.0), EPS)


func test_qualification_recovery_and_exhaustion_thresholds() -> void:
	var stamina := _stamina()
	stamina.fatigue = 20.0
	stamina.value = 80.0
	stamina.update(3.0, 5.0, 2.0, 2)
	assert_false(stamina.is_rested())
	assert_almost_eq(stamina.fatigue, 5.0, EPS)
	stamina.update(0.8, 5.0, 2.0, 2)
	assert_almost_eq(stamina.fatigue, 1.0, EPS)
	assert_almost_eq(stamina.rested_seconds, 75.0, EPS, "No extra 3 seconds after recovery")
	var unfilled := _stamina()
	unfilled.value = 0.0
	unfilled.update(3.0, 0.0, 1.0, 2)
	assert_false(unfilled.is_rested())
	unfilled.update(0.8, 0.0, 1.0, 2)
	assert_true(unfilled.is_rested())
	var exhausted := _stamina()
	exhausted.exhaust_time_left = 4.0
	exhausted.update(3.0, 0.0, 1.0, 2)
	assert_false(exhausted.is_rested())
	exhausted.update(1.0, 0.0, 1.0, 2)
	assert_true(exhausted.is_rested())


func test_rest_break_requalification_and_smaller_camp_never_stacks() -> void:
	var stamina := _stamina()
	stamina.update(2.99, 0.0, 1.0, 9)
	stamina.update(0.01)
	stamina.update(0.01, 0.0, 1.0, 9)
	assert_false(stamina.is_rested())
	stamina.update(2.99, 0.0, 1.0, 9)
	assert_eq(stamina.rested_seconds, 180.0)
	stamina.update(10.0)
	assert_eq(stamina.rested_seconds, 170.0)
	stamina.update(3.0, 0.0, 1.0, 2)
	assert_eq(stamina.rested_seconds, 167.0, "C2 cannot extend a stronger remaining timer")
	stamina.update(100.0, 0.0, 1.0, 2)
	assert_eq(stamina.rested_seconds, 75.0, "Refresh only to local camp duration")
	stamina.update(74.99)
	assert_true(stamina.is_rested())
	stamina.update(0.02)
	assert_false(stamina.is_rested())
	assert_eq(stamina.rested_seconds, 0.0)


func test_actual_work_rhythm_discounts_spend_and_preserves_clamp_fatigue_free_action() -> void:
	var stamina := _stamina()
	stamina.update(3.0, 0.0, 1.0, 2)
	stamina.fatigue = 30.0
	stamina.value = 70.0
	var cost := stamina.work_cost(8.0)
	assert_almost_eq(cost, 9.6, EPS)
	var rhythm := WorkRhythm.new(0.6)
	rhythm.start()
	assert_true(rhythm.update(0.0, stamina, 8.0))
	assert_almost_eq(stamina.value, 70.0 - cost, EPS)
	assert_almost_eq(stamina.fatigue, 30.0 + cost * 0.06, EPS)
	stamina.value = 1.0
	assert_true(stamina.spend(8.0))
	assert_eq(stamina.value, 0.0)
	assert_true(stamina.is_exhausted())
	var fatigue := stamina.fatigue
	var timer := stamina.rested_seconds
	assert_true(stamina.spend(0.0))
	assert_eq(stamina.fatigue, fatigue)
	assert_eq(stamina.rested_seconds, timer)
	assert_eq(stamina.work_cost(0.0), 0.0)
	assert_false(stamina.spend(1.0))
	var params := GameData.params("player").duplicate()
	params.fatigue_floor = params.stamina_max
	var no_fatigue := Stamina.new(params)
	assert_true(no_fatigue.configure_rested(GameData.params("comfort")))
	no_fatigue.update(3.0, 0.0, 1.0, 2)
	assert_almost_eq(no_fatigue.work_cost(8.0), 6.4, EPS)


func _new_main(version: int, viewport_size: Vector2i) -> Node2D:
	var viewport := SubViewport.new()
	viewport.size = viewport_size
	viewport.world_2d = World2D.new()
	add_child_autofree(viewport)
	var scene := MAIN.instantiate()
	scene.world_seed = 29
	scene.world_version = version
	viewport.add_child(scene)
	return scene


func test_main_v1_to_v5_never_enable_rested() -> void:
	for version in range(1, 6):
		var scene := _new_main(version, Vector2i(880, 495))
		var player: Player = scene.get_node("World/Player")
		assert_false(player.stamina.rested_enabled())
		player.stamina.update(10.0, 0.0, 1.0, 9)
		assert_eq(player.stamina.rested_seconds, 0.0)
		assert_eq(player.stamina.work_cost(8.0), 8.0)
		scene.get_parent().queue_free()
		await wait_process_frames(2)


func test_real_r_rest_crafting_break_f1_and_gather_with_active_badge() -> void:
	var scene := _new_main(WorldLayout.V6_VERSION, Vector2i(880, 495))
	var player: Player = scene.get_node("World/Player")
	var hud: Hud = scene.get_node("Hud")
	var badge := hud.comfort_badge()
	assert_true(player.stamina.rested_enabled())
	assert_eq(player.current_comfort(), 2)
	var xp_before := player.progression.xp
	Input.action_press("rest")
	await wait_physics_frames(2)
	Input.action_release("rest")
	assert_true(player.is_resting)
	await wait_physics_frames(182)
	await wait_process_frames(2)
	assert_true(player.stamina.is_rested())
	assert_almost_eq(player.stamina.rested_seconds, 75.0, EPS)
	assert_eq(player.progression.xp, xp_before)
	assert_eq(badge.size, ComfortBadge.RESTED_SIZE)
	assert_true(hud._hud_blocks_release(badge.get_global_rect().end - Vector2.ONE))
	assert_false(badge.get_global_rect().intersects(hud.get_node("Experience").get_global_rect()))
	badge.mouse_entered.emit()
	assert_true(badge._hovered)
	badge.set_stack_drag_active(true)
	assert_false(badge._hovered)
	badge.set_stack_drag_active(false)
	hud.toggle_help()
	await wait_physics_frames(2)
	await wait_process_frames(2)
	assert_eq(badge.size, ComfortBadge.BADGE_SIZE)
	assert_true(player.is_resting)
	assert_almost_eq(player.stamina.rested_seconds, 75.0, EPS)
	hud.toggle_help()
	# Crafting while sitting does not refresh, even on the completion tick.
	player.inventory.add("stone", 2)
	assert_true(player.start_craft("chopper"))
	await wait_physics_frames(60)
	assert_lt(player.stamina.rested_seconds, 74.2)
	assert_eq(player.stamina._rested_qualifying, 0.0)
	await wait_physics_frames(62)
	assert_false(player.crafting.is_busy())
	assert_lt(player.stamina.rested_seconds, 73.1)
	assert_lt(player.stamina._rested_qualifying, 0.1)
	Input.action_press("move_right")
	await wait_physics_frames(2)
	Input.action_release("move_right")
	assert_false(player.is_resting)
	# Locate a guaranteed bush from the actual layout; relocate only the QA
	# fixture to avoid an arbitrary long walk, then use real E input.
	var anchor: Dictionary = scene.layout._anchors[9]
	var owner := WorldLayout.chunk_for(anchor.point)
	var bush: ResourceNode = scene._materialized[owner][anchor.key]
	player.position = bush.position + Vector2(-14, 0)
	await wait_physics_frames(5)
	var previous_hits := bush.harvest.hits_left
	var bar_before := player.stamina.value
	var fatigue_before := player.stamina.fatigue
	assert_eq(player.stamina.fatigue, 0.0)
	Input.action_press("interact")
	await wait_physics_frames(2)
	Input.action_release("interact")
	assert_lt(bush.harvest.hits_left, previous_hits)
	assert_almost_eq(bar_before - player.stamina.value, 3.2, EPS)
	assert_almost_eq(player.stamina.fatigue - fatigue_before, 0.192, EPS)
	assert_true(player.stamina.is_rested())


func test_badge_1280_stays_compact_and_clears_after_expiration() -> void:
	var scene := _new_main(WorldLayout.V6_VERSION, Vector2i(1280, 720))
	var player: Player = scene.get_node("World/Player")
	var hud: Hud = scene.get_node("Hud")
	var badge := hud.comfort_badge()
	player.stamina.update(3.0, 0.0, 1.0, 9)
	await wait_process_frames(2)
	assert_eq(badge.size, ComfortBadge.RESTED_SIZE)
	assert_false(badge.get_global_rect().intersects(hud.get_node("Experience").get_global_rect()))
	player.stamina.update(181.0)
	await wait_process_frames(2)
	assert_eq(badge.size, ComfortBadge.BADGE_SIZE)
	assert_false(player.stamina.is_rested())


func after_each() -> void:
	for action in ["rest", "move_right", "interact"]:
		Input.action_release(action)
