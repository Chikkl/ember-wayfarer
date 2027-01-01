class_name FirstTrail
extends Node2D
## A small, authored route layered onto the seeded forest. The ford is always
## open; only the marked bridge site can remove the shortcut's water barrier.

const REEDS := preload("res://assets/environment/biome/bank_reeds.png")
const BANK_MOSS := preload("res://assets/environment/biome/bank_moss_twigs.png")
const GROUP := "first_trail"
const BRIDGE := "trail_bridge"
const RIVER := Rect2(256, -576, 64, 1152)
const FORD := Rect2(256, 256, 64, 64)
const SITE := Rect2(224, 0, 128, 64)
const CROSSING := Rect2(256, 0, 64, 64)
const PATHS := [
	Rect2(176, 12, 208, 40),
	Rect2(176, 12, 40, 296),
	Rect2(176, 268, 208, 40),
	Rect2(344, 12, 40, 296),
	Rect2(344, 12, 176, 40),
]
const GROVE := Rect2(384, -96, 224, 224)
const GROVE_NODES := {
	"tree":
	[
		Vector2(420, -64),
		Vector2(492, -60),
		Vector2(570, -64),
		Vector2(432, 102),
		Vector2(515, 104),
		Vector2(583, 88)
	],
	"bush": [Vector2(402, -8), Vector2(550, -8), Vector2(460, 78)],
	"ground_stone": [Vector2(460, -24), Vector2(560, 35)],
	"ground_stick": [Vector2(414, 78), Vector2(480, 66)],
}

var _gate: CollisionShape2D
var _open := false
var _gate_body: StaticBody2D


func _ready() -> void:
	add_to_group(GROUP)
	_add_water(Rect2(256, -576, 64, 576))
	_gate_body = _add_water(CROSSING)
	_gate = _gate_body.get_child(0)
	_add_water(Rect2(256, 64, 64, 192))
	_add_water(Rect2(256, 320, 64, 256))


func _add_water(rect: Rect2) -> StaticBody2D:
	var body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = rect.size
	shape.shape = rectangle
	shape.position = rect.get_center()
	body.add_child(shape)
	add_child(body)
	return body


func _physics_process(_delta: float) -> void:
	var next := bridge_complete()
	if next == _open:
		return
	_open = next
	_gate.set_deferred("disabled", _open)
	queue_redraw()


func bridge_complete() -> bool:
	for building: Building in get_tree().get_nodes_in_group(Building.BUILDINGS_GROUP):
		if (
			building.item_id == BRIDGE
			and not building.is_blueprint
			and not building.is_queued_for_deletion()
		):
			return building.footprint().is_equal_approx(SITE)
	return false


func gate_rid() -> RID:
	return _gate_body.get_rid()


## The bridge is a fixed crossing, not a way to place a building in any water.
static func placement_allowed(rect: Rect2, recipe: String) -> bool:
	if recipe == BRIDGE:
		return rect.is_equal_approx(SITE)
	if rect.intersects(RIVER) or rect.intersects(SITE):
		return false
	for path: Rect2 in PATHS:
		if rect.intersects(path):
			return false
	return true


## The dry, protected path on the bank nearest the player; never land materials
## in the water when a completed or unfinished crossing is removed.
static func refund_spot(player_at: Vector2, pile_index: int) -> Vector2:
	var x := SITE.position.x - 8.0 if player_at.x < SITE.get_center().x else SITE.end.x + 8.0
	var y := clampf(SITE.get_center().y - 12.0 + 12.0 * pile_index, 20.0, 44.0)
	return Vector2(x, y)


## Keep the authored paths, water and grove placements clear of random nodes.
static func reserved(point: Vector2) -> bool:
	if RIVER.grow(12).has_point(point) or SITE.grow(16).has_point(point):
		return true
	for path: Rect2 in PATHS:
		if path.grow(12).has_point(point):
			return true
	return false


