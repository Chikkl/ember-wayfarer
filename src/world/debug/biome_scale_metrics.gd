extends RefCounted
## Deterministic dominant-biome metric, shared by diagnostic and regression tests.
## Old v2/v3 profiles use 32px cells; v4 uses 128px to bound the diagnostic.

const SEEDS := [0, 1, 3, 7, 12, 17, 29, 42, 81, 99, 123, 1002]
const STEP := 32


static func grid(seed: int, version: int, side: int) -> PackedInt32Array:
	var field := WorldField.new(seed, version)
	var result := PackedInt32Array()
	var half := WorldLayout.half_for(
		WorldLayout.V4_VERSION if version >= WorldLayout.V5_VERSION else version
	)
	var spacing := half * 2.0 / side
	for y in side:
		for x in side:
			var point := Vector2(-half, -half) + Vector2(x + 0.5, y + 0.5) * spacing
			result.append(WorldField.KINDS.find(field.sample(point).get("biome", "")))
	return result


static func measure(seed: int, version: int) -> Dictionary:
	var step := 128 if version >= WorldLayout.V4_VERSION else STEP
	var half := WorldLayout.half_for(
		WorldLayout.V4_VERSION if version >= WorldLayout.V5_VERSION else version
	)
	var side := floori(half * 2.0 / step)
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
					runs.append(length * step)
					transitions += 1
					length = 1
					previous = value
			runs.append(length * step)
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


## Straight field-only routes from the real spawn point. Terrain/physics may
## deflect actual walking; the finite extent caps the distance. Use 32px probes
## for both versions, not the macro-map diagnostic's coarser v4 step.
static func spawn_routes(layout: WorldLayout) -> Array[int]:
	var routes: Array[int] = []
	var origin := layout.camp + Vector2(36, 44)
	var biome := layout.biome_at(origin)
	for angle in 16:
		var unit := Vector2.from_angle(TAU * angle / 16.0)
		var distance := 0
		for offset in range(32, 8193, 32):
			var point := origin + unit * offset
			if not layout._in_world(point) or layout.biome_at(point) != biome:
				break
			distance = offset
		routes.append(distance)
	return routes


## Count both profiles in the exact same 2560px central area. In v4 its
## surrounding chunks are larger than the old playable area: filter positions.
static func central_density(layout: WorldLayout) -> Dictionary:
	var result := {"decor": 0, "tree": 0, "bush": 0, "ground_stick": 0, "ground_stone": 0}
	var bounds := Rect2(-Vector2.ONE * WorldLayout.HALF, Vector2.ONE * WorldLayout.HALF * 2.0)
	for chunk in WorldLayout.finite_chunks(WorldLayout.V3_VERSION):
		for node in layout.resource_chunk(chunk):
			if bounds.has_point(node.point):
				result[node.kind] += 1
		for entry in layout.decor_chunk(chunk):
			if bounds.has_point(entry.point):
				result.decor += 1
	return result


static func large_profile_summary(seeds: Array, version: int) -> Dictionary:
	var runs := []
	var routes := []
	var seeds_with_30 := 0
	var count_30 := 0
	var density := {"decor": 0, "tree": 0, "bush": 0, "ground_stick": 0, "ground_stone": 0}
	var per_seed := []
	for seed in seeds:
		var layout := WorldLayout.new(int(seed), version, false)
		var result := measure(int(seed), version)
		var line_lengths := spawn_routes(layout)
		var longest: int = line_lengths.max()
		if longest >= 3840:
			seeds_with_30 += 1
		for length in line_lengths:
			if length >= 3840:
				count_30 += 1
		routes.append_array(line_lengths)
		runs.append_array(result.runs)
		var local := central_density(layout)
		for key in density:
			density[key] += local[key]
		per_seed.append({"seed": seed, "kinds": result.kinds.size(), "max_spawn_run_px": longest})
	runs.sort()
	routes.sort()
	var total := 0.0
	for length in runs:
		total += length
	return {
		"median_run_px": runs[floori(runs.size() / 2.0)],
		"mean_run_px": total / runs.size(),
		"median_spawn_run_px": routes[floori(routes.size() / 2.0)],
		"seeds_with_30s_route": seeds_with_30,
		"spawn_directions_30s": count_30,
		"density": density,
		"per_seed": per_seed
	}
