extends Node
## Developer-only v3/v4 comparison; not referenced by Main.

const METRIC := preload("res://src/world/debug/biome_scale_metrics.gd")


func _ready() -> void:
	for version in [WorldField.V3_VERSION, WorldField.V4_VERSION]:
		var started := Time.get_ticks_msec()
		print(
			(
				"v%d metrics: %s (%d ms)"
				% [
					version,
					METRIC.large_profile_summary(METRIC.SEEDS, version),
					Time.get_ticks_msec() - started
				]
			)
		)
	get_tree().quit()
