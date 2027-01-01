class_name ComfortItem
extends Node2D
## A placed comfort item with its own radius in tiles around its ground anchor.

const GROUP := "comfort_items"

## Row id in data/comfort_items.csv.
@export var item_id := ""


func _ready() -> void:
	add_to_group(GROUP)


## Distance from [param point] to the item. A building counts from its edge.
func distance_to(point: Vector2) -> float:
	return global_position.distance_to(point)


## Radius in pixels, shared by gameplay and the construction preview.
static func radius_px_for(id: String) -> float:
	var row: Dictionary = GameData.table("comfort_items").get(id, {})
	return float(row.get("radius", 0.0)) * Units.TILE_PX


func radius_px() -> float:
	return radius_px_for(item_id)


func provides_comfort_at(point: Vector2) -> bool:
	return radius_px() > 0.0 and global_position.distance_to(point) <= radius_px()
