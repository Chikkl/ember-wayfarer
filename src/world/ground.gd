extends Node2D
## Seeded, non-colliding terrain paint under the world. The layout determines
## biomes; a private visual RNG adds accents without consuming gameplay draws.

const SIZE_TILES := 120
const TERRAIN_STEP := 16
const PATCH_SHADER := preload("res://src/world/organic_patch.gdshader")
const D04_SHADER := preload("res://src/world/d04_ground.gdshader")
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


## Resident per-chunk draw commands: renderer culls distant CanvasItems. Only
## the currently approached chunks are baked; old ones remain intact.
class TerrainChunk:
	extends Node2D

	var texture: ImageTexture
	var weights: ImageTexture

	func _draw() -> void:
		# Texel centers are global lattice samples, including both shared edges.
		# Half-texel crop makes the two adjacent textures meet at the same sample.
		var span := float(WorldLayout.CHUNK_PX) / TERRAIN_STEP
		draw_texture_rect_region(
			texture,
			Rect2(Vector2.ZERO, Vector2.ONE * WorldLayout.CHUNK_PX),
			Rect2(Vector2(0.5, 0.5), Vector2.ONE * span),
			Color.WHITE,
			false,
			false
		)


## Each patch layer only draws pixels owned by its chunk, including fragments
## of independently selected organic patches anchored in a neighboring cell.
class PatchChunk:
	extends Node2D

	var entries: Array[Dictionary]
	var textures: Dictionary
	var weights: ImageTexture

	func _draw() -> void:
		for entry in entries:
			var texture: Texture2D = textures[entry.kind][entry.variant]
			var source: Rect2 = entry.uv
			source.position *= texture.get_size()
			source.size *= texture.get_size()
			var rect: Rect2 = entry.rect
			rect.position -= position
			draw_texture_rect_region(
				texture, rect, source, _style(entry.kind_index, entry.opacity), false, false
			)

	## One-hot channel flags are immune to RGB color-space conversion.
	static func _style(kind: int, opacity: float) -> Color:
		return Color(float(kind == 0), float(kind == 1), float(kind == 2), opacity)


## Decals have their own CanvasItems, above every terrain texture but below
## the world. Their sprites can extend across chunk boundaries without clipping.
class DecorChunk:
	extends Node2D

	var chunk: Vector2i
	var entries: Array[Dictionary]
	var landmark: Dictionary = {}

	func _draw() -> void:
		var ground = get_parent().get_parent()
		if not landmark.is_empty():
			var rect: Rect2 = landmark.rect
			rect.position -= position
			draw_texture_rect(LandmarkArt.TEXTURES[landmark.kind], rect, false)
		for entry in entries:
			var rng := RandomNumberGenerator.new()
			rng.seed = entry.seed
			# Small local polygon coordinates avoid distant-world triangulation
			# precision loss; the CanvasItem carries the global chunk position.
			var point := Vector2(entry.point) - position
			ground._accent(point, entry.kind, rng, self)
			if float(entry.variant) < 0.62:
				ground._draw_decor(point, entry.kind, rng, self)


## Only the ordinary Main scene enables the D04 prototype in V5. Bare Ground
## remains the original renderer and may be configured with synthetic test art.
@export var use_d04_materials := false
@export var organic_patch_textures: Dictionary = {}
var layout: WorldLayout
var _d04_active := false
var _terrain: ImageTexture
var _decoration: Array[Dictionary] = []
var _terrain_chunks: Dictionary = {}
var _terrain_root: Node2D
var _patch_root: Node2D
var _patch_chunks: Dictionary = {}
var _patch_textures: Dictionary = {}
var _patch_variants: Dictionary = {}
var _decor_root: Node2D
var _decor_order: Array[Vector2i] = []


func setup(world_layout: WorldLayout) -> void:
	layout = world_layout
	_d04_active = use_d04_materials and layout.version >= OrganicPatches.WORLD_VERSION
	_terrain = null
	_decoration.clear()
	for root in [_terrain_root, _patch_root, _decor_root]:
		if is_instance_valid(root):
			remove_child(root)
			root.queue_free()
	_terrain_root = null
	_patch_root = null
	_patch_chunks.clear()
	_patch_textures.clear()
	_patch_variants.clear()
	_decor_root = null
	_terrain_chunks.clear()
	_decor_order.clear()
	if layout.version >= WorldLayout.V4_VERSION:
		# Equal z-index keeps both under FirstTrail/World. Scene tree order
		# guarantees that every opaque terrain texture is drawn before any decal.
		_terrain_root = Node2D.new()
		_terrain_root.name = "TerrainChunks"
		add_child(_terrain_root)
		if layout.version >= OrganicPatches.WORLD_VERSION:
			var production := _d04_active and organic_patch_textures.is_empty()
			var config := D04GroundMaterial.PATCHES if production else organic_patch_textures
			_patch_textures = OrganicPatches.valid_textures(config)
			_patch_variants = (
				D04GroundMaterial.patch_profiles(_patch_textures)
				if production
				else OrganicPatches.variant_sizes(_patch_textures)
			)
			if not _patch_variants.is_empty():
				_patch_root = Node2D.new()
				_patch_root.name = "PatchChunks"
				add_child(_patch_root)
		_decor_root = Node2D.new()
		_decor_root.name = "DecorChunks"
		add_child(_decor_root)
	elif layout.field != null:
		_bake_terrain()
		for chunk in WorldLayout.finite_chunks(layout.version):
			_decoration.append_array(layout.decor_chunk(chunk))
	queue_redraw()


