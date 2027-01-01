class_name StaminaMeter
extends Control
## Vertical stamina gauge in the lower right. The fatigued share of the base
## maximum is amber; ordinary spent stamina is empty. No permanent world ring.

const METER_SIZE := Vector2(76, 148)
const TRACK := Rect2(24, 4, 28, 104)
const TRACK_COLOR := Color(0.08, 0.1, 0.08, 0.85)
const FATIGUE_COLOR := Color("bd7843")
const VALUE_COLOR := Color("8fd14f")
const EXHAUSTED_COLOR := Color("e04a3a")
const FLASH_TIME := 0.4
const POLISHED_TRACK := Rect2(24, 8, 28, 110)
const POLISHED_WOOD := Color("473529")
const POLISHED_BRONZE := Color("b88b54")
const POLISHED_EMPTY := Color("292d25")
const POLISHED_VALUE := Color("a6cd72")
const POLISHED_FATIGUE := Color("c8955e")
const POLISHED_HATCH := Color("725336")
const POLISHED_TEXT := Color("f0e7d2")
const POLISHED_EXHAUSTED := Color("e08b72")
const TOOLTIP := (
	"Выносливость: зелёная часть. Пустая часть восстанавливается сама.\n"
	+ "Усталость: янтарная часть, недоступная для восстановления.\n"
	+ "Усталость уменьшает максимум и делает работу дороже.\n"
	+ "Сядь (R), чтобы снять усталость; высокий комфорт ускоряет отдых."
)

var stamina: Stamina
var polished := false
var _was_exhausted := false
var _flash := 0.0
var _frame := StyleBoxFlat.new()


func setup(player_stamina: Stamina) -> void:
	stamina = player_stamina
	_frame.bg_color = POLISHED_WOOD
	_frame.border_color = POLISHED_BRONZE
	_frame.set_border_width_all(2)
	_frame.set_corner_radius_all(8)
	_frame.shadow_size = 2
	_frame.shadow_color = Color(0, 0, 0, 0.32)
	size = METER_SIZE
	set_anchors_and_offsets_preset(PRESET_BOTTOM_RIGHT, PRESET_MODE_KEEP_SIZE, 12)
	mouse_filter = MOUSE_FILTER_STOP
	tooltip_text = TOOLTIP


## Native tooltip must not cover an apparent ground drop target during a drag.
func set_stack_drag_active(active: bool) -> void:
	tooltip_text = "" if active else TOOLTIP


## Fractions of the base maximum: remaining stamina, spent stamina, fatigue.
static func shares(current: float, available: float, full: float) -> Vector3:
	if full <= 0.0:
		return Vector3.ZERO
	var limit := clampf(available / full, 0.0, 1.0)
	var filled := clampf(current / full, 0.0, limit)
	return Vector3(filled, limit - filled, 1.0 - limit)


func _process(delta: float) -> void:
	if stamina == null:
		return
	if stamina.is_exhausted() and not _was_exhausted:
		_flash = FLASH_TIME
	_was_exhausted = stamina.is_exhausted()
	_flash = maxf(_flash - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	if stamina == null:
		return
	var parts := shares(stamina.value, stamina.available_max(), stamina.base_max())
	if polished:
		_draw_polished(parts)
		return
	draw_rect(TRACK.grow(2), Color(0, 0, 0, 0.75))
	draw_rect(TRACK, TRACK_COLOR)
	if parts.z > 0.0:
		draw_rect(
			Rect2(TRACK.position, Vector2(TRACK.size.x, TRACK.size.y * parts.z)), FATIGUE_COLOR
		)
	if parts.x > 0.0:
		var height := TRACK.size.y * parts.x
		var filled := Rect2(
			Vector2(TRACK.position.x, TRACK.end.y - height), Vector2(TRACK.size.x, height)
		)
		draw_rect(filled, VALUE_COLOR)
	if stamina.is_exhausted() or _flash > 0.0:
		draw_rect(TRACK.grow(2), EXHAUSTED_COLOR, false, 2.0)
	_text("Силы", 123, Color.WHITE)
	var numbers := "%.0f / %.0f" % [stamina.value, stamina.available_max()]
	_text(numbers, 140, Color.WHITE)


## The three rectangles share edges and sum to the original base-height track.
static func polished_segments(parts: Vector3) -> Array[Rect2]:
	var fatigue_height := POLISHED_TRACK.size.y * parts.z
	var spent_height := POLISHED_TRACK.size.y * parts.y
	var value_height := POLISHED_TRACK.size.y * parts.x
	return [
		Rect2(POLISHED_TRACK.position, Vector2(POLISHED_TRACK.size.x, fatigue_height)),
		Rect2(
			POLISHED_TRACK.position + Vector2(0, fatigue_height),
			Vector2(POLISHED_TRACK.size.x, spent_height)
		),
		Rect2(
			Vector2(POLISHED_TRACK.position.x, POLISHED_TRACK.end.y - value_height),
			Vector2(POLISHED_TRACK.size.x, value_height)
		)
	]


## Return clipped ascending 45-degree lines; no hatch outside the fatigue zone.
static func hatch_lines(rect: Rect2) -> PackedVector2Array:
	var lines := PackedVector2Array()
	if not rect.has_area():
		return lines
	for sum_axis in range(0, ceili(rect.size.x + rect.size.y), 4):
		var left := maxf(0.0, float(sum_axis) - rect.size.y)
		var right := minf(rect.size.x, float(sum_axis))
		if right <= left:
			continue
		lines.append(rect.position + Vector2(left, float(sum_axis) - left))
		lines.append(rect.position + Vector2(right, float(sum_axis) - right))
	return lines


func _draw_polished(parts: Vector3) -> void:
	draw_style_box(_frame, Rect2(13, 0, size.x - 26, 125))
	draw_style_box(_frame, Rect2(0, 121, size.x, size.y - 121))
	draw_rect(POLISHED_TRACK.grow(2), Color("292119"))
	draw_rect(POLISHED_TRACK, POLISHED_EMPTY)
	var segments := polished_segments(parts)
	if segments[0].has_area():
		draw_rect(segments[0], POLISHED_FATIGUE)
		var lines := hatch_lines(segments[0])
		if not lines.is_empty():
			draw_multiline(lines, POLISHED_HATCH, 1.0)
	if segments[2].has_area():
		draw_rect(segments[2], POLISHED_VALUE)
	for tick in range(1, 4):
		var y := POLISHED_TRACK.position.y + POLISHED_TRACK.size.y * float(tick) / 4.0
		draw_line(Vector2(19, y), Vector2(23, y), POLISHED_BRONZE, 1.0)
		draw_line(Vector2(53, y), Vector2(57, y), POLISHED_BRONZE, 1.0)
	if stamina.is_exhausted() or _flash > 0.0:
		var color := POLISHED_EXHAUSTED.lightened(0.3 * _flash / FLASH_TIME)
		draw_rect(POLISHED_TRACK.grow(2), color, false, 2.0)
	var numbers := "%.0f / %.0f" % [stamina.value, stamina.available_max()]
	_text(numbers, 139, POLISHED_TEXT)


func _text(line: String, y: float, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var x := (size.x - font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) / 2.0
	var at := Vector2(x, y)
	draw_string_outline(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color.BLACK)
	draw_string(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
