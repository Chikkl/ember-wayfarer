extends GutTest


func test_full_stamina_has_no_spent_or_fatigue_share() -> void:
	assert_eq(StaminaMeter.shares(100, 100, 100), Vector3(1, 0, 0))


func test_spent_and_fatigued_shares_are_distinct() -> void:
	var parts := StaminaMeter.shares(20, 70, 100)
	assert_almost_eq(parts.x, 0.2, 0.001)
	assert_almost_eq(parts.y, 0.5, 0.001)
	assert_almost_eq(parts.z, 0.3, 0.001)


func test_shares_never_overfill_the_bar() -> void:
	assert_eq(StaminaMeter.shares(200, 80, 100), Vector3(0.8, 0, 0.2))
	assert_eq(StaminaMeter.shares(-5, 100, 100), Vector3(0, 1, 0))
	assert_eq(StaminaMeter.shares(1, 1, 0), Vector3.ZERO)


func test_polished_segments_preserve_exact_fatigue_spent_and_current_geometry() -> void:
	var track := StaminaMeter.POLISHED_TRACK
	var full := StaminaMeter.polished_segments(StaminaMeter.shares(100, 100, 100))
	assert_eq(full[2], track)
	assert_false(full[0].has_area())
	assert_false(full[1].has_area())
	var empty := StaminaMeter.polished_segments(StaminaMeter.shares(0, 100, 100))
	assert_eq(empty[1], track)
	assert_false(empty[2].has_area())
	var unavailable := StaminaMeter.polished_segments(StaminaMeter.shares(0, 0, 100))
	assert_eq(unavailable[0], track)
	assert_false(unavailable[1].has_area())
	assert_false(unavailable[2].has_area())
	var partial := StaminaMeter.polished_segments(StaminaMeter.shares(20, 70, 100))
	assert_almost_eq(partial[0].size.y, 33.0, 0.001)
	assert_almost_eq(partial[1].size.y, 55.0, 0.001)
	assert_almost_eq(partial[2].size.y, 22.0, 0.001)
	assert_almost_eq(partial[0].end.y, partial[1].position.y, 0.001)
	assert_almost_eq(partial[1].end.y, partial[2].position.y, 0.001)
	assert_almost_eq(partial[2].end.y, track.end.y, 0.001)
	var zero_base := StaminaMeter.polished_segments(StaminaMeter.shares(0, 0, 0))
	for segment in zero_base:
		assert_false(segment.has_area())


func test_hatching_is_clipped_to_fatigue_and_exhaustion_flashes_once() -> void:
	var fatigue := Rect2(24, 8, 28, 13.3)
	var lines := StaminaMeter.hatch_lines(fatigue)
	assert_gt(lines.size(), 0)
	assert_eq(lines.size() % 2, 0)
	for p in lines:
		assert_true(p.x >= fatigue.position.x and p.x <= fatigue.end.x + 0.001)
		assert_true(p.y >= fatigue.position.y and p.y <= fatigue.end.y + 0.001)
	for i in range(0, lines.size(), 2):
		var d := lines[i + 1] - lines[i]
		assert_almost_eq(d.x, -d.y, 0.001)
	assert_eq(StaminaMeter.hatch_lines(Rect2(24, 8, 28, 0)).size(), 0)
	var stamina := Stamina.new(GameData.params("player"))
	var meter := StaminaMeter.new()
	add_child_autofree(meter)
	meter.setup(stamina)
	meter.polished = true
	stamina.exhaust_time_left = 1.0
	meter._process(0.01)
	assert_gt(meter._flash, 0.0)
	meter._process(StaminaMeter.FLASH_TIME)
	assert_eq(meter._flash, 0.0)
	meter._process(0.01)
	assert_eq(meter._flash, 0.0, "Held exhaustion should not retrigger flash")
	stamina.exhaust_time_left = 0.0
	meter._process(0.0)
	stamina.exhaust_time_left = 1.0
	meter._process(0.01)
	assert_gt(meter._flash, 0.0, "A new exhaustion event flashes")
