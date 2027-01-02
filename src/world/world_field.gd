class_name WorldField
extends RefCounted
## Coordinate kernel supporting v2–v6 biome profiles. Every field and random
## draw is keyed by seed,
## domain and signed global coordinates. No mutable PRNG cursor.

const V6_VERSION := 6
const VERSION := V6_VERSION
const V5_VERSION := 5
const V4_VERSION := 4
const V3_VERSION := 3
const V2_VERSION := 2
## Keep the coordinate identity schema fixed across calibrated fields.
const HASH_VERSION := 2
const MACRO_SCALE := 2.6
const LARGE_MACRO_SCALE := 44.0
## Inclusive tested field domain; float32 world positions retain subpixel precision.
const MAX_COORD_PX := 1048576.0
const MASK := 0x7fffffff
const HEIGHT := 101
const MOISTURE := 102
const TEMPERATURE := 103
const CONTINENT := 104
const WARP_X := 105
const WARP_Y := 106
const RIDGE := 107
const SURFACE := 108
const CAMP := 201
const RIVER := 202
const STARTERS := 203
const GROVE := 204
const RESOURCE := 301
const RESOURCE_CLUSTER := 302
const DECOR := 401
const KINDS := ["meadow", "forest", "stone", "heath"]

var seed: int
var version: int
var _macro_scale := 1.0
var _surface: FastNoiseLite
var _height: FastNoiseLite
var _moisture: FastNoiseLite
var _temperature: FastNoiseLite
var _continent: FastNoiseLite
var _warp_x: FastNoiseLite
var _warp_y: FastNoiseLite
var _ridge: FastNoiseLite


func _init(world_seed: int, world_version := VERSION) -> void:
	seed = world_seed
	version = (
		world_version
		if world_version in [V2_VERSION, V3_VERSION, V4_VERSION, V5_VERSION, VERSION]
		else VERSION
	)
	if version >= V3_VERSION:
		_macro_scale = LARGE_MACRO_SCALE if version >= V4_VERSION else MACRO_SCALE
		# Micro relief changes only the tint; it does not feed biome weights.
		_surface = _noise(SURFACE, 0.008, 3, FastNoiseLite.FRACTAL_RIDGED)
	var large := version >= V4_VERSION
	_height = _noise(HEIGHT, 0.0019 / _macro_scale, 2 if large else 4)
	_moisture = _noise(MOISTURE, 0.0021 / _macro_scale, 2 if large else 4)
	_temperature = _noise(TEMPERATURE, 0.0014 / _macro_scale, 2 if large else 3)
	_continent = _noise(CONTINENT, 0.0009 / _macro_scale, 2 if large else 3)
	_warp_x = _noise(WARP_X, 0.0018 / _macro_scale, 2 if large else 3)
	_warp_y = _noise(WARP_Y, 0.0018 / _macro_scale, 2 if large else 3)
	_ridge = _noise(RIDGE, 0.0048 / _macro_scale, 2 if large else 3, FastNoiseLite.FRACTAL_RIDGED)


## All intermediates stay below signed 64-bit; don't use engine hash() or
## call order. Fold high bits too (negative coords and 64-bit seeds matter).
static func _mix(value: int) -> int:
	var h := value & MASK
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & MASK
	h = ((h ^ (h >> 16)) * 0x45d9f3b) & MASK
	return (h ^ (h >> 16)) & MASK


static func _fold(h: int, value: int) -> int:
	h = _mix(h ^ (value & MASK))
	h = _mix(h ^ ((value >> 31) & MASK))
	return _mix(h ^ ((value >> 62) & 3))


static func keyed_hash(world_seed: int, domain: int, x: int, y: int, channel := 0) -> int:
	var h := _fold(0x16ab3e11, HASH_VERSION)
	h = _fold(h, world_seed)
	h = _fold(h, domain)
	h = _fold(h, x)
	h = _fold(h, y)
	return _fold(h, channel)


func unit(domain: int, cell: Vector2i, channel := 0) -> float:
	return float(keyed_hash(seed, domain, cell.x, cell.y, channel)) / 2147483648.0


