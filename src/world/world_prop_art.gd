class_name WorldPropArt
extends RefCounted
## Representative original V5 world sprites, separate from approved UI icons.

const TEXTURES := {
	"stick": preload("res://assets/environment/d04c/ground_stick.png"),
	"stone": preload("res://assets/environment/d04c/ground_stone.png"),
	"basket": preload("res://assets/environment/d04c/basket.png")
}
## Scale by alpha width, not the transparent 128 px canvas.
const WIDTH := {"stick": 16.0, "stone": 14.0, "basket": 24.0}
const ALPHA_WIDTH := {"stick": 104.0, "stone": 104.0, "basket": 112.0}
const ANCHOR_Y := {"stick": 92.0, "stone": 104.0, "basket": 112.0}
const SHADOW := Color(0, 0, 0, 0.13)


static func texture_for(id: String) -> Texture2D:
	return TEXTURES.get(id)


static func rect(id: String, at: Vector2) -> Rect2:
	var scale: float = WIDTH[id] / ALPHA_WIDTH[id]
	var anchor := Vector2(64, ANCHOR_Y[id])
	return Rect2(at - anchor * scale, Vector2.ONE * 128.0 * scale)


static func draw(canvas: CanvasItem, id: String, at: Vector2, alpha := 1.0) -> void:
	canvas.draw_texture_rect(TEXTURES[id], rect(id, at), false, Color(1, 1, 1, alpha))


static func shadow(canvas: CanvasItem, at: Vector2, width: float) -> void:
	canvas.draw_set_transform(at, 0, Vector2(1.0, 0.35))
	canvas.draw_circle(Vector2.ZERO, width * 0.5, SHADOW)
	canvas.draw_set_transform(Vector2.ZERO)
