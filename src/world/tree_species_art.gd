class_name TreeSpeciesArt
extends RefCounted
## N02 visual-only species selection and exact alpha-derived crown geometry.
## Existing resource descriptor, physics origin, durability and RNG are untouched.

const FALLBACK := "original"
const BROADLEAF := "broadleaf"
const CONIFER := "conifer"
## Independent visual domain; 401 is decor and 402 is organic surface patches.
const DOMAIN := 403
const ANCHOR := Vector2(256, 464)
const SOURCE_SIZE := Vector2(512, 512)
const SCALE := 0.25
const BASE_RADIUS := 20.0
const FALLBACK_CHANCE := 0.12
## (meadow, forest, stone, heath) soft membership weights for conifer.
const CONIFER_WEIGHTS := Vector4(0.20, 0.55, 0.74, 0.35)
const TEXTURES := {
	"broadleaf_trunk": preload("res://assets/environment/n02-trees/broadleaf_trunk.png"),
	"broadleaf_crown": preload("res://assets/environment/n02-trees/broadleaf_crown.png"),
	"conifer_trunk": preload("res://assets/environment/n02-trees/conifer_trunk.png"),
	"conifer_crown": preload("res://assets/environment/n02-trees/conifer_crown.png")
}
const CROWN_ALPHA_RECTS := {BROADLEAF: Rect2(48, 24, 416, 256), CONIFER: Rect2(128, 16, 256, 360)}
## Exact alpha16 hulls in source coordinates, from the original painted crown.
const BROADLEAF_HULL := [
	Vector2(48, 179),
	Vector2(49, 173),
	Vector2(60, 149),
	Vector2(62, 145),
	Vector2(105, 88),
	Vector2(107, 86),
	Vector2(125, 71),
	Vector2(180, 41),
	Vector2(183, 40),
	Vector2(235, 24),
	Vector2(249, 24),
	Vector2(287, 27),
	Vector2(355, 54),
	Vector2(357, 55),
	Vector2(411, 95),
	Vector2(431, 112),
	Vector2(434, 115),
	Vector2(437, 121),
	Vector2(460, 184),
	Vector2(464, 196),
	Vector2(464, 200),
	Vector2(462, 207),
	Vector2(442, 233),
	Vector2(337, 274),
	Vector2(249, 280),
	Vector2(245, 280),
	Vector2(108, 269),
	Vector2(106, 268),
	Vector2(59, 239),
	Vector2(58, 238),
	Vector2(48, 224)
]

const CONIFER_HULL := [
	Vector2(128, 306),
	Vector2(131, 290),
	Vector2(190, 127),
	Vector2(202, 99),
	Vector2(245, 18),
	Vector2(247, 16),
	Vector2(250, 16),
	Vector2(252, 18),
	Vector2(293, 85),
	Vector2(312, 123),
	Vector2(364, 235),
	Vector2(384, 296),
	Vector2(384, 299),
	Vector2(382, 315),
	Vector2(371, 353),
	Vector2(369, 354),
	Vector2(323, 372),
	Vector2(276, 374),
	Vector2(204, 376),
	Vector2(202, 376),
	Vector2(140, 342),
	Vector2(135, 332),
	Vector2(128, 308)
]


## Only at node materialization, keyed by immutable original descriptor origin.
## Signed quantization stays safely inside int32 throughout the field domain.
static func choose(field: WorldField, point: Vector2) -> String:
	if field == null or field.version < WorldField.V5_VERSION:
		return FALLBACK
	var sample := field.sample(point)
	if sample.is_empty():
		return FALLBACK
	return choose_weighted(field.seed, point, sample.weights)


static func choose_weighted(seed: int, point: Vector2, weights: Vector4) -> String:
	if not point.is_finite() or not weights.is_finite():
		return FALLBACK
	if absf(point.x) > WorldField.MAX_COORD_PX or absf(point.y) > WorldField.MAX_COORD_PX:
		return FALLBACK
	var cell := Vector2i(floori(point.x * 16.0), floori(point.y * 16.0))
	var fallback_roll := float(WorldField.keyed_hash(seed, DOMAIN, cell.x, cell.y)) / 2147483648.0
	if fallback_roll < FALLBACK_CHANCE:
		return FALLBACK
	var species_roll := float(WorldField.keyed_hash(seed, DOMAIN, cell.x, cell.y, 1)) / 2147483648.0
	return CONIFER if species_roll < weights.dot(CONIFER_WEIGHTS) else BROADLEAF


static func species_scale(radius: float) -> float:
	return SCALE * radius / BASE_RADIUS


static func texture_rect(radius: float) -> Rect2:
	var scale := species_scale(radius)
	return Rect2(-ANCHOR * scale, SOURCE_SIZE * scale)


static func crown_bounds(species: String, radius: float) -> Rect2:
	var alpha: Rect2 = CROWN_ALPHA_RECTS[species]
	var scale := species_scale(radius)
	return Rect2((alpha.position - ANCHOR) * scale, alpha.size * scale)


static func crown_polygon(species: String, radius: float) -> PackedVector2Array:
	var polygon := PackedVector2Array()
	var hull := BROADLEAF_HULL if species == BROADLEAF else CONIFER_HULL
	var rect := texture_rect(radius)
	for p: Vector2 in hull:
		polygon.append(rect.position + p * species_scale(radius))
	return polygon


static func draw(canvas: CanvasItem, species: String, radius: float, crown_alpha: float) -> void:
	var rect := texture_rect(radius)
	canvas.draw_texture_rect(TEXTURES[species + "_trunk"], rect, false)
	canvas.draw_texture_rect(TEXTURES[species + "_crown"], rect, false, Color(1, 1, 1, crown_alpha))