func _draw() -> void:
	# V5 uses only actual generated terrain, not a giant fallback rectangle.
	if layout != null and layout.version >= WorldLayout.V5_VERSION:
		return
	var half := (
		layout.half
		if layout != null and layout.version >= WorldLayout.V4_VERSION
		else SIZE_TILES * Units.TILE_PX / 2.0
	)
	draw_rect(Rect2(-half, -half, half * 2.0, half * 2.0), BASE)
	if layout == null:
		return
	if layout.field != null:
		if layout.version < WorldLayout.V4_VERSION:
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


## Bake a small texture and its decoration exactly once. No whole-map noise
## pass or whole-world draw list is required at startup for v4.
func materialize_chunk(chunk: Vector2i) -> void:
	if _terrain_chunks.has(chunk) or not layout._chunk_in_world(chunk):
		return
	var count := ceili(float(WorldLayout.CHUNK_PX) / TERRAIN_STEP) + 1
	var image := Image.create_empty(count, count, false, Image.FORMAT_RGB8)
	var weights: Image
	if _d04_active or is_instance_valid(_patch_root):
		weights = Image.create_empty(count, count, false, Image.FORMAT_RGBA8)
	var start := Vector2(chunk) * WorldLayout.CHUNK_PX
	for y in count:
		for x in count:
			var point := start + Vector2(x, y) * TERRAIN_STEP
			var sample := layout.field.sample(point)
			var color := d04_field_color(sample) if _d04_active else field_color(sample)
			var clearing := 1.0 - smoothstep(56.0, 100.0, point.distance_to(layout.camp))
			if _d04_active:
				image.set_pixel(x, y, color.lerp(Color("ad9058"), clearing * 0.12))
			else:
				image.set_pixel(x, y, color.lerp(Color("a6a16c"), clearing * 0.18))
			if weights != null:
				weights.set_pixel(x, y, OrganicPatches.weight_color(sample))
	var layer := TerrainChunk.new()
	layer.texture = ImageTexture.create_from_image(image)
	layer.position = start
	layer.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_terrain_chunks[chunk] = layer
	_terrain_root.add_child(layer)
	if weights != null:
		var membership := ImageTexture.create_from_image(weights)
		if _d04_active:
			layer.weights = membership
			_set_d04_material(layer)
		if is_instance_valid(_patch_root):
			_materialize_patches(chunk, start, membership)
	var decals := DecorChunk.new()
	decals.chunk = chunk
	decals.position = start
	decals.entries = layout.decor_chunk(chunk)
	decals.landmark = LandmarkArt.entry_for_chunk(layout, chunk, decals.entries)
	# One binary insertion per newly materialized chunk; no per-frame sort.
	# Stable row-major order also resolves decal overlap across neighboring edges.
	var index := _decor_order.bsearch_custom(chunk, _chunk_before)
	_decor_order.insert(index, chunk)
	_decor_root.add_child(decals)
	_decor_root.move_child(decals, index)


func _set_d04_material(layer: TerrainChunk) -> void:
	var shader_material := ShaderMaterial.new()
	shader_material.shader = D04_SHADER
	shader_material.set_shader_parameter("biome_weights", layer.weights)
	shader_material.set_shader_parameter("meadow_detail", D04GroundMaterial.MEADOW_BASE)
	shader_material.set_shader_parameter("forest_detail", D04GroundMaterial.FOREST_BASE)
	shader_material.set_shader_parameter("stone_detail", D04GroundMaterial.STONE_BASE)
	shader_material.set_shader_parameter("heath_detail", D04GroundMaterial.HEATH_BASE)
	shader_material.set_shader_parameter("meadow_mean", D04GroundMaterial.MEADOW_MEAN)
	shader_material.set_shader_parameter("forest_mean", D04GroundMaterial.FOREST_MEAN)
	shader_material.set_shader_parameter("stone_mean", D04GroundMaterial.STONE_MEAN)
	shader_material.set_shader_parameter("heath_mean", D04GroundMaterial.HEATH_MEAN)
	shader_material.set_shader_parameter("forest_phase", D04GroundMaterial.FOREST_PHASE)
	shader_material.set_shader_parameter("stone_phase", D04GroundMaterial.STONE_PHASE)
	shader_material.set_shader_parameter("heath_phase", D04GroundMaterial.HEATH_PHASE)
	shader_material.set_shader_parameter("period_px", D04GroundMaterial.PERIOD)
	shader_material.set_shader_parameter("detail_strength", D04GroundMaterial.STRENGTH)
	layer.material = shader_material


