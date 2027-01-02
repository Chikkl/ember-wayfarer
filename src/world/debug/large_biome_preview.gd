extends Node
## Developer-only actual dominant biome maps for the same three seeds.
## First two rows use identical world-coordinate scale (central 2560px); the
## final row uses full v4 extent so the viewer can see outer biome diversity.

const GROUND := preload("res://src/world/ground.gd")
const SEEDS := [7, 29, 81]
const SIZE := 192
const GUTTER := 8


func _ready() -> void:
	var output := "user://large-biome-preview.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	var image := Image.create_empty(
		SIZE * 3 + GUTTER * 2, SIZE * 3 + GUTTER * 2, false, Image.FORMAT_RGB8
	)
	image.fill(Color("42423a"))
	for row in 3:
		var version := WorldField.V3_VERSION if row == 0 else WorldField.V4_VERSION
		var half := WorldLayout.LARGE_HALF if row == 2 else WorldLayout.HALF
		for column in SEEDS.size():
			var field := WorldField.new(SEEDS[column], version)
			for y in SIZE:
				for x in SIZE:
					var point := (Vector2(x + 0.5, y + 0.5) / SIZE * 2.0 - Vector2.ONE) * half
					var sample := field.sample(point)
					var color: Color = GROUND.PALETTE[sample.biome][0]
					image.set_pixel(column * (SIZE + GUTTER) + x, row * (SIZE + GUTTER) + y, color)
			if row == 2:
				# Central v3 extent at the v4 full-map scale (same coordinates).
				var inset := floori(SIZE * (1.0 - WorldLayout.HALF / half) / 2.0)
				var width := SIZE - inset * 2
				var origin := Vector2i(
					column * (SIZE + GUTTER) + inset, row * (SIZE + GUTTER) + inset
				)
				image.fill_rect(Rect2i(origin, Vector2i(width, 1)), Color.WHITE)
				image.fill_rect(
					Rect2i(origin + Vector2i(0, width - 1), Vector2i(width, 1)), Color.WHITE
				)
				image.fill_rect(Rect2i(origin, Vector2i(1, width)), Color.WHITE)
				image.fill_rect(
					Rect2i(origin + Vector2i(width - 1, 0), Vector2i(1, width)), Color.WHITE
				)
	var error := image.save_png(output)
	if error != OK:
		push_error("Unable to write comparison: %s" % error_string(error))
	else:
		print("large biome preview: v3 central, v4 central, v4 full; seeds 7,29,81: ", output)
	get_tree().quit(0 if error == OK else 1)
