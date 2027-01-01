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
