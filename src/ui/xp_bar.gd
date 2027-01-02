class_name XpBar
extends Control
## Level, experience bar and unspent points at the top of the screen.
## Feedback rules: docs/systems/tech-tree.md, "Обратная связь игроку".

const WIDTH_PX := 240.0
const BAR_HEIGHT_PX := 8.0
const LABEL_HEIGHT_PX := 16.0
## The line with unspent points under the bar.
const POINTS_HEIGHT_PX := 18.0
const TOP_MARGIN_PX := 12
const FONT_SIZE := 12
## Share of the bar the shown fill moves per second towards the real one.
const FILL_SPEED := 1.5
const BACK_COLOR := Color(0.1, 0.1, 0.1, 0.55)
const XP_COLOR := Color("6fb7e8")
const POINTS_COLOR := Color("ffd25e")
const POLISHED_SIZE := Vector2(264, 42)
const WOOD := Color("473529")
const BRONZE := Color("b88b54")
const CREAM := Color("f0e7d2")
const DARK_WOOD := Color("292119")
const TRACK_BACK := Color("65472f")
const TRACK_FILL := Color("e6ad55")
const DIVISIONS := 12
const TRACK_WIDTH := 164.0
const LEVEL_SIZE := 36.0

var progression: Progression
var polished := false

var _shown := 0.0
var _shown_level := 1
var _frame := StyleBoxFlat.new()


func setup(player_progression: Progression) -> void:
	progression = player_progression
	_shown_level = progression.level
	_frame.bg_color = WOOD
	_frame.border_color = BRONZE
	_frame.set_border_width_all(2)
	_frame.set_corner_radius_all(8)
	_frame.shadow_color = Color(0, 0, 0, 0.32)
	_frame.shadow_size = 2
	mouse_filter = MOUSE_FILTER_IGNORE
	set_polished(polished)


func set_polished(enabled: bool) -> void:
	polished = enabled
	size = (
		POLISHED_SIZE
		if polished
		else Vector2(WIDTH_PX, LABEL_HEIGHT_PX + BAR_HEIGHT_PX + POINTS_HEIGHT_PX)
	)
	set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_KEEP_SIZE, TOP_MARGIN_PX)
	queue_redraw()


func _process(delta: float) -> void:
	if progression == null:
		return
	if progression.level != _shown_level:
		_shown_level = progression.level
		_shown = 0.0
	var target := fill_fraction(progression.xp, progression.threshold(progression.level))
	_shown = move_toward(_shown, target, FILL_SPEED * delta)
	queue_redraw()


func _draw() -> void:
	if progression == null:
		return
	var font := ThemeDB.fallback_font
	var threshold := progression.threshold(progression.level)
	if polished:
		_draw_polished(font, threshold)
		return
	_draw_text(font, Vector2(0, LABEL_HEIGHT_PX - 4), "Уровень %d" % progression.level)
	var numbers := "%d / %d" % [progression.xp, threshold]
	var numbers_width := font.get_string_size(numbers, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	_draw_text(font, Vector2(size.x - numbers_width, LABEL_HEIGHT_PX - 4), numbers)
	var bar := Rect2(0, LABEL_HEIGHT_PX, size.x, BAR_HEIGHT_PX)
	draw_rect(bar, BACK_COLOR)
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * _shown, bar.size.y)), XP_COLOR)
	if progression.points > 0:
		var points := "Очки развития: %d · T — дерево" % progression.points
		var points_x := (size.x - font.get_string_size(points, 0, -1, FONT_SIZE).x) / 2.0
		_draw_text(font, Vector2(points_x, size.y - 2), points, POINTS_COLOR)


## Decorative divisions never quantize the continuous XP ratio.
static func fill_fraction(current: int, threshold: int) -> float:
	return clampf(float(current) / float(threshold), 0.0, 1.0) if threshold > 0 else 0.0


static func polished_track(numbers_width: float, has_points := false) -> Rect2:
	return Rect2(
		44, 9 if has_points else 14, minf(TRACK_WIDTH, maxf(32.0, 206.0 - numbers_width)), 14
	)


func _draw_polished(font: Font, threshold: int) -> void:
	var panel := Rect2(12, 3, size.x - 12, size.y - 6)
	draw_style_box(_frame, panel)
	var number := "%d / %d" % [progression.xp, threshold]
	var number_width := font.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE).x
	var track := polished_track(number_width, progression.points > 0)
	draw_rect(track.grow(1), DARK_WOOD)
	draw_rect(track, TRACK_BACK)
	draw_rect(Rect2(track.position, Vector2(track.size.x * _shown, track.size.y)), TRACK_FILL)
	for segment in range(1, DIVISIONS):
		var x := track.position.x + track.size.x * float(segment) / DIVISIONS
		draw_line(Vector2(x, track.position.y), Vector2(x, track.end.y), DARK_WOOD, 1.0)
	_draw_text(font, Vector2(size.x - 8 - number_width, track.position.y + 12), number, CREAM)
	if progression.points > 0:
		var diamond := PackedVector2Array(
			[Vector2(45, 31), Vector2(50, 26), Vector2(55, 31), Vector2(50, 36)]
		)
		draw_colored_polygon(diamond, POINTS_COLOR)
		_draw_text(font, Vector2(60, 35), str(progression.points), POINTS_COLOR)
	_draw_badge(font)


func _draw_badge(font: Font) -> void:
	var center := Vector2(20, 21)
	var hex := PackedVector2Array()
	for i in 6:
		var angle := -PI / 2.0 + TAU * float(i) / 6.0
		hex.append(center + Vector2(cos(angle), sin(angle)) * LEVEL_SIZE / 2.0)
	draw_colored_polygon(hex, DARK_WOOD)
	var inner := PackedVector2Array()
	for p in hex:
		inner.append(center + (p - center) * 0.82)
	draw_colored_polygon(inner, WOOD)
	hex.append(hex[0])
	draw_polyline(hex, BRONZE, 2.0, true)
	var level := str(progression.level)
	var level_size := 18 if level.length() < 3 else FONT_SIZE
	var width := font.get_string_size(level, HORIZONTAL_ALIGNMENT_LEFT, -1, level_size).x
	var y := center.y + (font.get_ascent(level_size) - font.get_descent(level_size)) / 2.0
	draw_string(
		font,
		Vector2(center.x - width / 2, y),
		level,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		level_size,
		CREAM
	)


func _draw_text(font: Font, at: Vector2, text: String, color := Color.WHITE) -> void:
	draw_string_outline(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, 3, Color.BLACK)
	draw_string(font, at, text, HORIZONTAL_ALIGNMENT_LEFT, -1, FONT_SIZE, color)
