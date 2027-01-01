extends Node2D
## Seeded, non-colliding terrain paint under the world. The layout determines
## biomes; a private visual RNG adds accents without consuming gameplay draws.

const SIZE_TILES := 120
const TERRAIN_STEP := 16
const BASE := Color("82965a")
const PALETTE := {
	"meadow": [Color("8c9d60"), Color("a0ab72"), Color("6f854e")],
	"forest": [Color("687d4d"), Color("748552"), Color("4d6745")],
	"stone": [Color("a29b78"), Color("b9b08d"), Color("89866d")],
	"heath": [Color("a0a16b"), Color("b2aa77"), Color("888b53")],
}

# Original transparent 128px art by the project art agent; anchor (64,112).
const MEADOW_GRASS := preload("res://assets/environment/biome/meadow_grass.png")
const MEADOW_FLOWERS := preload("res://assets/environment/biome/meadow_flowers.png")
const DECOR := {
	"meadow": [[MEADOW_GRASS, 0.2115], [MEADOW_FLOWERS, 0.2178]],
	"forest":
	[
		[preload("res://assets/environment/biome/forest_fern.png"), 0.2692],
		[preload("res://assets/environment/biome/forest_bush.png"), 0.2885],
		[preload("res://assets/environment/biome/forest_leaf_litter.png"), 0.25]
	],
	"stone": [[preload("res://assets/environment/biome/rocky_moss_stones.png"), 0.2885]],
	"heath": [[MEADOW_FLOWERS, 0.2178], [MEADOW_GRASS, 0.2115]],
}

var layout: WorldLayout
var _terrain: ImageTexture
var _decoration: Array[Dictionary] = []


func setup(world_layout: WorldLayout) -> void:
	layout = world_layout
	_terrain = null
	_decoration.clear()
	if layout.field != null:
		_bake_terrain()
		for chunk in WorldLayout.finite_chunks():
			_decoration.append_array(layout.decor_chunk(chunk))
	queue_redraw()


func _draw() -> void:
	var half := SIZE_TILES * Units.TILE_PX / 2.0
	draw_rect(Rect2(-half, -half, half * 2.0, half * 2.0), BASE)
	if layout == null:
		return
	if layout.field != null:
		_draw_coordinate_world(half)
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = layout.seed ^ 0xAEA184
	for region in layout.regions:
		_paint_region(region, rng)
	# Muted clearing: it is still ordinary, completely buildable ground.
	var clear := _oval(layout.camp, Vector2(102, 78), rng)
	draw_colored_polygon(clear, Color("9da16a"))
	for i in 12:
		var p := layout.camp + Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(25, 82)
		draw_circle(p, rng.randf_range(1.0, 3.0), Color("b0a777"))
	for i in 480:
		var point := Vector2(rng.randf_range(-half, half), rng.randf_range(-half, half))
		if point.distance_to(layout.camp) > 85 and not layout.reserved(point):
			_accent(point, layout.biome_at(point), rng)


## Sample a coarse global lattice once. Linear filtering interpolates the soft
## biome palette; no per-frame terrain sampling or per-cell hard tile edges.
func _bake_terrain() -> void:
	var half := SIZE_TILES * Units.TILE_PX / 2.0
	var count := ceili(half * 2.0 / TERRAIN_STEP) + 1
	var image := Image.create_empty(count, count, false, Image.FORMAT_RGB8)
	for y in count:
		for x in count:
			var point := Vector2(-half + x * TERRAIN_STEP, -half + y * TERRAIN_STEP)
			var sample := layout.field.sample(point)
			if sample.is_empty():
				push_error("Unable to sample playable terrain at %s" % point)
				return
			image.set_pixel(x, y, field_color(sample))
	_terrain = ImageTexture.create_from_image(image)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR


static func field_color(sample: Dictionary) -> Color:
	if not sample.has("weights") or not sample.has("ridge"):
		return Color.TRANSPARENT
	var weights: Vector4 = sample.weights
	var surface := float(sample.get("surface", sample.ridge))
	if not weights.is_finite() or weights.length_squared() <= 0.0 or not is_finite(surface):
		return Color.TRANSPARENT
	var color := Color(0, 0, 0, 0)
	for i in 4:
		var palette: Array = PALETTE[WorldField.KINDS[i]]
		var base: Color = palette[0]
		var shade: Color = palette[1] if surface >= 0.5 else palette[2]
		base = base.lerp(shade, absf(surface - 0.5) * 0.35)
		color += base * weights[i]
	color.a = 1.0
	return color


