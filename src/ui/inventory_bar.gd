class_name InventoryBar
extends SlotGrid
## Quick row always at the bottom; the backpack row opens above it on I.
## Mouse rules for the slots: see SlotGrid.
## Feedback rules: docs/systems/gathering.md, "Обратная связь игроку".

const BAR_HEIGHT_PX := 8.0
const LABEL_HEIGHT_PX := 16.0
const BOTTOM_MARGIN_PX := 12
const LOAD_COLOR := Color("8fd14f")
const OVERLOAD_COLOR := Color("f0a040")
const CAP_COLOR := Color("e04a3a")
const LIMIT_MARK_COLOR := Color(1, 1, 1, 0.8)

var expanded := false


func setup(player_inventory: Inventory) -> void:
	show_inventory(player_inventory)
	_anchor_bottom()


func _anchor_bottom() -> void:
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_KEEP_SIZE, BOTTOM_MARGIN_PX)


func set_expanded(open: bool) -> void:
	if expanded == open:
		return
	cancel_drag()
	expanded = open
	_resize_to_visible_slots()
	_anchor_bottom()
	queue_redraw()


func visible_slot_indices() -> Array[int]:
	var indices: Array[int] = []
	if inventory == null:
		return indices
	var hot_count := inventory.hotbar_count()
	# Backpack above the quick row; its opening must not move quick slots.
	if expanded:
		indices.assign(range(hot_count, inventory.slots.size()))
	indices.append_array(range(hot_count))
	return indices


func _slots_top() -> float:
	return LABEL_HEIGHT_PX + BAR_HEIGHT_PX + GAP_PX


func _draw_header(font: Font) -> void:
	var weight := inventory.carried_weight()
	var limit := inventory.carry_limit()
	var cap := inventory.carry_cap()
	var label := "Груз %d / %d" % [roundi(weight), roundi(limit)]
	_draw_text(font, Vector2(0, LABEL_HEIGHT_PX - 4), label)
	var toggle_label := "I · Свернуть" if expanded else "I · Рюкзак"
	var text_width := font.get_string_size(toggle_label, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	_draw_text(font, Vector2(size.x - text_width, LABEL_HEIGHT_PX - 4), toggle_label)

	var bar := Rect2(0, LABEL_HEIGHT_PX, size.x, BAR_HEIGHT_PX)
	draw_rect(bar, SLOT_COLOR)
	var color := LOAD_COLOR
	if weight >= cap:
		color = CAP_COLOR
	elif weight > limit:
		color = OVERLOAD_COLOR
	var filled := Vector2(bar.size.x * clampf(weight / cap, 0.0, 1.0), bar.size.y)
	draw_rect(Rect2(bar.position, filled), color)
	var limit_x := bar.size.x * limit / cap
	draw_line(
		Vector2(limit_x, bar.position.y - 2), Vector2(limit_x, bar.end.y + 2), LIMIT_MARK_COLOR, 1.5
	)
