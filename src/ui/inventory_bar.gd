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
const POLISHED_TRACK := Rect2(0, 17, 318, 9)
const POLISHED_NORMAL := Color("a6cd72")
const POLISHED_OVER := Color("d99a57")
const POLISHED_CAP := Color("d97963")
const POLISHED_TRACK_BACK := Color("302923")
const OVERFLOW_HATCH := Color("725336")
const CAP_HATCH := Color("78443b")
const LABEL_SIZE := 14

var expanded := false
var _header_style := StyleBoxFlat.new()


func setup(player_inventory: Inventory) -> void:
	_header_style.bg_color = WALNUT
	_header_style.border_color = BRONZE
	_header_style.set_border_width_all(1)
	_header_style.set_corner_radius_all(4)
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
	if polished:
		var polished_label := (
			"Груз %d / %d" % [roundi(weight), roundi(limit)]
			if is_finite(weight) and is_finite(limit)
			else "Груз — / —"
		)
		_draw_polished_header(font, weight, limit, cap, polished_label)
		return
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


## Exact load geometry in the base cap domain, never rounded to segments.
## Normal, overflow and cap marker are independent from colors.
static func load_geometry(weight: float, limit: float, cap: float) -> Dictionary:
	if not Vector3(weight, limit, cap).is_finite() or cap <= 0.0:
		return {"fill": 0.0, "normal": 0.0, "overflow": 0.0, "limit": 0.0, "state": 0}
	var marker := POLISHED_TRACK.size.x * clampf(limit / cap, 0.0, 1.0)
	var filled := POLISHED_TRACK.size.x * clampf(weight / cap, 0.0, 1.0)
	var normal := minf(filled, marker)
	var state := 2 if weight >= cap else (1 if weight > maxf(limit, 0.0) else 0)
	return {
		"fill": filled,
		"normal": normal,
		"overflow": filled - normal,
		"limit": marker,
		"state": state
	}


func _draw_polished_header(
	font: Font, weight: float, limit: float, cap: float, label: String
) -> void:
	var load := load_geometry(weight, limit, cap)
	var state: int = load.state
	var accent := POLISHED_CAP if state == 2 else POLISHED_OVER
	var label_color := CREAM if state == 0 else accent
	draw_style_box(_header_style, Rect2(0, 0, size.x, _slots_top() - 1))
	draw_string_outline(
		font, Vector2(5, 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, 3, Color.BLACK
	)
	draw_string(font, Vector2(5, 14), label, HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, label_color)
	_draw_bag_key(font)
	draw_rect(POLISHED_TRACK, POLISHED_TRACK_BACK)
	if load.normal > 0.0:
		draw_rect(
			Rect2(POLISHED_TRACK.position, Vector2(load.normal, POLISHED_TRACK.size.y)),
			POLISHED_NORMAL
		)
	if load.overflow > 0.0:
		var over := Rect2(
			POLISHED_TRACK.position + Vector2(load.normal, 0),
			Vector2(load.overflow, POLISHED_TRACK.size.y)
		)
		draw_rect(over, accent)
		var lines := StaminaMeter.hatch_lines(over)
		if not lines.is_empty():
			draw_multiline(lines, CAP_HATCH if state == 2 else OVERFLOW_HATCH, 1.0)
	draw_rect(POLISHED_TRACK, BRONZE, false, 1.0)
	# Top/bottom notches make the limit shape visible, even without color.
	var x := POLISHED_TRACK.position.x + float(load.limit)
	draw_line(
		Vector2(x, POLISHED_TRACK.position.y - 2), Vector2(x, POLISHED_TRACK.end.y), CREAM, 1.5
	)
	var end_color := POLISHED_CAP if state == 2 else BEVEL
	draw_line(
		Vector2(POLISHED_TRACK.end.x, POLISHED_TRACK.position.y), POLISHED_TRACK.end, end_color, 2.0
	)
	if is_finite(cap) and cap > 0.0:
		draw_string(
			font,
			Vector2(324, 26),
			str(roundi(cap)),
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			FONT_SIZE,
			label_color
		)


func _draw_bag_key(font: Font) -> void:
	# I remains the existing keyboard action; the pictogram reflects the actual row state.
	var keycap := Rect2(size.x - 42, 1, 13, 14)
	draw_rect(keycap, INNER)
	draw_rect(keycap, BEVEL, false, 1.0)
	draw_string_outline(
		font,
		Vector2(size.x - 36, 13),
		"I",
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		LABEL_SIZE,
		3,
		Color.BLACK
	)
	draw_string(
		font, Vector2(size.x - 36, 13), "I", HORIZONTAL_ALIGNMENT_LEFT, -1, LABEL_SIZE, CREAM
	)
	var bag := Rect2(size.x - 25, 4, 14, 11)
	draw_rect(bag, WALNUT)
	draw_rect(bag, BEVEL, false, 1.5)
	draw_line(bag.position + Vector2(2, 4), bag.position + Vector2(12, 4), BEVEL)
	draw_line(bag.position + Vector2(4, 0), bag.position + Vector2(4, -2), BEVEL)
	draw_line(bag.position + Vector2(10, 0), bag.position + Vector2(10, -2), BEVEL)
	draw_line(bag.position + Vector2(4, -2), bag.position + Vector2(10, -2), BEVEL)
	var y := 5.0 if expanded else 10.0
	var tip_y := 10.0 if expanded else 5.0
	draw_polyline(
		PackedVector2Array(
			[Vector2(size.x - 8, y), Vector2(size.x - 4, tip_y), Vector2(size.x - 1, y)]
		),
		CREAM,
		1.5
	)
