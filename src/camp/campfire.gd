class_name Campfire
extends ComfortItem
## The starting campfire: a comfort item that provides warmth in its radius.
## V5 art prototype; legacy graphics remain the default.

const STONE_COLOR := Color("7a7268")
const LOG_COLOR := Color("6b4a2e")
const FLAME_COLORS: Array[Color] = [Color("e8562a"), Color("f59a2c"), Color("ffd25e")]
const GLOW_COLOR := Color(1.0, 0.6, 0.2, 0.12)

var static_world_art := false

## Game time for the flames: the wall clock would make them flicker at another
## speed in a Movie Maker recording.
var _time := 0.0


func _process(delta: float) -> void:
	_time += delta
	queue_redraw()


func _draw() -> void:
	var t := _time
	draw_circle(Vector2(0, -6), 34.0 + sin(t * 3.0) * 2.0, GLOW_COLOR)
	if static_world_art:
		CampArt.draw(self, "campfire_base")
		CampArt.draw(self, "campfire_flame", 1.0, CampArt.flame_height_mult(t))
		return
	for i in 7:
		var angle := TAU * i / 7.0
		draw_circle(Vector2(cos(angle) * 12.0, sin(angle) * 5.0), 3.5, STONE_COLOR)
	draw_line(Vector2(-9, -2), Vector2(9, -4), LOG_COLOR, 4.0)
	draw_line(Vector2(-8, -5), Vector2(8, -1), LOG_COLOR, 4.0)
	for i in FLAME_COLORS.size():
		var height := 22.0 - i * 6.0 + sin(t * 9.0 + i) * 2.5
		var half_width := 8.0 - i * 2.2
		var flame := PackedVector2Array(
			[Vector2(-half_width, -4), Vector2(0, -4 - height), Vector2(half_width, -4)]
		)
		draw_colored_polygon(flame, FLAME_COLORS[i])
