class_name LegacyWorldLayout
extends RefCounted
## Finite seeded terrain/resource plan. Visual decoration uses a separate RNG.
## Seed 7 retains the authored playtest positions and crossing for old takes.

const LEGACY_SEED := 7
const HALF := 40.0 * Units.TILE_PX
const KINDS := ["meadow", "forest", "stone", "heath"]
const NODE_COUNTS := {"tree": 70, "bush": 45, "ground_stick": 60, "ground_stone": 40}
const GROWING := ["tree", "bush"]
const DENSITY := {
	"meadow": {"tree": 0.45, "bush": 0.95, "ground_stick": 0.75, "ground_stone": 0.6},
	"forest": {"tree": 1.0, "bush": 0.9, "ground_stick": 1.0, "ground_stone": 0.45},
	"stone": {"tree": 0.24, "bush": 0.38, "ground_stick": 0.55, "ground_stone": 1.0},
	"heath": {"tree": 0.48, "bush": 1.0, "ground_stick": 0.8, "ground_stone": 0.75},
}

var seed: int
var camp := Vector2.ZERO
var river := false
var regions: Array[Dictionary] = []
var nodes: Array[Dictionary] = []


func _init(world_seed: int) -> void:
	seed = world_seed
	var rng := RandomNumberGenerator.new()
	rng.seed = seed ^ 0x26AC27
	river = seed == LEGACY_SEED or rng.randi_range(0, 2) == 0
	if seed != LEGACY_SEED:
		var tile_x := rng.randi_range(-20, 20)
		if river:
			# Enough room for the entire starter ring on dry land on either bank.
			tile_x = (
				rng.randi_range(-20, -8) if rng.randi_range(0, 1) == 0 else rng.randi_range(28, 29)
			)
		camp = Vector2(tile_x, rng.randi_range(-18, 18)) * Units.TILE_PX
	_make_regions(rng)
	var resources := RandomNumberGenerator.new()
	resources.seed = seed if seed == LEGACY_SEED else seed ^ 0x786ED2
	if seed == LEGACY_SEED:
		_legacy_nodes(resources)
	else:
		_new_nodes(resources)


func _make_regions(rng: RandomNumberGenerator) -> void:
	# Broad local patches are independently useful directions, not target markers.
	var angle := rng.randf_range(0.0, TAU)
	for i in 12:
		var kind: String = KINDS[(i + rng.randi_range(0, 3)) % KINDS.size()]
		var center := Vector2(rng.randf_range(-HALF, HALF), rng.randf_range(-HALF, HALF))
		var radius := Vector2(rng.randf_range(160, 310), rng.randf_range(130, 250))
		if i < 4:
			kind = KINDS[i]
			center = camp + Vector2.from_angle(angle + TAU * i / 4.0) * rng.randf_range(210, 330)
			radius = Vector2(rng.randf_range(150, 210), rng.randf_range(110, 175))
		# Local regions are drawn last, hence their density takes priority, too.
		var polygon := PackedVector2Array()
		for j in 24:
			var radial := Vector2.from_angle(TAU * j / 24.0)
			polygon.append(center + radial * radius * rng.randf_range(0.82, 1.18))
		var region := {"kind": kind, "center": center, "polygon": polygon}
		if i < 4:
			regions.append(region)
		else:
			regions.push_front(region)


func biome_at(point: Vector2) -> String:
	for i in range(regions.size() - 1, -1, -1):
		if Geometry2D.is_point_in_polygon(point, regions[i].polygon):
			return regions[i].kind
	return "meadow"


func reserved(point: Vector2) -> bool:
	return river and (FirstTrail.reserved(point) or FirstTrail.GROVE.has_point(point))


## Larger visual accents never overlap the camp, corridor or interactive nodes.
func decor_allowed(point: Vector2) -> bool:
	return point.distance_to(camp) > 112.0 and not reserved(point) and _spaced(point)


func _legacy_nodes(rng: RandomNumberGenerator) -> void:
	# Same RNG draws and skipped positions as the published first-trail build.
	for kind: String in NODE_COUNTS:
		var limit := int(NODE_COUNTS[kind])
		var placed := 0
		while placed < limit:
			var point := Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * HALF
			if point.distance_to(camp) < _clearing(kind):
				continue
			placed += 1
			if not reserved(point):
				_add(kind, point)
	_grove()


func _new_nodes(rng: RandomNumberGenerator) -> void:
	# Guaranteed reachable basic ingredients, no grant or exclusive biome loot.
	var rotation := rng.randf_range(0.0, TAU)
	for i in 8:
		var offset := Vector2.from_angle(rotation + TAU * i / 8.0) * 112.0
		_add("ground_stone" if i % 2 == 0 else "ground_stick", camp + offset)
	for i in 6:
		var offset := Vector2.from_angle(rotation + TAU * i / 6.0) * 288.0
		_add("tree" if i % 2 == 0 else "bush", camp + offset)
	for kind: String in NODE_COUNTS:
		var placed := 0
		for attempt in int(NODE_COUNTS[kind]) * 12:
			if placed >= int(NODE_COUNTS[kind]):
				break
			var point := Vector2(rng.randf_range(-HALF, HALF), rng.randf_range(-HALF, HALF))
			if point.distance_to(camp) < maxf(_clearing(kind), 90.0) or reserved(point):
				continue
			if rng.randf() > float(DENSITY[biome_at(point)][kind]) or not _spaced(point):
				continue
			_add(kind, point)
			placed += 1
	if river:
		_grove()


func _grove() -> void:
	for kind: String in FirstTrail.GROVE_NODES:
		for point: Vector2 in FirstTrail.GROVE_NODES[kind]:
			_add(kind, point)


func _add(kind: String, point: Vector2) -> void:
	nodes.append({"kind": kind, "point": point})


func _spaced(point: Vector2) -> bool:
	for node in nodes:
		if point.distance_squared_to(node.point) < 28.0 * 28.0:
			return false
	return true


static func _clearing(kind: String) -> float:
	return (8.0 if kind in GROWING else 1.5) * Units.TILE_PX