func _draw_coordinate_world(half: float) -> void:
	if _terrain == null:
		return
	# Texel centers coincide with the global sample lattice, not chunk origins.
	var edge := half + TERRAIN_STEP / 2.0
	draw_texture_rect(_terrain, Rect2(-edge, -edge, edge * 2, edge * 2), false)
	# Soft, purely visual clearing preserves the same buildable starter space.
	draw_circle(layout.camp, 96.0, Color(0.65, 0.62, 0.36, 0.12))
	draw_circle(layout.camp, 72.0, Color(0.65, 0.62, 0.36, 0.15))
	for entry in _decoration:
		var rng := RandomNumberGenerator.new()
		rng.seed = entry.seed
		_accent(entry.point, entry.kind, rng)
		if float(entry.variant) < 0.62:
			_draw_decor(entry.point, entry.kind, rng)


func _paint_region(region: Dictionary, rng: RandomNumberGenerator) -> void:
	var kind: String = region.kind
	var colors: Array = PALETTE[kind]
	var polygon: PackedVector2Array = region.polygon
	var center: Vector2 = region.center
	# Layer broad irregular contours instead of sharply edged tile rectangles.
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for point: Vector2 in polygon:
		outer.append(center + (point - center) * 1.08)
		inner.append(center + (point - center) * 0.79)
	draw_colored_polygon(outer, Color(colors[0], 0.36))
	draw_colored_polygon(polygon, colors[0])
	draw_colored_polygon(inner, Color(colors[1], 0.35))
	# Small patches of the same family soften the contour and give local texture.
	for i in 38:
		var point := center + Vector2.from_angle(rng.randf_range(0, TAU)) * rng.randf_range(12, 210)
		if not Geometry2D.is_point_in_polygon(point, polygon) or layout.reserved(point):
			continue
		var width := rng.randf_range(7, 24)
		var patch := _oval(point, Vector2(width, width * rng.randf_range(0.35, 0.7)), rng)
		draw_colored_polygon(patch, Color(colors[2], rng.randf_range(0.12, 0.28)))
		_accent(point, kind, rng)
		if rng.randf() < 0.48 and layout.decor_allowed(point):
			_draw_decor(point, kind, rng)


func _draw_decor(point: Vector2, kind: String, rng: RandomNumberGenerator) -> void:
	var choices: Array = DECOR[kind]
	var entry: Array = choices[rng.randi_range(0, choices.size() - 1)]
	var scale := float(entry[1]) * rng.randf_range(0.65, 0.95)
	var rect := Rect2(point - Vector2(64, 112) * scale, Vector2(128, 128) * scale)
	draw_texture_rect(entry[0], rect, false, Color(1, 1, 1, 0.84))


func _accent(point: Vector2, kind: String, rng: RandomNumberGenerator) -> void:
	var size := rng.randf_range(3.0, 8.0)
	match kind:
		"stone":
			# Flat broken gravel, visibly distinct from collectible stone nodes.
			var pebbles := _oval(point, Vector2(size, size * 0.40), rng)
			draw_colored_polygon(pebbles, Color("8c856d"))
			draw_line(
				point + Vector2(-size * 0.5, -1),
				point + Vector2(size * 0.4, -2),
				Color("c4b998"),
				1
			)
		"forest":
			draw_line(point - Vector2(size, 1), point + Vector2(size, 2), Color("506547"), 1.7)
			for i in 3:
				var p := point + Vector2(i * 3 - 3, 0)
				draw_line(p, p + Vector2(-2, -size), Color("8d9b60"), 1.3)
		"heath":
			for i in 3:
				var p := point + Vector2(i * 3 - 3, rng.randf_range(-3, 3))
				draw_line(p + Vector2(0, 3), p, Color("78844f"), 1)
				draw_circle(p, 1.3, Color("d6c789"))
		_:
			for i in 3:
				var p := point + Vector2(i * 3 - 3, 0)
				draw_line(p, p + Vector2(i - 1, -size * 0.7), Color("71864e"), 1.2)


static func _oval(
	center: Vector2, radii: Vector2, rng: RandomNumberGenerator
) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in 12:
		points.append(
			center + Vector2.from_angle(i * TAU / 12.0) * radii * rng.randf_range(0.8, 1.2)
		)
	return points


## Pairs of points for the lines between tiles of a [param size_tiles] square field
## centered on the origin: tile edges lie on multiples of [param tile_px].
static func grid_lines(size_tiles: int, tile_px: float) -> PackedVector2Array:
	var half := size_tiles * tile_px / 2.0
	var points := PackedVector2Array()
	for i in size_tiles + 1:
		var offset := -half + i * tile_px
		points.append_array([Vector2(offset, -half), Vector2(offset, half)])
		points.append_array([Vector2(-half, offset), Vector2(half, offset)])
	return points
