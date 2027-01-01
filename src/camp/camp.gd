class_name Camp
extends RefCounted
## Local comfort at a world position, independent of the starting campfire.
## Rules: docs/systems/comfort.md.


## All finished comfort items whose own radius reaches the point.
static func item_ids_at(tree: SceneTree, point: Vector2) -> Array[String]:
	var ids: Array[String] = []
	for item: ComfortItem in tree.get_nodes_in_group(ComfortItem.GROUP):
		if not item.is_queued_for_deletion() and item.provides_comfort_at(point):
			ids.append(item.item_id)
	return ids


## Best item of each comfort group at this precise location.
static func best_by_group_at(tree: SceneTree, point: Vector2) -> Dictionary:
	return CampComfort.best_by_group(item_ids_at(tree, point), GameData.table("comfort_items"))


## Comfort is zero when no finished item's radius reaches the point.
static func comfort_at(tree: SceneTree, point: Vector2) -> int:
	return CampComfort.compute(item_ids_at(tree, point), GameData.table("comfort_items"))
