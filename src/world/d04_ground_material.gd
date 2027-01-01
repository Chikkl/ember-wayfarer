class_name D04GroundMaterial
extends RefCounted
## Original D04 art inputs. Only the V5 Main scene opts into this prototype.
## Source means and canvas widths are verified against the asset manifest.

const PERIOD := 192.0
const STRENGTH := 0.66
const MEADOW_MEAN := Vector3(148.710, 118.269, 49.479) / 255.0
const FOREST_MEAN := Vector3(118.199, 103.960, 49.039) / 255.0
const STONE_MEAN := Vector3(146.165, 132.063, 100.052) / 255.0
const HEATH_MEAN := Vector3(165.672, 144.411, 82.417) / 255.0
const FOREST_PHASE := Vector2(103, 59)
const STONE_PHASE := Vector2(199, 149)
const HEATH_PHASE := Vector2(51, 211)
const MEADOW_BASE := preload("res://assets/environment/d04/meadow_base_512.png")
const FOREST_BASE := preload("res://assets/environment/d04/woodland_base_512.png")
const STONE_BASE := preload("res://assets/environment/d04/rocky_base_512.png")
const HEATH_BASE := preload("res://assets/environment/d04/heath_base_512.png")
const PATCHES := {
	"meadow":
	[
		preload("res://assets/environment/d04/meadow_earth_wide.png"),
		preload("res://assets/environment/d04/meadow_earth_broken.png"),
		preload("res://assets/environment/d04/meadow_grass_moss_patch.png"),
	],
	"forest":
	[
		preload("res://assets/environment/d04/woodland_leaf_humus.png"),
		preload("res://assets/environment/d04/woodland_earth_broken.png"),
		preload("res://assets/environment/d04/woodland_moss_patch.png"),
	],
	"stone":
	[
		preload("res://assets/environment/d04/rocky_mineral_patch.png"),
		preload("res://assets/environment/d04/rocky_earth_broken.png"),
		preload("res://assets/environment/d04/rocky_interstitial_moss.png"),
	],
	"heath":
	[
		preload("res://assets/environment/d04/heath_fissured_earth.png"),
		preload("res://assets/environment/d04/heath_straw_earth.png"),
		preload("res://assets/environment/d04/heath_sparse_grass.png"),
	],
}
# Artist's visible-width ranges divided by the visible alpha width/canvas width
# (per-source alpha bounds), rounded to world pixels.
const WIDTHS := {
	"meadow": [Vector2(127, 196), Vector2(90, 171), Vector2(106, 177)],
	"forest": [Vector2(119, 193), Vector2(86, 171), Vector2(106, 177)],
	"stone": [Vector2(154, 249), Vector2(121, 240), Vector2(146, 244)],
	"heath": [Vector2(158, 256), Vector2(117, 232), Vector2(135, 224)],
}


static func patch_profiles(textures: Dictionary) -> Dictionary:
	var profiles := {}
	for kind: String in textures:
		var entries: Array[Dictionary] = []
		for i in textures[kind].size():
			var texture: Texture2D = textures[kind][i]
			(
				entries
				. append(
					{
						"size": Vector2i(texture.get_size()),
						"width": WIDTHS[kind][i],
						"opacity": Vector2(0.8, 1.0),
						"avoid_reserved": true,
					}
				)
			)
		profiles[kind] = entries
	return profiles
