extends Node
## Developer-only before/after dominant biome map of exactly the same seeds.
## Top row v2, bottom row v3, same world pixels (no camera/map scaling).

const GROUND := preload("res://src/world/ground.gd")
const METRIC := preload("res://src/world/debug/biome_scale_metrics.gd")
const SEEDS := [7, 29, 81]
const SIZE := 192
const GUTTER := 8


func _ready() -> void:
	var output := "user://world-biome-scale.png"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	var image := Image.create_empty(
		SIZE * SEEDS.size() + GUTTER * (SEEDS.size() - 1),
		SIZE * 2 + GUTTER,
		false,
		Image.FORMAT_RGB8
	)
	image.fill(Color("42423a"))
	for row in 2:
		var version := WorldField.V2_VERSION if row == 0 else WorldField.V3_VERSION
		for column in SEEDS.size():
			var samples := METRIC.grid(SEEDS[column], version, SIZE)
			for y in SIZE:
				for x in SIZE:
					var index := samples[y * SIZE + x]
					var color := (
						Color.MAGENTA if index < 0 else GROUND.PALETTE[WorldField.KINDS[index]][0]
						as Color
					)
					image.set_pixel(column * (SIZE + GUTTER) + x, row * (SIZE + GUTTER) + y, color)
	var error := image.save_png(output)
	if error != OK:
		push_error("Unable to write comparison: %s" % error_string(error))
		get_tree().quit(1)
		return
	print(
		(
			"comparison: columns seeds 7,29,81; top v2, bottom v3 → %s"
			% ProjectSettings.globalize_path(output)
		)
	)
	for version in [WorldField.V2_VERSION, WorldField.V3_VERSION]:
		print("v%d metrics: %s" % [version, METRIC.aggregate(METRIC.SEEDS, version)])
	get_tree().quit()
