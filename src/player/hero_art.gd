class_name HeroArt
extends RefCounted
## Original static directional art. The foot anchor, not the canvas center,
## stays on the existing player position, collision and Y-sort origin.

const SCALE := 44.0 / 192.0
const ANCHOR := Vector2(128, 224)
const SIZE := Vector2(256, 256)
const POSES := [
	preload("res://assets/environment/d04b/hero_idle_down.png"),
	preload("res://assets/environment/d04b/hero_idle_up.png"),
	preload("res://assets/environment/d04b/hero_idle_left.png"),
	preload("res://assets/environment/d04b/hero_idle_right.png")
]
## Conservative visual hull of the four sprites (not a collision shape).
const BODY := Rect2(-10, -31, 22, 32)
const HEAD := Vector2(0, -36)


static func texture_for(direction: int) -> Texture2D:
	return POSES[direction]


static func rect() -> Rect2:
	return Rect2(-ANCHOR * SCALE, SIZE * SCALE)
