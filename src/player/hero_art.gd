class_name HeroArt
extends RefCounted
## Original directional art, including one prototype walk cycle.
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
## Conservative visual hull of the directional/step sprites (not a collision shape).
const BODY := Rect2(-10, -31, 22, 32)
const HEAD := Vector2(0, -37)


static func texture_for(direction: int, walk_time := IDLE_TIME) -> Texture2D:
	# Facing.DOWN is 0; all other facings currently have idle art only.
	if direction == 0 and walk_time >= 0.0:
		return WALK_DOWN[int(floor(walk_time * WALK_FPS)) % WALK_DOWN.size()]
	return POSES[direction]


static func next_walk_time(previous: float, walking: bool, delta: float) -> float:
	if not walking:
		return IDLE_TIME
	if previous < 0.0:
		return 0.0
	return fposmod(previous + delta, float(WALK_DOWN.size()) / WALK_FPS)


static func rect() -> Rect2:
	return Rect2(-ANCHOR * SCALE, SIZE * SCALE)
