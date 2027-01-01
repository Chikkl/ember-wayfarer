class_name SlotGrid
extends Control
## Slots of an inventory drawn as a grid, with the mouse rules shared by the
## inventory bar and the basket: the left button drags a stack to another slot
## or onto the ground. Ctrl selects half, the wheel adjusts the selection,
## right-click drops one or with Shift the full stack. Shift+left quick-moves.
## Rules: docs/systems/gathering.md, "Инвентарь", rule 7.


## The dragged stack under the cursor. No inventory is changed until release.
class StackPreview:
	extends Control

	var item_id := ""
	var count := 0
	var polished := false

	func _draw() -> void:
		var preview_rect := Rect2(Vector2.ZERO, SlotGrid.PREVIEW_SIZE)
		draw_rect(preview_rect, SlotGrid.WALNUT if polished else Color(0.06, 0.07, 0.06, 0.92))
		if polished:
			draw_rect(preview_rect, SlotGrid.BRONZE, false, 1.5)
		ItemIcon.draw_ui(self, item_id, Vector2(24, 21))
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(52, 23), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
		draw_string(
			font,
			Vector2(6, 43),
			"Колесо: количество · Esc: отмена",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1,
			11
		)


## Right-click emits an exact amount (one or the current full stack).
signal drop_amount_requested(index: int, amount: int)
## An explicit left-button release after moving past the drag threshold.
signal stack_released(index: int, amount: int, at: Vector2)
## Shift and the left button: the stack goes to the other open grid.
signal quick_move_requested(index: int)
## Also emitted for pending gestures, to suppress unrelated hover panels.
signal drag_state_changed

const COLUMNS := Inventory.HOTBAR_SLOTS
const SLOT_PX := 40.0
const GAP_PX := 4.0
const FONT_SIZE := 12
const SLOT_COLOR := Color(0.1, 0.1, 0.1, 0.55)
const SLOT_BORDER_COLOR := Color(1, 1, 1, 0.15)
const BRONZE := Color("836744")
const WALNUT := Color("473529")
const INNER := Color("302923")
const EMPTY := Color("27231f")
const OCCUPIED := Color("392c22")
const BEVEL := Color("9e7950")
const HOVER := Color("f5d29a")
const CREAM := Color("f0e7d2")
const COUNT_FONT_SIZE := 14

const DRAG_THRESHOLD := 5.0
const PREVIEW_SIZE := Vector2(218, 48)
const PREVIEW_OFFSET := Vector2(10, 4)
const SLOT_HELP := (
	"ЛКМ: стопка · Ctrl+ЛКМ: половина · Колесо: количество\n"
	+ "ПКМ: один · Shift+ПКМ: стопка · Shift+ЛКМ: переложить"
)

var inventory: Inventory
var can_interact: Callable
var polished := false

## The pending gesture owns an immutable snapshot, not any removed items.
var _dragging_index := -1
var _source_inventory: Inventory
var _source_item := ""
var _source_count := 0
var _selected := 0
var _start := Vector2.ZERO
var _preview: StackPreview
var _empty_style := StyleBoxFlat.new()
var _occupied_style := StyleBoxFlat.new()


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	_setup_slot_style(_empty_style, EMPTY)
	_setup_slot_style(_occupied_style, OCCUPIED)
	get_window().focus_exited.connect(cancel_drag)
	get_window().mouse_exited.connect(cancel_drag)


func _setup_slot_style(style: StyleBoxFlat, color: Color) -> void:
	style.bg_color = color
	style.border_color = BRONZE
	style.set_border_width_all(2)
	style.set_corner_radius_all(4)


static func starting_amount(count: int, split: bool) -> int:
	return ceili(count / 2.0) if split else count


static func adjust_amount(amount: int, change: int, count: int) -> int:
	return clampi(amount + change, 1, count)


## Prefer the lower-right of the cursor; flip each axis if needed and
## clamp inside the viewport. The pointer itself stays on the actual drop target.
static func preview_position(cursor: Vector2, viewport_rect: Rect2) -> Vector2:
	var origin := cursor + PREVIEW_OFFSET
	if origin.x + PREVIEW_SIZE.x > viewport_rect.end.x:
		origin.x = cursor.x - PREVIEW_OFFSET.x - PREVIEW_SIZE.x
	if origin.y + PREVIEW_SIZE.y > viewport_rect.end.y:
		origin.y = cursor.y - PREVIEW_OFFSET.y - PREVIEW_SIZE.y
	var maximum := (viewport_rect.end - PREVIEW_SIZE).max(viewport_rect.position)
	return origin.clamp(viewport_rect.position, maximum)


