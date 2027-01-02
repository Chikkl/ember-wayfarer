class_name VegetationArt
extends RefCounted
## Original V5 vegetation art. The canopy and trunk are separate: only the
## canopy fades, and its visual hull derives from the actual alpha silhouette.

const TEXTURES := {
	"tree_trunk": preload("res://assets/environment/d04c-vegetation/tree_trunk.png"),
	"tree_crown": preload("res://assets/environment/d04c-vegetation/tree_crown.png"),
	"bush_full": preload("res://assets/environment/d04c-vegetation/bush_full.png"),
	"bush_partial": preload("res://assets/environment/d04c-vegetation/bush_partial.png"),
	"bush_depleted": preload("res://assets/environment/d04c-vegetation/bush_depleted.png"),
	"stump": preload("res://assets/environment/d04c-vegetation/stump.png"),
}
const SCALES := {
	"tree_trunk": 51.0 / 94.0,
	"tree_crown": 77.0 / 104.0,
	"bush_full": 32.0 / 104.0,
	"bush_partial": 25.0 / 104.0,
	"bush_depleted": 22.0 / 104.0,
	"stump": 17.0 / 104.0
}
const BASE_ANCHOR := Vector2(64, 112)
const CROWN_ANCHOR := Vector2(64, 64)
const CROWN_ALPHA_RECT := Rect2(12, 24, 104, 81)
## Convex hull of all alpha>=16 pixel corners in tree_crown.png. Same source
## coordinates and scale as the texture, conservative across gaps in foliage.
const CROWN_HULL := [
	Vector2(12, 72),
	Vector2(15, 61),
	Vector2(16, 58),
	Vector2(19, 52),
	Vector2(33, 36),
	Vector2(39, 30),
	Vector2(55, 24),
	Vector2(79, 24),
	Vector2(81, 25),
	Vector2(100, 39),
	Vector2(112, 50),
	Vector2(116, 59),
	Vector2(116, 67),
	Vector2(112, 88),
	Vector2(91, 99),
	Vector2(84, 102),
	Vector2(72, 105),
	Vector2(69, 105),
	Vector2(39, 99),
	Vector2(29, 95),
	Vector2(19, 87),
	Vector2(12, 78)
]


static func tree_scale(radius: float) -> float:
	return radius / 20.0


static func crown_center(radius: float) -> Vector2:
	return Vector2(0, -64) * tree_scale(radius)


static func texture_rect(id: String, radius := 20.0) -> Rect2:
	var is_tree := id in ["tree_trunk", "tree_crown"]
	var scale: float = SCALES[id] * (tree_scale(radius) if is_tree else 1.0)
	var anchor := CROWN_ANCHOR if id == "tree_crown" else BASE_ANCHOR
	var offset := crown_center(radius) if id == "tree_crown" else Vector2.ZERO
	return Rect2(offset - anchor * scale, Vector2.ONE * 128.0 * scale)


static func crown_bounds(radius: float) -> Rect2:
	var scale: float = SCALES.tree_crown * tree_scale(radius)
	return Rect2(
		crown_center(radius) + (CROWN_ALPHA_RECT.position - CROWN_ANCHOR) * scale,
		CROWN_ALPHA_RECT.size * scale
	)


static func crown_polygon(radius: float) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	var rect := texture_rect("tree_crown", radius)
	for p: Vector2 in CROWN_HULL:
		polygon.append(rect.position + p * rect.size.x / 128.0)
	return polygon


static func bush_id(hits_left: float, hits: float) -> String:
	if hits_left <= 0.0:
		return "bush_depleted"
	return "bush_full" if hits_left >= hits else "bush_partial"


static func draw(canvas: CanvasItem, id: String, radius := 20.0, alpha := 1.0) -> void:
	canvas.draw_texture_rect(TEXTURES[id], texture_rect(id, radius), false, Color(1, 1, 1, alpha))
