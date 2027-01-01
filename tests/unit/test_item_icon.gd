extends GutTest
## All actual item IDs resolve to the approved, padded transparent PNG art.


func test_every_item_has_a_picture() -> void:
	assert_eq(ItemIcon.TEXTURES.size(), GameData.table("items").size())
	for item_id: String in GameData.table("items"):
		var texture := ItemIcon.texture_for(item_id)
		assert_not_null(texture, "%s would show as a magenta dot" % item_id)
		assert_eq(texture.get_size(), Vector2(128, 128))
		var image := texture.get_image()
		assert_true(image.detect_alpha() != Image.ALPHA_NONE)
		assert_eq(image.get_pixel(0, 0).a, 0.0)
		var bounds := image.get_used_rect()
		assert_true(bounds.position.x >= 8 and bounds.position.y >= 8)
		assert_true(bounds.end.x <= 120 and bounds.end.y <= 120)
		var art: Vector2 = ItemIcon.GROUND_ART[item_id]
		assert_eq(float(bounds.end.y), art.y)
		assert_true(art.x <= 20.0)


func test_ui_icon_fits_slot_and_is_centered() -> void:
	var center := Vector2(100, 200)
	var rect := ItemIcon.ui_rect(center)
	assert_eq(rect.size, Vector2(32, 32))
	assert_eq(rect.get_center(), center)
	assert_true(Rect2(center - Vector2.ONE * 20.0, Vector2.ONE * 40.0).encloses(rect))


func test_ground_icon_uses_bottom_alpha_anchor_not_ui_scale() -> void:
	var anchor := Vector2(10, -14)
	for item_id: String in ItemIcon.GROUND_ART:
		var art: Vector2 = ItemIcon.GROUND_ART[item_id]
		var rect := ItemIcon.ground_rect(item_id, anchor)
		assert_almost_eq(rect.get_center().x, anchor.x, 0.001)
		assert_almost_eq(rect.position.y + rect.size.y * art.y / 128.0, anchor.y, 0.001)
		assert_true(rect.size.x < ItemIcon.UI_SIZE)
	assert_null(ItemIcon.texture_for("unknown_item"))
	assert_eq(ItemIcon.ground_rect("unknown_item", anchor).end.y, anchor.y)
