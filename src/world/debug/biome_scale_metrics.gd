extends RefCounted
## Deterministic dominant-biome metric, shared by diagnostic and regression tests.
## Sample the same finite map lattice across versions; count both axes equally.

const SEEDS := [0, 1, 3, 7, 12, 17, 29, 42, 81, 99, 123, 1002]
const STEP := 32


static func grid(seed: int, version: int, side: int) -> PackedInt32Array:
	var field := WorldField.new(seed, version)
	var result := PackedInt32Array()
	var spacing := WorldLayout.HALF * 2.0 / side
	for y in side:
		for x in side:
			var point := (
				Vector2(-WorldLayout.HALF, -WorldLayout.HALF) + Vector2(x + 0.5, y + 0.5) * spacing
			)
			result.append(WorldField.KINDS.find(field.sample(point).get("biome", "")))
	return result


static func measure(seed: int, version: int) -> Dictionary:
	var side := floori(WorldLayout.HALF * 2.0 / STEP)
	var samples := grid(seed, version, side)
	var runs: Array[int] = []
	var transitions := 0
	var kinds := {}
	for value in samples:
		kinds[value] = true
	for axis in 2:
		for line in side:
			var previous := samples[line * side if axis == 0 else line]
			var length := 1
			for offset in range(1, side):
				var value := samples[line * side + offset if axis == 0 else offset * side + line]
				if value == previous:
					length += 1
				else:
					runs.append(length * STEP)
					transitions += 1
					length = 1
					previous = value
			runs.append(length * STEP)
	return {
		"transitions": transitions,
		"runs": runs,
		"kinds": kinds.keys(),
		"largest_fraction": float(_largest_component(samples, side)) / samples.size()
	}


## Four-neighbor connected area, not color similarity or diagonal pinholes.
static func _largest_component(samples: PackedInt32Array, side: int) -> int:
	var visited := PackedByteArray()
	visited.resize(samples.size())
	var largest := 0
	for i in samples.size():
		if visited[i] != 0:
			continue
		var queue: Array[int] = [i]
		visited[i] = 1
		var cursor := 0
		while cursor < queue.size():
			var index := queue[cursor]
			cursor += 1
			var x := index % side
			var y := floori(float(index) / side)
			for direction in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var point: Vector2i = Vector2i(x, y) + direction
				if point.x < 0 or point.y < 0 or point.x >= side or point.y >= side:
					continue
				var neighbor := point.y * side + point.x
				if visited[neighbor] == 0 and samples[neighbor] == samples[index]:
					visited[neighbor] = 1
					queue.append(neighbor)
		largest = maxi(largest, queue.size())
	return largest


static func aggregate(seeds: Array, version: int) -> Dictionary:
	var transitions := 0
	var runs: Array[int] = []
	var largest_sum := 0.0
	var kinds := {}
	var per_seed := []
	for seed in seeds:
		var result := measure(int(seed), version)
		transitions += int(result.transitions)
		runs.append_array(result.runs)
		largest_sum += float(result.largest_fraction)
		for kind in result.kinds:
			kinds[kind] = true
		per_seed.append(
			{
				"seed": seed,
				"transitions": result.transitions,
				"largest_fraction": result.largest_fraction,
				"kinds": result.kinds.size()
			}
		)
	runs.sort()
	var total := 0
	for length in runs:
		total += length
	return {
		"transitions": transitions,
		"median_run_px": runs[floori(float(runs.size()) / 2.0)],
		"mean_run_px": float(total) / runs.size(),
		"largest_fraction_mean": largest_sum / seeds.size(),
		"kinds": kinds.size(),
		"per_seed": per_seed
	}