func _allowed() -> bool:
	return is_visible_in_tree() and (not can_interact.is_valid() or can_interact.call())


func _get_tooltip(at_position: Vector2) -> String:
	return SLOT_HELP if not is_dragging() and slot_at(at_position) >= 0 else ""


## Shows [param slots_of]: the grid takes the size its slots need.
func show_inventory(slots_of: Inventory) -> void:
	cancel_drag()
	inventory = slots_of
	_resize_to_visible_slots()


## Display order maps to absolute indices in one Inventory. Other grids keep
## their original storage order; the player bar may omit or reorder a row.
func visible_slot_indices() -> Array[int]:
	var indices: Array[int] = []
	if inventory != null:
		indices.assign(range(inventory.slots.size()))
	return indices


func _resize_to_visible_slots() -> void:
	var rows := ceili(float(visible_slot_indices().size()) / COLUMNS)
	size = Vector2(grid_width(), _slots_top() + rows * (SLOT_PX + GAP_PX))


static func grid_width() -> float:
	return COLUMNS * SLOT_PX + (COLUMNS - 1) * GAP_PX


func slot_rect(index: int) -> Rect2:
	var display_index := visible_slot_indices().find(index)
	if display_index < 0:
		return Rect2()
	var column := display_index % COLUMNS
	var row := floori(float(display_index) / COLUMNS)
	var top_left := Vector2(column * (SLOT_PX + GAP_PX), _slots_top() + row * (SLOT_PX + GAP_PX))
	return Rect2(top_left, Vector2(SLOT_PX, SLOT_PX))


## Index of the slot under [param point] in local coordinates, or -1.
func slot_at(point: Vector2) -> int:
	if inventory == null:
		return -1
	for i in visible_slot_indices():
		if slot_rect(i).has_point(point):
			return i
	return -1


## Center of slot [param index] on the screen, for capture mode clicks.
func slot_center(index: int) -> Vector2:
	return get_global_transform_with_canvas() * slot_rect(index).get_center()


## Height of the header above the slots.
func _slots_top() -> float:
	return 0.0


func _draw_header(_font: Font) -> void:
	pass


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click == null or not click.pressed or not _allowed():
		return
	var index := slot_at(click.position)
	if index < 0 or inventory.slots[index].is_empty():
		return
	if click.button_index == MOUSE_BUTTON_RIGHT:
		var amount := int(inventory.slots[index].count) if click.shift_pressed else 1
		drop_amount_requested.emit(index, amount)
		accept_event()
	elif click.button_index == MOUSE_BUTTON_LEFT:
		if click.shift_pressed:
			quick_move_requested.emit(index)
		else:
			_begin_stack(
				index, click.ctrl_pressed, get_global_transform_with_canvas() * click.position
			)
		accept_event()


func _begin_stack(index: int, split: bool, at: Vector2) -> void:
	cancel_drag()
	_dragging_index = index
	_source_inventory = inventory
	_source_item = inventory.slots[index].item_id
	_source_count = inventory.slots[index].count
	_selected = starting_amount(_source_count, split)
	_start = at
	drag_state_changed.emit()


## Never operate on a different basket or a slot changed while dragging.
func _source_valid() -> bool:
	if not _allowed() or inventory != _source_inventory or _dragging_index < 0:
		return false
	if _dragging_index not in visible_slot_indices():
		return false
	var slot := inventory.slots[_dragging_index]
	return slot.get("item_id") == _source_item and slot.get("count") == _source_count


func is_dragging() -> bool:
	return _dragging_index >= 0


func cancel_drag() -> void:
	var was_dragging := is_dragging()
	_dragging_index = -1
	_source_inventory = null
	_source_item = ""
	_source_count = 0
	_selected = 0
	if is_instance_valid(_preview):
		_preview.hide()
		_preview.queue_free()
	_preview = null
	if was_dragging:
		drag_state_changed.emit()


func _show_preview(at: Vector2) -> void:
	if _preview == null:
		_preview = StackPreview.new()
		_preview.item_id = _source_item
		_preview.polished = polished
		_preview.mouse_filter = MOUSE_FILTER_IGNORE
		_preview.top_level = true
		_preview.z_index = 100
		add_child(_preview)
	_preview.count = _selected
	var origin := preview_position(at, get_viewport().get_visible_rect())
	_preview.global_position = get_canvas_transform().affine_inverse() * origin
	_preview.queue_redraw()