func _draw() -> void:
	# The protected path geometry remains unchanged. Visually it is worn ground,
	# not a bright prescribed corridor; both sides lead away into the landscape.
	var routes := [
		[Vector2(122, 54), Vector2(180, 34), Vector2(218, 29), Vector2(244, 36)],
		[Vector2(196, 30), Vector2(186, 114), Vector2(200, 190), Vector2(194, 286)],
		[Vector2(194, 286), Vector2(246, 289), Vector2(328, 287), Vector2(362, 283)],
		[Vector2(362, 285), Vector2(371, 186), Vector2(356, 98), Vector2(364, 33)],
		[Vector2(332, 33), Vector2(364, 33), Vector2(412, 27), Vector2(480, 36), Vector2(540, 58)],
		[Vector2(400, 29), Vector2(436, -2), Vector2(482, -38)],
	]
	for route: Array in routes:
		var points := PackedVector2Array(route)
		draw_polyline(points, Color("969364"), 29, true)
		draw_polyline(points, Color("aaa173"), 20, true)
	# Irregular silt and reeds on dry land; the water boundary stays readable.
	var rng := RandomNumberGenerator.new()
	rng.seed = 72
	for y in range(-562, 570, 18):
		var left := Vector2(RIVER.position.x - rng.randf_range(4, 12), y)
		var right := Vector2(RIVER.end.x + rng.randf_range(4, 12), y)
		draw_circle(left, rng.randf_range(8, 14), Color("b2a57a"))
		draw_circle(right, rng.randf_range(8, 14), Color("b2a57a"))
		if (y + 562) % 54 == 0 and not (y >= -10 and y <= 74) and not (y >= 246 and y <= 330):
			draw_texture_rect(
				REEDS, Rect2(left - Vector2(64, 112) * 0.20, Vector2(128, 128) * 0.20), false
			)
			draw_texture_rect(
				BANK_MOSS, Rect2(right - Vector2(64, 112) * 0.22, Vector2(128, 128) * 0.22), false
			)
		if not (y >= -10 and y <= 74) and not (y >= 246 and y <= 330):
			for i in 3:
				draw_line(
					left + Vector2(i * 2, 1), left + Vector2(i * 3 - 3, -8), Color("697a49"), 1.5
				)
				draw_line(
					right + Vector2(i * 2, 1), right + Vector2(i * 3 - 3, -8), Color("697a49"), 1.5
				)
	draw_rect(RIVER, Color("5d8984"))
	draw_rect(RIVER.grow_individual(-10, 0, -10, 0), Color("537e7d"))
	for y in range(-560, 576, 38):
		draw_line(Vector2(265, y), Vector2(299, y + 6), Color("83aaa0"), 1.5, true)
	draw_rect(FORD, Color("a9b29b"))
	for i in 5:
		draw_circle(Vector2(262 + 13 * i, 283 + (i % 2) * 7), 7, Color("c5c6ab"))
	if _open:
		draw_rect(SITE, Color("664931"))
		for i in 16:
			draw_rect(Rect2(226 + 8 * i, 4, 6, 56), Color("ba9b69"))
	else:
		# Remnants of old bridge posts, no glowing quest marker or destination sign.
		for x in [224, 352]:
			for y in [4, 60]:
				draw_circle(Vector2(x, y), 5, Color("664931"))
				draw_circle(Vector2(x - 1, y - 1), 2, Color("b49b6a"))
	_sign(Vector2(180, 246), "Брод →")
	_sign(Vector2(360, 246), "← Брод")


func _sign(at: Vector2, label: String) -> void:
	draw_line(at + Vector2(0, -21), at + Vector2(0, 10), Color("664931"), 5)
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var plate := Rect2(at + Vector2(-4, -26), Vector2(width + 8, 22))
	draw_rect(plate, Color("483d2a"))
	draw_string(
		font, at + Vector2(0, -10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("f5e1b5")
	)
