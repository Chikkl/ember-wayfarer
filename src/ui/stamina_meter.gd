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
const TOOLTIP := (
	"Выносливость: зелёная часть. Пустая часть восстанавливается сама.\n"
	+ "Усталость: янтарная часть, недоступная для восстановления.\n"
	+ "Усталость уменьшает максимум и делает работу дороже.\n"
	+ "Сядь (R), чтобы снять усталость; высокий комфорт ускоряет отдых."
)

var stamina: Stamina
var _was_exhausted := false
var _flash := 0.0


func setup(player_stamina: Stamina) -> void:
	stamina = player_stamina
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


func _text(line: String, y: float, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var x := (size.x - font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) / 2.0
	var at := Vector2(x, y)
	draw_string_outline(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color.BLACK)
	draw_string(font, at, line, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, color)
