extends Node
## Measure actual Main construction and resident startup without rendering.

const MAIN := preload("res://src/main.tscn")


func _ready() -> void:
	for version in [WorldLayout.V3_VERSION, WorldLayout.V4_VERSION]:
		for seed in [7, 29, 81, 99]:
			var viewport := SubViewport.new()
			viewport.size = Vector2i(1280, 720)
			viewport.world_2d = World2D.new()
			add_child(viewport)
			var scene := MAIN.instantiate()
			scene.world_seed = seed
			scene.world_version = version
			var started := Time.get_ticks_usec()
			viewport.add_child(scene)
			var startup_ms := (Time.get_ticks_usec() - started) / 1000.0
			var initial: int = scene.materialized_chunk_count()
			for i in 20:
				await get_tree().process_frame
			var resources := 0
			for node in scene.get_node("World").get_children():
				if node is ResourceNode:
					resources += 1
			print(
				(
					"world v%d seed=%d: ready_ms=%.2f, chunks_immediate=%d, resident_resources=%d, stats=%s"
					% [version, seed, startup_ms, initial, resources, scene.materialization_stats()]
				)
			)
			viewport.queue_free()
			await get_tree().process_frame
	get_tree().quit()
