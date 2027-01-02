extends Node
## Paired diagnostic: each profile queries the exact same 432 signed chunks.

const SEEDS := [7, 29, 99, 123, 257, 512, 1024, 2027, 4096, 65535, 99821, 3206458436]
const AXES := [-56, -34, -12, 12, 34, 56]


func _ready() -> void:
	var version := 5
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--world-version="):
			version = arg.trim_prefix("--world-version=").to_int()
	var rows := {}
	for biome in WorldLayout.KINDS:
		rows[biome] = {
			"chunks": 0, "core_chunks": 0, "counts": [0, 0, 0, 0], "core_counts": [0, 0, 0, 0]
		}
	var snapshots := {}
	for seed in SEEDS:
		var layout := WorldLayout.new(seed, version, false)
		for y in AXES:
			for x in AXES:
				var chunk := Vector2i(x, y)
				var center := Vector2(chunk) * WorldLayout.CHUNK_PX + Vector2.ONE * 256.0
				var sample := layout.field.sample(center)
				var row: Dictionary = rows[sample.biome]
				var core: bool = sample.weights[WorldLayout.KINDS.find(sample.biome)] >= 0.60
				row.chunks += 1
				if core:
					row.core_chunks += 1
				for entry in layout.resource_chunk(chunk):
					var index := WorldLayout.RESOURCE_KINDS.find(entry.kind)
					row.counts[index] += 1
					if core:
						row.core_counts[index] += 1
		var entries := []
		for chunk in [
			Vector2i(-25, 3),
			Vector2i(0, 0),
			Vector2i(24, -4),
			Vector2i(-2048, 0),
			Vector2i(2047, 0)
		]:
			entries.append(layout.resource_chunk(chunk))
		snapshots[str(seed)] = var_to_str(entries).sha256_text()
	print(JSON.stringify({"version": version, "rows": rows, "snapshots": snapshots}))
	get_tree().quit()