func _noise(
	domain: int, frequency: float, octaves: int, fractal := FastNoiseLite.FRACTAL_FBM
) -> FastNoiseLite:
	var noise := FastNoiseLite.new()
	noise.seed = keyed_hash(seed, domain, 0, 0)
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = frequency
	noise.fractal_type = fractal
	noise.fractal_octaves = octaves
	noise.fractal_lacunarity = 2.0
	noise.fractal_gain = 0.5
	return noise


## Explicit supported coordinate domain, not the finite playable extent.
## Out-of-domain/nonfinite requests are rejected rather than rounded to an
## unrelated sample or sent to the noise engine at unsafe magnitudes.
static func supports(point: Vector2) -> bool:
	return point.is_finite() and absf(point.x) <= MAX_COORD_PX and absf(point.y) <= MAX_COORD_PX


## Global world pixels, not chunk-local pixels. Height is an environmental
## scalar, not collision/relief. Warp and ridge are independent coherent fields.
func sample(point: Vector2) -> Dictionary:
	if not supports(point):
		return {}
	var warped := (
		point
		+ (
			Vector2(_warp_x.get_noise_2dv(point), _warp_y.get_noise_2dv(point))
			* (180.0 * _macro_scale)
		)
	)
	if not warped.is_finite():
		return {}
	var raw_continent := _continent.get_noise_2dv(warped)
	var raw_ridge := _ridge.get_noise_2dv(warped)
	var raw_height := _height.get_noise_2dv(warped)
	var raw_moisture := _moisture.get_noise_2dv(warped)
	var raw_temperature := _temperature.get_noise_2dv(warped)
	if (
		not Vector4(raw_continent, raw_ridge, raw_height, raw_moisture).is_finite()
		or not is_finite(raw_temperature)
	):
		return {}
	var continental := clampf(0.5 + raw_continent * 0.65, 0.0, 1.0)
	var ridge := clampf(0.5 + raw_ridge * 0.5, 0.0, 1.0)
	var height := clampf(
		0.48 + raw_height * 0.62 + (continental - 0.5) * 0.19 + (ridge - 0.5) * 0.12, 0.0, 1.0
	)
	var moisture := clampf(
		0.52 + raw_moisture * 0.73 - (height - 0.5) * 0.18 - (continental - 0.5) * 0.1, 0.0, 1.0
	)
	var temperature := clampf(
		(
			0.54
			+ raw_temperature * 0.60
			- (height - 0.5) * 0.22
			- absf(point.y) * 0.00005 / _macro_scale
		),
		0.0,
		1.0
	)
	var weights := classify(height, moisture, temperature)
	var best := 0
	for i in range(1, 4):
		if weights[i] > weights[best]:
			best = i
	var result := {
		"height": height,
		"moisture": moisture,
		"temperature": temperature,
		"continentality": continental,
		"ridge": ridge,
		"weights": weights,
		"biome": KINDS[best]
	}
	if _surface != null:
		var raw := _surface.get_noise_2dv(point)
		if not is_finite(raw):
			return {}
		result["surface"] = clampf(0.5 + raw * 0.5, 0.0, 1.0)
	return result


## Shared soft biome membership: render may blend it and resource density may
## weight by it, while the dominant biome picks a plant/ground accent family.
static func classify(height: float, moisture: float, temperature: float) -> Vector4:
	if not Vector3(height, moisture, temperature).is_finite():
		return Vector4.ZERO
	var wet := smoothstep(0.48, 0.67, moisture)
	var high := smoothstep(0.49, 0.68, height)
	var dry := 1.0 - smoothstep(0.32, 0.53, moisture)
	var warm := smoothstep(0.30, 0.62, temperature)
	var meadow := 0.30 + (1.0 - wet) * (1.0 - high) * (1.0 - dry) * 0.60
	var forest := 0.12 + wet * (1.0 - high * 0.65) * 0.95
	var stone := 0.10 + high * 0.98
	var heath := 0.12 + dry * (0.65 + warm * 0.35) * (1.0 - high * 0.5)
	var weights := Vector4(pow(meadow, 4.0), pow(forest, 4.0), pow(stone, 4.0), pow(heath, 4.0))
	return weights / (weights.x + weights.y + weights.z + weights.w)
