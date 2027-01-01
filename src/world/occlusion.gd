class_name Occlusion
extends RefCounted
## Pure geometry and fade rules for covers drawn above the hero by Y-sort.

## Visual parameters, not gameplay: both covers reach one third opacity.
const FADED_ALPHA := 0.3
const FADE_IN_SPEED := 10.0
const FADE_OUT_SPEED := 5.0


static func next_alpha(alpha: float, covered: bool, delta: float) -> float:
	var target := FADED_ALPHA if covered else 1.0
	var speed := FADE_IN_SPEED if covered else FADE_OUT_SPEED
	return move_toward(alpha, target, speed * delta)


## Equal Y is resolved by sibling draw order, as in the World Y-sort.
static func draws_over(cover: Node2D, hero: Node2D) -> bool:
	if not is_instance_valid(hero) or not hero.is_visible_in_tree():
		return false
	if hero.global_position.y == cover.global_position.y:
		return cover.get_index() > hero.get_index()
	return hero.global_position.y < cover.global_position.y


static func circle_rect(center: Vector2, radius: float, rect: Rect2) -> bool:
	var closest := center.clamp(rect.position, rect.end)
	return center.distance_squared_to(closest) < radius * radius


static func circle_polygon(center: Vector2, radius: float, polygon: PackedVector2Array) -> bool:
	if polygon.size() < 3:
		return false
	if Geometry2D.is_point_in_polygon(center, polygon):
		return true
	for i in polygon.size():
		var closest := Geometry2D.get_closest_point_to_segment(
			center, polygon[i], polygon[(i + 1) % polygon.size()]
		)
		if center.distance_squared_to(closest) < radius * radius:
			return true
	return false


static func rect_polygon(rect: Rect2, polygon: PackedVector2Array) -> bool:
	if polygon.size() < 3:
		return false
	var corners := PackedVector2Array(
		[
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			rect.end,
			Vector2(rect.position.x, rect.end.y)
		]
	)
	return not Geometry2D.intersect_polygons(corners, polygon).is_empty()


## Covers and the hero in step 1 share the unscaled World coordinate system.
static func covers_circle(hero: Player, center: Vector2, radius: float) -> bool:
	var relative := center - hero.global_position
	if relative.distance_squared_to(hero.visual_head()) < pow(radius + Player.HEAD_RADIUS, 2):
		return true
	if circle_rect(relative, radius, hero.visual_body()):
		return true
	return hero.has_visible_bundle() and circle_rect(relative, radius, Player.BUNDLE_RECT)


static func covers_polygon(hero: Player, polygon: PackedVector2Array) -> bool:
	var relative := PackedVector2Array()
	for point in polygon:
		relative.append(point - hero.global_position)
	if circle_polygon(hero.visual_head(), Player.HEAD_RADIUS, relative):
		return true
	if rect_polygon(hero.visual_body(), relative):
		return true
	return hero.has_visible_bundle() and rect_polygon(Player.BUNDLE_RECT, relative)


## Split a convex cover at the visual base line; both halves share the seam.
static func at_height(polygon: PackedVector2Array, y: float, upper: bool) -> PackedVector2Array:
	var result := PackedVector2Array()
	for i in polygon.size():
		var a := polygon[i]
		var b := polygon[(i + 1) % polygon.size()]
		var a_inside := a.y <= y if upper else a.y >= y
		var b_inside := b.y <= y if upper else b.y >= y
		if a_inside:
			result.append(a)
		if a_inside != b_inside:
			result.append(a.lerp(b, (y - a.y) / (b.y - a.y)))
	return result