func _materialize_patches(chunk: Vector2i, start: Vector2, weights: ImageTexture) -> void:
	var patches := PatchChunk.new()
	patches.position = start
	patches.entries = OrganicPatches.entries_for_chunk(layout, chunk, _patch_variants)
	patches.textures = _patch_textures
	patches.weights = weights
	patches.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var shader_material := ShaderMaterial.new()
	shader_material.shader = PATCH_SHADER
	shader_material.set_shader_parameter("biome_weights", patches.weights)
	shader_material.set_shader_parameter("chunk_origin", start)
	shader_material.set_shader_parameter("lattice_step", float(TERRAIN_STEP))
	shader_material.set_shader_parameter("lattice_size", float(weights.get_width()))
	patches.material = shader_material
	_patch_chunks[chunk] = patches
	_patch_root.add_child(patches)


## Retire the paired visual CanvasItems immediately from the scene tree. Texture
## resources are released with their nodes; no permanent visited-terrain cache.
func unmaterialize_chunk(chunk: Vector2i) -> void:
	if not _terrain_chunks.has(chunk):
		return
	var terrain: Node2D = _terrain_chunks[chunk]
	_terrain_chunks.erase(chunk)
	_terrain_root.remove_child(terrain)
	terrain.queue_free()
	if _patch_chunks.has(chunk):
		var patches: Node2D = _patch_chunks[chunk]
		_patch_chunks.erase(chunk)
		_patch_root.remove_child(patches)
		patches.queue_free()
	var index := _decor_order.bsearch_custom(chunk, _chunk_before)
	if index < _decor_order.size() and _decor_order[index] == chunk:
		_decor_order.remove_at(index)
		var decals := _decor_root.get_child(index)
		_decor_root.remove_child(decals)
		decals.queue_free()


static func _chunk_before(a: Vector2i, b: Vector2i) -> bool:
	return a.y < b.y or (a.y == b.y and a.x < b.x)


func materialized_chunk_count() -> int:
	return _terrain_chunks.size()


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


## V5 art only. All four bases start from their measured material means,
## with restrained globally deterministic ridge/surface shade.
static func d04_field_color(sample: Dictionary) -> Color:
	if not sample.has("weights") or not sample.has("ridge"):
		return Color.TRANSPARENT
	var weights: Vector4 = sample.weights
	var ridge := float(sample.ridge)
	var surface := float(sample.get("surface", ridge))
	if (
		not weights.is_finite()
		or weights.length_squared() <= 0.0
		or not is_finite(surface)
		or not is_finite(ridge)
	):
		return Color.TRANSPARENT
	var shade := 1.0 + (ridge - 0.5) * 0.08 + (surface - 0.5) * 0.10
	var mean := (
		(
			D04GroundMaterial.MEADOW_MEAN * weights.x
			+ D04GroundMaterial.FOREST_MEAN * weights.y
			+ D04GroundMaterial.STONE_MEAN * weights.z
			+ D04GroundMaterial.HEATH_MEAN * weights.w
		)
		* shade
	)
	return Color(mean.x, mean.y, mean.z)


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


func _draw_decor(
	point: Vector2, kind: String, rng: RandomNumberGenerator, canvas: CanvasItem = null
) -> void:
	if canvas == null:
		canvas = self
	var choices: Array = DECOR[kind]
	var entry: Array = choices[rng.randi_range(0, choices.size() - 1)]
	var scale := float(entry[1]) * rng.randf_range(0.65, 0.95)
	var rect := Rect2(point - Vector2(64, 112) * scale, Vector2(128, 128) * scale)
	canvas.draw_texture_rect(entry[0], rect, false, Color(1, 1, 1, 0.84))


func _accent(
	point: Vector2, kind: String, rng: RandomNumberGenerator, canvas: CanvasItem = null
) -> void:
	if canvas == null:
		canvas = self
	var size := rng.randf_range(3.0, 8.0)
	match kind:
		"stone":
			# Flat broken gravel, visibly distinct from collectible stone nodes.
			var pebbles := _oval(point, Vector2(size, size * 0.40), rng)
			canvas.draw_colored_polygon(pebbles, Color("8c856d"))
			canvas.draw_line(
				point + Vector2(-size * 0.5, -1),
				point + Vector2(size * 0.4, -2),
				Color("c4b998"),
				1
			)
		"forest":
			canvas.draw_line(
				point - Vector2(size, 1), point + Vector2(size, 2), Color("506547"), 1.7
			)
			for i in 3:
				var p := point + Vector2(i * 3 - 3, 0)
				canvas.draw_line(p, p + Vector2(-2, -size), Color("8d9b60"), 1.3)
		"heath":
			for i in 3:
				var p := point + Vector2(i * 3 - 3, rng.randf_range(-3, 3))
				canvas.draw_line(p + Vector2(0, 3), p, Color("78844f"), 1)
				canvas.draw_circle(p, 1.3, Color("d6c789"))
		_:
			for i in 3:
				var p := point + Vector2(i * 3 - 3, 0)
				canvas.draw_line(p, p + Vector2(i - 1, -size * 0.7), Color("71864e"), 1.2)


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
