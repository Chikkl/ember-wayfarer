class_name HeroArt
extends RefCounted
## Original directional art and four prototype walk cycles.
## The foot anchor stays on the existing player position, collision and Y-sort origin.

const SCALE := 44.0 / 192.0
const ANCHOR := Vector2(128, 224)
const SIZE := Vector2(256, 256)
const POSES := [
	preload("res://assets/environment/d04b/hero_idle_down.png"),
	preload("res://assets/environment/d04b/hero_idle_up.png"),
	preload("res://assets/environment/d04b/hero_idle_left.png"),
	preload("res://assets/environment/d04b/hero_idle_right.png")
]
const WALK_FPS := 6.0
const IDLE_TIME := -1.0
const WALK_DOWN := [
	preload("res://assets/environment/d04b-walk/hero_walk_down_00.png"),
	preload("res://assets/environment/d04b-walk/hero_walk_down_01.png"),
	preload("res://assets/environment/d04b-walk/hero_walk_down_02.png"),
	preload("res://assets/environment/d04b-walk/hero_walk_down_03.png")
]
const WALK_UP := [
	preload("res://assets/environment/d04b-walk/hero_walk_up_00.png"),
	preload("res://assets/environment/d04b-walk/hero_walk_up_01.png"),
	preload("res://assets/environment/d04b-walk/hero_walk_up_02.png"),
	preload("res://assets/environment/d04b-walk/hero_walk_up_03.png")
]
const WALK_LEFT := [
	preload("res://assets/environment/d04b-walk/hero_walk_left_00.png"),
	preload("res://assets/environment/d04b-walk/hero_walk_left_01.png"),
	preload("res://assets/environment/d04b-walk/hero_walk_left_02.png"),
	preload("res://assets/environment/d04b-walk/hero_walk_left_03.png")
]
const WALK_RIGHT := [
	preload("res://assets/environment/d04b-walk/hero_walk_right_00.png"),
	preload("res://assets/environment/d04b-walk/hero_walk_right_01.png"),
	preload("res://assets/environment/d04b-walk/hero_walk_right_02.png"),
	preload("res://assets/environment/d04b-walk/hero_walk_right_03.png")
]
const WALK_CYCLES := [WALK_DOWN, WALK_UP, WALK_LEFT, WALK_RIGHT]
## Conservative visual hull of the directional/step sprites (not a collision shape).
const BODY := Rect2(-10, -31, 22, 32)
const HEAD := Vector2(0, -37)
## Side-step frames have visibly wider boots/arms than the idle art.
const WALK_SIDE_BODY := Rect2(-14, -31, 29, 32)


static func texture_for(direction: int, walk_time := IDLE_TIME) -> Texture2D:
	if walk_time >= 0.0:
		var cycle: Array = WALK_CYCLES[direction]
		return cycle[int(floor(walk_time * WALK_FPS)) % cycle.size()]
	return POSES[direction]


static func next_walk_time(previous: float, walking: bool, delta: float) -> float:
	if not walking:
		return IDLE_TIME
	if previous < 0.0:
		return 0.0
	return fposmod(previous + delta, float(WALK_DOWN.size()) / WALK_FPS)


static func rect() -> Rect2:
	return Rect2(-ANCHOR * SCALE, SIZE * SCALE)
