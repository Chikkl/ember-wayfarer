class_name FirstTrail
extends Node2D
## A small, authored route layered onto the seeded forest. The ford is always
## open; only the marked bridge site can remove the shortcut's water barrier.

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
	for path: Rect2 in PATHS:
		draw_rect(path, Color("a69a67"))
	draw_rect(RIVER.grow_individual(5, 0, 5, 0), Color("756f51"))
	draw_rect(RIVER, Color("52828a"))
	for y in range(-560, 576, 38):
		draw_line(Vector2(265, y), Vector2(299, y + 6), Color("79a6a4"), 2)
	draw_rect(FORD, Color("9da99a"))
	for i in 4:
		draw_circle(Vector2(265 + 15 * i, 283 + (i % 2) * 7), 7, Color("c5c6ab"))
	if _open:
		draw_rect(SITE, Color("664931"))
		for i in 16:
			draw_rect(Rect2(226 + 8 * i, 4, 6, 56), Color("ba9b69"))
	else:
		draw_rect(SITE, Color(0.9, 0.8, 0.57, 0.75), false, 2)
		for x in [224, 352]:
			for y in [4, 60]:
				draw_circle(Vector2(x, y), 5, Color("664931"))
	_sign(Vector2(176, -38), "Мостик →")
	_sign(Vector2(176, -11), "Брод ↓")
	_sign(Vector2(394, -38), "Старая тропа")
	_sign(Vector2(394, -11), "Роща →")
	_sign(Vector2(180, 246), "Брод →")


func _sign(at: Vector2, label: String) -> void:
	draw_line(at + Vector2(0, -21), at + Vector2(0, 10), Color("664931"), 5)
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	var plate := Rect2(at + Vector2(-4, -26), Vector2(width + 8, 22))
	draw_rect(plate, Color("483d2a"))
	draw_string(
		font, at + Vector2(0, -10), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("f5e1b5")
	)