func _input(event: InputEvent) -> void:
	if _dragging_index < 0:
		return
	if not _source_valid():
		cancel_drag()
		return
	if (
		event.is_action_pressed("ui_cancel")
		or event.is_action_pressed("help")
		or event.is_action_pressed("inventory")
		or event.is_action_pressed("tree")
		or event.is_action_pressed("craft")
		or event.is_action_pressed("build")
	):
		cancel_drag()
		return
	if event is InputEventMouseMotion:
		if (
			not (event.button_mask & MOUSE_BUTTON_MASK_LEFT)
			or not get_viewport().get_visible_rect().has_point(event.position)
		):
			cancel_drag()
			return
		if _preview != null or event.position.distance_to(_start) >= DRAG_THRESHOLD:
			_show_preview(event.position)
		# Do not hide ordinary hover until a drag starts.
		if _preview != null:
			get_viewport().set_input_as_handled()
		return
	if not event is InputEventMouseButton:
		return
	var click := event as InputEventMouseButton
	if click.button_index == MOUSE_BUTTON_LEFT and not click.pressed:
		var index := _dragging_index
		var amount := _selected
		var dragged := _preview != null
		# A release is the only commit path. Clear state first.
		cancel_drag()
		if dragged:
			stack_released.emit(index, amount, click.position)
		# Let the GUI see the release to clear its native mouse focus; our
		# unpressed _gui_input and world building code ignore that release.
	else:
		if (
			_preview != null
			and click.pressed
			and click.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]
		):
			var change := 1 if click.button_index == MOUSE_BUTTON_WHEEL_UP else -1
			_selected = adjust_amount(_selected, change, _source_count)
			_show_preview(click.position)
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED and is_inside_tree() and not is_visible_in_tree():
		cancel_drag()


func _process(_delta: float) -> void:
	if _dragging_index >= 0 and not _source_valid():
		cancel_drag()
	if visible:
		queue_redraw()


func _draw() -> void:
	if inventory == null:
		return
	var font := ThemeDB.fallback_font
	_draw_header(font)
	var hovered := (
		slot_at(get_local_mouse_position())
		if (
			polished
			and not is_dragging()
			and _allowed()
			and get_viewport().gui_get_hovered_control() == self
		)
		else -1
	)
	for i in visible_slot_indices():
		var rect := slot_rect(i)
		var slot := inventory.slots[i]
		if polished:
			_draw_polished_slot(
				font, rect, slot, i == hovered, i == _dragging_index and _source_valid()
			)
			continue
		draw_rect(rect, SLOT_COLOR)
		draw_rect(rect, SLOT_BORDER_COLOR, false, 1.0)
		if slot.is_empty():
			continue
		ItemIcon.draw_ui(self, slot.item_id, rect.get_center())
		if slot.count > 1:
			_draw_text(font, rect.end - Vector2(14, 4), str(slot.count))


func _draw_polished_slot(
	font: Font, rect: Rect2, slot: Dictionary, hovered: bool, source: bool
) -> void:
	draw_style_box(_empty_style if slot.is_empty() else _occupied_style, rect)
	# A bevel drawn inside the slot's original half-open hit rectangle.
	draw_line(rect.position + Vector2(4, 3), rect.position + Vector2(rect.size.x - 4, 3), BEVEL)
	draw_line(rect.position + Vector2(3, 5), rect.end - Vector2(rect.size.x - 3, 5), WALNUT)
	if not slot.is_empty():
		ItemIcon.draw_ui(self, slot.item_id, rect.get_center())
		if slot.count > 1:
			var number := str(slot.count)
			var width := (
				font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, COUNT_FONT_SIZE).x
			)
			var count_rect := Rect2(rect.end - Vector2(width + 6, 18), Vector2(width + 4, 16))
			draw_rect(count_rect, INNER)
			draw_string(
				font,
				count_rect.position + Vector2(2, 13),
				number,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				COUNT_FONT_SIZE,
				CREAM
			)
	if hovered:
		draw_rect(rect.grow(-1), HOVER, false, 1.5)
	if source:
		_draw_source_rim(rect.grow(-2))


## Only the immutable real gesture source gets a dotted rim, never a fake target.
func _draw_source_rim(rect: Rect2) -> void:
	for offset in range(0, floori(rect.size.x), 5):
		var length := minf(2.0, rect.size.x - offset)
		for y in [rect.position.y, rect.end.y]:
			draw_line(
				Vector2(rect.position.x + offset, y),
				Vector2(rect.position.x + offset + length, y),
				HOVER
			)
	for offset in range(0, floori(rect.size.y), 5):
		var length := minf(2.0, rect.size.y - offset)
		for x in [rect.position.x, rect.end.x]:
			draw_line(
				Vector2(x, rect.position.y + offset),
				Vector2(x, rect.position.y + offset + length),
				HOVER
			)


func _draw_text(font: Font, at: Vector2, text: String) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 3, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE)
