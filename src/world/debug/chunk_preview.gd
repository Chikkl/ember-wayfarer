extends Node
## Developer-only single-chunk inspection, plus east and south shared edges.
## Ground colors, resource and decor positions are queried independently of Main.

const GROUND := preload("res://src/world/ground.gd")
const STEP := 16
const SIZE := WorldLayout.CHUNK_PX
const COLORS := {
	"tree": Color("234620"),
	"bush": Color("418b3d"),
	"ground_stick": Color("754922"),
	"ground_stone": Color("dde0d3")
}


func _ready() -> void:
	var seed := 29
	var version := WorldLayout.VERSION
	var chunk := Vector2i.ZERO
	var output := "user://chunk-preview.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed=") and arg.trim_prefix("--seed=").is_valid_int():
			seed = arg.trim_prefix("--seed=").to_int()
		elif arg.begins_with("--world-version="):
			version = arg.trim_prefix("--world-version=").to_int()
		elif arg.begins_with("--chunk="):
			var parts := arg.trim_prefix("--chunk=").split(",")
			if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
				push_error("Use --chunk=x,y with signed integer coordinates")
				get_tree().quit(1)
				return
			if (
				parts[0].to_int() < -10000
				or parts[0].to_int() > 10000
				or parts[1].to_int() < -10000
				or parts[1].to_int() > 10000
			):
				push_error("Chunk coordinate out of preview domain")
				get_tree().quit(1)
				return
			chunk = Vector2i(parts[0].to_int(), parts[1].to_int())
		elif arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	if (
		version
		not in [
			WorldLayout.V2_VERSION,
			WorldLayout.V3_VERSION,
			WorldLayout.V4_VERSION,
			WorldLayout.V5_VERSION,
			WorldLayout.VERSION
		]
	):
		push_error("Use a coordinate profile, version 2, 3, 4 or 5")
		get_tree().quit(1)
		return
	var layout := WorldLayout.new(seed, version, false)
	if not layout._chunk_in_world(chunk):
		push_error("Chunk outside finite test bounds")
		get_tree().quit(1)
		return
	var image := Image.create_empty(SIZE * 2, SIZE * 2, false, Image.FORMAT_RGB8)
	image.fill(Color("272d30"))
	var grids := {}
	for offset in [Vector2i.ZERO, Vector2i(1, 0), Vector2i(0, 1), Vector2i.ONE]:
		var current: Vector2i = chunk + offset
		if not layout._chunk_in_world(current):
			continue
		var samples := layout.terrain_grid(current, STEP)
		grids[offset] = samples
		_draw_chunk(image, Vector2i(offset) * SIZE, layout, current, samples)
	var edge_equal := true
	var count := floori(float(SIZE) / STEP) + 1
	for i in count:
		if grids.has(Vector2i(1, 0)):
			edge_equal = (
				edge_equal
				and grids[Vector2i.ZERO][i * count + count - 1] == grids[Vector2i(1, 0)][i * count]
			)
		if grids.has(Vector2i(0, 1)):
			edge_equal = (
				edge_equal
				and grids[Vector2i.ZERO][(count - 1) * count + i] == grids[Vector2i(0, 1)][i]
			)
	print("chunk preview shared edges exactly equal: ", edge_equal)
	var error := image.save_png(output)
	if error != OK or not edge_equal:
		push_error("Chunk preview failed: %s" % error_string(error))
	get_tree().quit(0 if error == OK and edge_equal else 1)


func _draw_chunk(
	image: Image, at: Vector2i, layout: WorldLayout, chunk: Vector2i, samples: Array
) -> void:
	var count := floori(float(SIZE) / STEP) + 1
	var patch := Image.create_empty(count, count, false, Image.FORMAT_RGB8)
	for y in count:
		for x in count:
			patch.set_pixel(x, y, GROUND.field_color(samples[y * count + x]))
	patch.resize(SIZE, SIZE, Image.INTERPOLATE_BILINEAR)
	image.blit_rect(patch, Rect2i(Vector2i.ZERO, Vector2i(SIZE, SIZE)), at)
	var origin := Vector2(chunk) * SIZE
	var resources := layout.resource_chunk(chunk)
	var decor := layout.decor_chunk(chunk)
	for entry in decor:
		var point := at + Vector2i(entry.point - origin)
		_mark(image, point, 2, Color("e8ba72"))
	for entry in resources:
		var point := at + Vector2i(entry.point - origin)
		_mark(image, point, 5, COLORS[entry.kind])
		assert(WorldLayout.chunk_for(entry.point) == chunk)
	print(
		(
			"chunk %s: %d resources, %d decor, %d terrain samples"
			% [chunk, resources.size(), decor.size(), samples.size()]
		)
	)


func _mark(image: Image, point: Vector2i, radius: int, color: Color) -> void:
	for y in range(-radius, radius + 1):
		for x in range(-radius, radius + 1):
			var at := point + Vector2i(x, y)
			if (
				x * x + y * y <= radius * radius
				and Rect2i(Vector2i.ZERO, image.get_size()).has_point(at)
			):
				image.set_pixelv(at, color)
