class_name ItemIcon
extends RefCounted
## Original item art. UI icons use a centered fixed-size square, whereas
## world loot has a compact bottom-center anchor independent of UI scale.

const TEXTURES := {
	"stick": preload("res://assets/items/stick.png"),
	"stone": preload("res://assets/items/stone.png"),
	"leaves": preload("res://assets/items/leaves.png"),
	"log": preload("res://assets/items/log.png"),
	"chopper": preload("res://assets/items/chopper.png"),
	"shaped_stick": preload("res://assets/items/shaped_stick.png"),
	"stone_axe": preload("res://assets/items/stone_axe.png"),
	"plait": preload("res://assets/items/plait.png"),
}
const UI_SIZE := 32.0
const CANVAS_SIZE := 128.0
## (canvas size in world pixels, exclusive lower alpha bound in source pixels).
## Keep loot small and resting on the old ground/shadow anchor.
const GROUND_ART := {
	"stick": Vector2(12, 113),
	"stone": Vector2(8, 112),
	"leaves": Vector2(10, 118),
	"log": Vector2(20, 113),
	"chopper": Vector2(10, 117),
	"shaped_stick": Vector2(15, 118),
	"stone_axe": Vector2(16, 118),
	"plait": Vector2(15, 116),
}


static func texture_for(item_id: String) -> Texture2D:
	return TEXTURES.get(item_id)


static func ui_rect(center: Vector2) -> Rect2:
	return Rect2(center - Vector2.ONE * UI_SIZE / 2.0, Vector2.ONE * UI_SIZE)


static func ground_rect(item_id: String, at: Vector2, scale := 1.0) -> Rect2:
	var art: Vector2 = GROUND_ART.get(item_id, Vector2(8, 128))
	var size := art.x * scale
	return Rect2(at - Vector2(size / 2.0, size * art.y / CANVAS_SIZE), Vector2.ONE * size)


## The UI's icon center does not change hit targets or stack-count positions.
static func draw_ui(canvas: CanvasItem, item_id: String, center: Vector2) -> void:
	var texture := texture_for(item_id)
	if texture == null:
		canvas.draw_circle(center, 6.0, Color.MAGENTA)
	else:
		canvas.draw_texture_rect(texture, ui_rect(center), false)


## Draws world loot at its bottom-center ground (or hopping) anchor.
static func draw(canvas: CanvasItem, item_id: String, at: Vector2, scale := 1.0) -> void:
	# GroundItem sets a flattened transform for its shadow immediately before us.
	canvas.draw_set_transform(Vector2.ZERO)
	var texture := texture_for(item_id)
	if texture == null:
		canvas.draw_circle(at + Vector2(0, -3) * scale, 3.0 * scale, Color.MAGENTA)
	else:
		canvas.draw_texture_rect(texture, ground_rect(item_id, at, scale), false)
