class_name CampArt
extends RefCounted
## Original camp textures: draw at the old ground origins, never change the
## building footprints or the fire's comfort/collision radius.

const TEXTURES := {
	"campfire_base": preload("res://assets/environment/d04c-camp/campfire_base.png"),
	"campfire_flame": preload("res://assets/environment/d04c-camp/campfire_flame.png"),
	"log_seat": preload("res://assets/environment/d04c-camp/log_seat.png"),
	"bedroll": preload("res://assets/environment/d04c-camp/bedroll.png")
}
const SCALES := {
	"campfire_base": Vector2(31.0 / 112.0, 17.0 / 72.0),
	"campfire_flame": Vector2(17.0 / 75.0, 22.0 / 96.0),
	"log_seat": Vector2(28.0 / 112.0, 13.0 / 51.0),
	"bedroll": Vector2(58.0 / 112.0, 26.0 / 39.0)
}
const ANCHORS := {
	"campfire_base": Vector2(64, 64),
	"campfire_flame": Vector2(64, 112),
	"log_seat": Vector2(64, 112),
	"bedroll": Vector2(64, 112)
}
const OFFSETS := {
	"campfire_base": Vector2.ZERO,
	"campfire_flame": Vector2(0, -4),
	"log_seat": Vector2(0, -5),
	"bedroll": Vector2(0, -3)
}


static func rect(id: String, height_mult := 1.0) -> Rect2:
	var scale: Vector2 = SCALES[id] * Vector2(1.0, height_mult)
	return Rect2(OFFSETS[id] - ANCHORS[id] * scale, Vector2.ONE * 128.0 * scale)


## Only the flame height changes with the existing game clock, anchored at its foot.
static func flame_height_mult(time: float) -> float:
	return 1.0 + sin(time * 9.0) * 0.1


static func draw(canvas: CanvasItem, id: String, alpha := 1.0, height_mult := 1.0) -> void:
	canvas.draw_texture_rect(TEXTURES[id], rect(id, height_mult), false, Color(1, 1, 1, alpha))
