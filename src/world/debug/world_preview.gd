extends Node
## Developer-only scene; not referenced by Main. Outputs a sampled field strip.

const GROUND := preload("res://src/world/ground.gd")
const SIZE := 192


func _ready() -> void:
	var seed := 29
	var version := WorldField.V4_VERSION
	var output := "user://world-field-preview.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed=") and arg.trim_prefix("--seed=").is_valid_int():
			seed = arg.trim_prefix("--seed=").to_int()
		elif arg == "--world-version=2":
			version = WorldField.V2_VERSION
		elif arg == "--world-version=3":
			version = WorldField.V3_VERSION
		elif arg == "--world-version=4":
			version = WorldField.V4_VERSION
		elif arg == "--world-version=5":
			version = WorldField.V5_VERSION
		elif arg == "--world-version=6":
			version = WorldField.V6_VERSION
		elif arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	var field := WorldField.new(seed, version)
	var image := Image.create_empty(SIZE * 4, SIZE, false, Image.FORMAT_RGB8)
	for y in SIZE:
		for x in SIZE:
			var point := (
				(Vector2(x, y) / (SIZE - 1) * 2.0 - Vector2.ONE)
				* WorldLayout.half_for(
					WorldLayout.V4_VERSION if version >= WorldField.V5_VERSION else version
				)
			)
			var sample := field.sample(point)
			if sample.is_empty():
				push_error("Unsupported field coordinate %s" % point)
				get_tree().quit(1)
				return
			image.set_pixel(x, y, Color(sample.height, sample.height, sample.height))
			image.set_pixel(
				x + SIZE, y, Color(0.13, 0.22, 0.29).lerp(Color(0.65, 0.86, 0.94), sample.moisture)
			)
			image.set_pixel(
				x + SIZE * 2,
				y,
				Color(0.19, 0.38, 0.62).lerp(Color(0.96, 0.68, 0.26), sample.temperature)
			)
			image.set_pixel(x + SIZE * 3, y, GROUND.field_color(sample))
	var error := image.save_png(output)
	if error != OK:
		push_error("Unable to write field preview: %s" % error_string(error))
	else:
		print(
			(
				"world v%d seed %d: height / moisture / temperature / rendered biome → %s"
				% [version, seed, ProjectSettings.globalize_path(output)]
			)
		)
	get_tree().quit(0 if error == OK else 1)
