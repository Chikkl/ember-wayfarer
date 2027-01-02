class_name Player
extends CharacterBody2D
## The player: walking, stamina, rest and gathering.
## Rules: docs/systems/movement-stamina.md, docs/systems/gathering.md.
## Values: data/player.json, data/gathering.json.

## Emitted once, when the first hut is built.
signal step_completed
## The work button opened a basket; it closes when the player walks away.
signal basket_opened(basket: Building)
signal basket_closed

enum Facing { DOWN, UP, LEFT, RIGHT }

const GROUP := "player"
const NEED_MATERIALS_HINT := "нужны материалы"
const EMPTY_FIRST_HINT := "сначала выложи всё"
const COMFORT_COLOR := Color("ffb37a")
## Built last, it finishes step 1.
const FINALE_BUILDING := "hut"
## sin(22.5°): input closer than this to vertical counts as straight up or down,
## anything else, diagonals included, faces left or right.
const SIDE_FACING_MIN_X := 0.3827
const BODY_COLOR := Color("4f7cac")
const SKIN_COLOR := Color("f0c9a0")
const SHADOW_COLOR := Color(0, 0, 0, 0.25)
const HANDLE_COLOR := Color("8a6238")
const TOOL_HEAD_COLOR := Color("8c8a86")
## Tools held in the fist, without a handle.
const FIST_TOOLS: Array[String] = ["chopper"]
const HINT_COLOR := Color("ffb37a")
## One hint for any missing tool: tools change as crafting grows, the hint stays.
const NEED_TOOL_HINT := "нужен инструмент"
const BACKPACK_TOOL_HINT := "Переложите инструмент\nв быстрый доступ (I)"
const BUNDLE_COLOR := Color("9b7a4c")
## Geometry of the visible placeholder, shared by rendering and occlusion.
const HEAD_RADIUS := 7.0
const BUNDLE_RECT := Rect2(-9, -33, 18, 10)
const HIT_FLASH_TIME := 0.12
const XP_COLOR := Color("6fb7e8")
const LEVEL_COLOR := Color("ffd25e")
## A ring grows around the player on a new level.
const LEVEL_FLASH_TIME := 0.6
## The crafting ring over the head fills while an item is being made.
const CRAFT_RING_CENTER := Vector2(0, -52)
const CRAFT_RING_RADIUS := 7.0
const CRAFT_RING_BACK := Color(0.1, 0.1, 0.1, 0.55)
const CRAFT_RING_COLOR := Color("ffd25e")
## A dropped pile lands this many tiles in front of the player.
const DROP_DISTANCE_TILES := 0.8
## A pile thrown at something solid lies this far in front of it.
const LANDING_GAP_PX := 6.0

var stamina: Stamina
var inventory: Inventory
var progression: Progression
var recipe_tree: RecipeTree
var crafting: Crafting
## Set by the main scene: in its mode for taking down, E takes buildings down.
var build_mode: BuildMode
## The basket the player has open, null if none.
var open_basket: Building
var is_resting := false
## Help reads keys for scrolling; suppress active world input, not passive updates.
var help_open := false
var facing := Facing.DOWN
## V5 art prototype: directional sprites, never part of collision or movement.
var static_world_art := false

var _move_speed_px: float
var _accel_time: float
var _rest_params: Dictionary
var _items: Dictionary
var _work: WorkRhythm
var _interact_radius_px: float
## Rows of data/tools.csv and the rhythm of work by hand.
var _tools: Dictionary
var _hands_interval: float
var _target: ResourceNode
## The tool the player works [member _target] with.
var _tool: ToolStats
var _highlighted: ResourceNode
## The blueprint the player builds while holding the work button.
var _site: Building
## The building the player takes down while holding the work button.
var _teardown: Building
var _teardown_time := 0.0
var _dismantle_time: float
var _step_done := false
var _hit_flash := 0.0
var _level_flash := 0.0
## Visual-only clock; negative means idle. Reset on state/direction changes.
var _walk_art_time := HeroArt.IDLE_TIME
var _walk_art_facing := -1


func _ready() -> void:
	add_to_group(GROUP)
	var params := GameData.params("player")
	stamina = Stamina.new(params)
	_move_speed_px = float(params.move_speed) * Units.TILE_PX
	_accel_time = maxf(float(params.move_accel_time), 0.001)
	_rest_params = GameData.params("comfort")
	var gathering := GameData.params("gathering")
	_items = GameData.table("items")
	inventory = Inventory.new(gathering, _items)
	progression = Progression.new(GameData.params("progression"))
	progression.leveled_up.connect(_on_leveled_up)
	recipe_tree = RecipeTree.new(GameData.table("recipe_tree"))
	crafting = Crafting.new(GameData.table("recipes"), inventory, recipe_tree, progression)
	_dismantle_time = float(GameData.params("crafting").dismantle_time)
	_tools = GameData.table("tools")
	_hands_interval = float(gathering.hit_interval)
	_work = WorkRhythm.new(_hands_interval)
	_interact_radius_px = float(gathering.interact_radius) * Units.TILE_PX
	motion_mode = MOTION_MODE_FLOATING


## Also gate the opening tick: the player processes before the HUD.
func help_blocks_input() -> bool:
	return help_open or Input.is_action_just_pressed("help")


func _physics_process(delta: float) -> void:
	var blocked := help_blocks_input()
	var input := (
		Vector2.ZERO
		if blocked
		else Input.get_vector("move_left", "move_right", "move_up", "move_down")
	)
	is_resting = next_resting(
		is_resting, input, not blocked and Input.is_action_just_pressed("rest")
	)
	var crafting_before := crafting.is_busy()
	if (
		not blocked
		and crafting_before
		and (input != Vector2.ZERO or Input.is_action_just_pressed("interact"))
	):
		crafting.cancel()
	_finish_craft(crafting.update(delta))
	if blocked:
		velocity = Vector2.ZERO
		_work.stop()
		_work.update(delta, stamina, 0.0)
		_target = null
		_site = null
		_stop_take_down()
		_set_highlight(null)
	else:
		_move(input, delta)
		_gather(delta)
	_update_walk_art(delta, input, blocked)
	var rest_rate := 0.0
	var regen_mult := 1.0
	var rested_comfort := 0
	if is_resting:
		var comfort := current_comfort()
		rest_rate = CampComfort.rest_rate(comfort, _rest_params)
		regen_mult = CampComfort.rest_regen_mult(comfort, _rest_params)
		if not crafting_before and not crafting.is_busy():
			rested_comfort = comfort
	stamina.update(delta, rest_rate, regen_mult, rested_comfort)
	_keep_basket_open()
	_hit_flash = maxf(_hit_flash - delta, 0.0)
	_level_flash = maxf(_level_flash - delta, 0.0)
	queue_redraw()


## Starts making [param recipe_id]: the player stands still until it is done,
## a step or the work button cancels it. Rules: docs/systems/crafting.md, "Изготовление".
func start_craft(recipe_id: String) -> bool:
	if not crafting.start(recipe_id):
		return false
	_work.stop()
	_target = null
	return true


## Comfort at the player's feet, from all finished items in range.
func current_comfort() -> int:
	return Camp.comfort_at(get_tree(), global_position)


## Items from the ground go into the inventory. The caller checks
## [method Inventory.carry_amount] first.
func pick_up(item_id: String, amount := 1) -> void:
	inventory.add(item_id, amount)
	var item_name: String = _items[item_id].name
	FloatingText.spawn(get_parent(), position + Vector2(0, -52), "+%d %s" % [amount, item_name])


## Drops one item from slot [param index], or the whole stack, in front of the player.
## The pile is not pulled back until the player walks away from it.
func drop_from_slot(index: int, whole_stack: bool) -> void:
	drop_from(inventory, index, whole_stack)


## Drops from slot [param index] of [param slots_of], the player's inventory or
## an open basket, in front of the player.
func drop_from(slots_of: Inventory, index: int, whole_stack: bool) -> void:
	drop_from_amount(slots_of, index, -1 if whole_stack else 1)


## Exact amount requested by the grid, -1 means the whole current stack.
func drop_from_slot_amount(index: int, amount: int) -> void:
	drop_from_amount(inventory, index, amount)


func drop_from_amount(slots_of: Inventory, index: int, amount: int) -> void:
	if slots_of == null or index < 0 or index >= slots_of.slots.size():
		return
	var count: int = slots_of.slots[index].get("count", 0)
	var wanted := count if amount == -1 else clampi(amount, 0, count)
	if wanted <= 0:
		return
	var taken := slots_of.take(index, wanted)
	if taken.is_empty():
		return
	var item := GroundItem.new()
	item.item_id = taken.item_id
	item.count = taken.count
	item.position = position
	item.land_at = _landing_spot(position + _facing_vector() * DROP_DISTANCE_TILES * Units.TILE_PX)
	item.wait_for_player_to_leave = true
	get_parent().add_child(item)


## Where a throw toward [param spot] lands: in front of the first body on the
## way, a building's base, a trunk or the fire, so a pile lies only where the
## player can stand. Spots are in the parent's coordinates, as [member position].
func _landing_spot(spot: Vector2) -> Vector2:
	var parent := get_parent() as Node2D
	var query := PhysicsRayQueryParameters2D.create(global_position, parent.to_global(spot))
	query.exclude = [get_rid()]
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return spot
	return parent.to_local(hit.position + hit.normal * LANDING_GAP_PX)


## The workable node nearest to [param origin] within [param radius], or null.
static func nearest_node(nodes: Array[Node], origin: Vector2, radius: float) -> ResourceNode:
	var best: ResourceNode = null
	var best_distance := radius
	for node: ResourceNode in nodes:
		if not node.is_workable():
			continue
		var distance := origin.distance_to(node.global_position)
		if distance <= best_distance:
			best = node
			best_distance = distance
	return best


## Rest state after this frame: any movement stands the player up,
## the rest button toggles sitting.
static func next_resting(resting: bool, input: Vector2, rest_pressed: bool) -> bool:
	if input != Vector2.ZERO:
		return false
	if rest_pressed:
		return not resting
	return resting


## Sprite facing for the movement input: 4 sides, diagonals face left or right.
static func facing_for(input: Vector2, current: Facing) -> Facing:
	if input == Vector2.ZERO:
		return current
	var direction := input.normalized()
	if absf(direction.x) >= SIDE_FACING_MIN_X:
		return Facing.LEFT if direction.x < 0.0 else Facing.RIGHT
	return Facing.UP if direction.y < 0.0 else Facing.DOWN


func _move(input: Vector2, delta: float) -> void:
	var target := input * _move_speed_px * stamina.speed_mult() * inventory.speed_mult()
	if is_resting:
		target = Vector2.ZERO
	var accel := _move_speed_px / _accel_time
	velocity = velocity.move_toward(target, accel * delta)
	move_and_slide()
	facing = facing_for(input, facing)


## Hold-to-work on the nearest resource node. Rules: docs/systems/gathering.md, "Действия".
func _gather(delta: float) -> void:
	var nearest := nearest_node(
		get_tree().get_nodes_in_group(ResourceNode.GROUP), global_position, _interact_radius_px
	)
	if build_mode != null and build_mode.is_dismantling():
		_work.stop()
		_target = null
		_set_highlight(null)
		_take_down(delta)
		return
	if Input.is_action_just_pressed("interact") and not is_resting:
		_interact(nearest)
	var held := Input.is_action_pressed("interact") and not is_resting
	_build(delta, held)
	if not held or not _can_keep_working():
		_work.stop()
		_target = null
	_set_highlight(_target if _target != null else nearest)
	var cost := _target.harvest.stamina_cost * _tool.stamina_mult if _target != null else 0.0
	if _work.update(delta, stamina, cost) and _target != null:
		_hit_flash = HIT_FLASH_TIME
		facing = facing_for(_target.global_position - global_position, facing)
		# A felled tree changes to a stump inside hit(); remember the source.
		var source_id := _target.node_id
		var loot := _target.hit(_tool.power)
		var base := Progression.loot_xp(loot, _items)
		var reward := progression.record_mastery("gather", source_id, base)
		_gain_xp(reward, _target.position + Vector2(0, -44))


## Work needs a fitting tool in the hotbar, the strongest eligible one is taken.
## Without it the player only pushes the node. Rules: docs/systems/gathering.md, "Инструменты".
func _start_work(node: ResourceNode) -> void:
	var tool_id := node.harvest.best_tool(inventory, _tools)
	if tool_id.is_empty():
		node.push()
		_hit_flash = HIT_FLASH_TIME
		var hint := NEED_TOOL_HINT
		if not node.harvest.best_tool(inventory, _tools, true).is_empty():
			hint = BACKPACK_TOOL_HINT
		FloatingText.spawn(get_parent(), node.position + Vector2(0, -44), hint, HINT_COLOR)
		return
	_target = node
	_tool = ToolStats.new(tool_id, _tools, _hands_interval)
	_work.interval = _tool.hit_interval
	_work.start()


## The work button acts on the nearest thing in reach: a resource node,
## a blueprint or a basket.
func _interact(nearest: ResourceNode) -> void:
	var node_distance := INF
	if nearest != null:
		node_distance = global_position.distance_to(nearest.global_position)
	var building := _nearest_building(true)
	if building != null and building.distance_to(global_position) <= node_distance:
		if building.is_blueprint:
			_start_site(building)
		else:
			_open_basket(building)
	elif nearest != null:
		_start_work(nearest)


## The nearest blueprint in reach, or null.
func _nearest_blueprint() -> Building:
	var building := _nearest_building(true)
	return building if building != null and building.is_blueprint else null


func _open_basket(basket: Building) -> void:
	if open_basket == basket:
		return
	close_basket()
	open_basket = basket
	basket_opened.emit(basket)


func close_basket() -> void:
	if open_basket == null:
		return
	open_basket = null
	basket_closed.emit()


## A basket closes when the player walks away or it is taken down.
func _keep_basket_open() -> void:
	if open_basket == null:
		return
	if not is_instance_valid(open_basket) or not open_basket.is_inside_tree():
		close_basket()
	elif open_basket.distance_to(global_position) > _interact_radius_px:
		close_basket()


## The nearest building in reach, or null. With [param usable_only], only
## buildings the work button does something with: blueprints and baskets.
func _nearest_building(usable_only := false) -> Building:
	var best: Building = null
	var best_distance := _interact_radius_px
	for building: Building in get_tree().get_nodes_in_group(Building.BUILDINGS_GROUP):
		var distance := building.distance_to(global_position)
		var usable := building.is_blueprint or building.storage != null
		if (usable or not usable_only) and distance <= best_distance:
			best = building
			best_distance = distance
	return best


## In the mode for taking down: holding E at a building for dismantle_time
## takes it down and gives the materials back. Rules: docs/systems/crafting.md, "Разбор".
func _take_down(delta: float) -> void:
	var held := Input.is_action_pressed("interact") and not is_resting
	if Input.is_action_just_pressed("interact") and not is_resting:
		_stop_take_down()
		_teardown = _nearest_building()
		if _teardown != null and not _teardown.can_dismantle():
			var top := _teardown.position - Vector2(0, _teardown.size_px.y + 20)
			var hint := (
				"сойди с мостика" if _teardown.item_id == FirstTrail.BRIDGE else EMPTY_FIRST_HINT
			)
			FloatingText.spawn(get_parent(), top, hint, HINT_COLOR)
			_teardown = null
	if _teardown == null:
		return
	if not held or not is_instance_valid(_teardown):
		_stop_take_down()
		return
	if (
		not _teardown.can_dismantle()
		or _teardown.distance_to(global_position) > _interact_radius_px
	):
		_stop_take_down()
		return
	_teardown_time += delta
	_teardown.teardown = _teardown_time / _dismantle_time
	if _teardown_time >= _dismantle_time:
		var building := _teardown
		_stop_take_down()
		var share := float(GameData.params("crafting").dismantle_refund)
		_take_back(building.refund(share), building.position, building.item_id == FirstTrail.BRIDGE)
		building.queue_free()


func _stop_take_down() -> void:
	if is_instance_valid(_teardown):
		_teardown.teardown = 0.0
	_teardown = null
	_teardown_time = 0.0


## Materials back into the inventory, what does not fit falls in piles at [param at].
func _take_back(materials: Dictionary, at: Vector2, bridge := false) -> void:
	var y := -52.0
	var piles := 0
	for item_id: String in materials:
		var count: int = materials[item_id]
		var fit := inventory.carry_amount(item_id, count)
		if fit > 0:
			inventory.add(item_id, fit)
			var text := "+%d %s" % [fit, _items[item_id].name]
			FloatingText.spawn(get_parent(), position + Vector2(0, y), text)
			y -= 14.0
		if count > fit:
			var pile := GroundItem.new()
			pile.item_id = item_id
			pile.count = count - fit
			pile.position = at
			pile.land_at = at + Vector2(-12 + 12 * piles, 10)
			if bridge:
				# The crossing closes on removal; put refunds on the hero's dry bank.
				var parent := get_parent() as Node2D
				pile.land_at = parent.to_local(FirstTrail.refund_spot(global_position, piles))
				pile.position = pile.land_at
			elif build_mode != null and build_mode.world_bounds.has_area():
				# A footprint can end exactly at the finite v4 border. Keep both
				# the hop origin and the refund within reach of the player's feet.
				var inner := build_mode.world_bounds.grow(-8.0)
				pile.position = pile.position.clamp(inner.position, inner.end)
				pile.land_at = pile.land_at.clamp(inner.position, inner.end)
			piles += 1
			pile.wait_for_player_to_leave = true
			get_parent().add_child(pile)


## The work button at a blueprint: first every missing material from the
## inventory goes in. Rules: docs/systems/crafting.md, "Постройки".
func _start_site(site: Building) -> void:
	_work.stop()
	_target = null
	_site = site
	var top := site.position - Vector2(0, site.size_px.y + 20)
	if not site.deliver_from(inventory).is_empty():
		var percent := roundi(site.delivered_share() * 100.0)
		FloatingText.spawn(get_parent(), top, "сдано %d%%" % percent)
	elif not site.has_all_materials():
		FloatingText.spawn(get_parent(), top, NEED_MATERIALS_HINT, HINT_COLOR)


## While the button is held in reach, a blueprint with all materials is assembled.
func _build(delta: float, held: bool) -> void:
	if _site == null:
		return
	if not held or not is_instance_valid(_site) or not _site.is_blueprint:
		_site = null
	elif _site.distance_to(global_position) > _interact_radius_px:
		_site = null
	elif _site.assemble(delta):
		_finish_building(_site)
		_site = null


func _finish_building(site: Building) -> void:
	var comfort_before := Camp.comfort_at(get_tree(), site.global_position)
	site.complete()
	var comfort_gain := Camp.comfort_at(get_tree(), site.global_position) - comfort_before
	var top := site.position - Vector2(0, site.size_px.y + 20)
	if comfort_gain > 0:
		FloatingText.spawn(get_parent(), top, "+%d комфорта" % comfort_gain, COMFORT_COLOR)
	_gain_xp(crafting.finish_building(site.item_id), top - Vector2(0, 16), " · впервые")
	if site.item_id == FINALE_BUILDING and not _step_done:
		_step_done = true
		step_completed.emit()


## Experience for a result, shown as "+N опыта" over [param at].
## Rules: docs/systems/tech-tree.md, "Опыт и уровень".
func _gain_xp(amount: int, at: Vector2, note := "") -> void:
	if amount <= 0:
		return
	FloatingText.spawn(get_parent(), at, "+%d опыта%s" % [amount, note], XP_COLOR)
	progression.add_xp(amount)


## A made item flies into the inventory; qualifying V5 repetitions also give XP.
func _finish_craft(result: Dictionary) -> void:
	if result.is_empty():
		return
	var item_name: String = _items[result.item_id].name
	FloatingText.spawn(get_parent(), position + Vector2(0, -52), "+1 %s" % item_name)
	_gain_xp(
		result.xp, position + Vector2(0, -68), " · впервые" if result.get("first", true) else ""
	)


func _on_leveled_up(level: int) -> void:
	_level_flash = LEVEL_FLASH_TIME
	FloatingText.spawn(get_parent(), position + Vector2(0, -68), "Уровень %d!" % level, LEVEL_COLOR)


## Work goes on while the node is in reach and the tool still fits it:
## a tree felled with the chopper leaves a stump that only the axe takes.
func _can_keep_working() -> bool:
	return (
		_work.is_working
		and is_instance_valid(_target)
		and _target.is_workable()
		and _target.harvest.best_tool(inventory, _tools) == _tool.id
		and global_position.distance_to(_target.global_position) <= _interact_radius_px
	)


func _set_highlight(node: ResourceNode) -> void:
	if node == _highlighted:
		return
	if is_instance_valid(_highlighted):
		_highlighted.highlighted = false
	_highlighted = node
	if node != null:
		node.highlighted = true


func _facing_vector() -> Vector2:
	match facing:
		Facing.UP:
			return Vector2.UP
		Facing.LEFT:
			return Vector2.LEFT
		Facing.RIGHT:
			return Vector2.RIGHT
	return Vector2.DOWN


## Only the historical geometric hero has a drawn bundle and bundle occlusion.
## The V5 textured hero already communicates overload through its real load HUD
## and walking slowdown; the old brown rectangle must not cover the artwork.
func has_visible_bundle() -> bool:
	return (
		not static_world_art
		and not is_resting
		and not stamina.is_exhausted()
		and inventory.carried_weight() > inventory.carry_limit()
	)


func visual_body() -> Rect2:
	if static_world_art:
		if (
			_walk_art_time >= 0.0
			and _walk_art_facing == facing
			and facing in [Facing.LEFT, Facing.RIGHT]
		):
			return HeroArt.WALK_SIDE_BODY
		return HeroArt.BODY
	if is_resting:
		return Rect2(-9, -14, 18, 12)
	if stamina.is_exhausted():
		return Rect2(-8, -22, 16, 18)
	if has_visible_bundle():
		return Rect2(-8, -23, 16, 19)
	return Rect2(-8, -26, 16, 22)


func visual_head() -> Vector2:
	if static_world_art:
		return HeroArt.HEAD
	if is_resting:
		return Vector2(0, -20)
	if stamina.is_exhausted():
		return Vector2(3 if facing != Facing.LEFT else -3, -26)
	if has_visible_bundle():
		return Vector2(0, -28)
	return Vector2(0, -32)


## Use actual displacement from move_and_slide, not key presses alone.
## Animate only when current facing, requested movement and actual movement
## agree; blocked movement, rest or a direction change resets the visual clock.
func _update_walk_art(delta: float, input: Vector2, blocked: bool) -> void:
	var displacement := get_position_delta()
	var walking := (
		static_world_art
		and not blocked
		and not is_resting
		and input != Vector2.ZERO
		and facing_for(input, facing) == facing
		and displacement.length_squared() > 0.000001
		and facing_for(displacement, facing) == facing
	)
	if not walking or _walk_art_facing != facing:
		_walk_art_time = HeroArt.IDLE_TIME
	_walk_art_facing = facing if walking else -1
	_walk_art_time = HeroArt.next_walk_time(_walk_art_time, walking, delta)


func art_texture() -> Texture2D:
	var time := _walk_art_time if _walk_art_facing == facing else HeroArt.IDLE_TIME
	return HeroArt.texture_for(facing, time)


func _draw() -> void:
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.4))
	draw_circle(Vector2.ZERO, 10.0, SHADOW_COLOR)
	draw_set_transform(Vector2.ZERO)

	if static_world_art:
		var tint := Color(1.25, 1.25, 1.25) if _hit_flash > 0.0 else Color.WHITE
		draw_texture_rect(art_texture(), HeroArt.rect(), false, tint)
	else:
		var body_color := BODY_COLOR.lightened(0.5) if _hit_flash > 0.0 else BODY_COLOR
		var head := visual_head()
		if has_visible_bundle():
			draw_rect(BUNDLE_RECT, BUNDLE_COLOR)
		draw_rect(visual_body(), body_color)
		draw_circle(head, HEAD_RADIUS, SKIN_COLOR)
		_draw_eyes(head)
	if _target != null and _tool.id not in NodeHarvest.NO_TOOL:
		_draw_tool()
	if crafting.is_busy():
		draw_arc(CRAFT_RING_CENTER, CRAFT_RING_RADIUS, 0.0, TAU, 32, CRAFT_RING_BACK, 4.0, true)
		var end_angle := -PI / 2.0 + TAU * crafting.progress()
		draw_arc(
			CRAFT_RING_CENTER,
			CRAFT_RING_RADIUS,
			-PI / 2.0,
			end_angle,
			32,
			CRAFT_RING_COLOR,
			3.0,
			true
		)
	if _level_flash > 0.0:
		var t := _level_flash / LEVEL_FLASH_TIME
		var color := LEVEL_COLOR
		color.a = t
		draw_arc(Vector2(0, -16), 14.0 + (1.0 - t) * 22.0, 0.0, TAU, 40, color, 3.0, true)


## The tool comes out of the inventory while the player works with it.
## During a hit it swings down.
func _draw_tool() -> void:
	var side := -1.0 if facing == Facing.LEFT else 1.0
	var angle := (0.9 if _hit_flash > 0.0 else 0.0) * side
	draw_set_transform(Vector2(9 * side, -14), angle)
	if _tool.id in FIST_TOOLS:
		draw_circle(Vector2(3 * side, -4), 3.5, TOOL_HEAD_COLOR)
	else:
		draw_line(Vector2.ZERO, Vector2(4 * side, -16), HANDLE_COLOR, 2.5)
		draw_rect(Rect2(Vector2(4 * side - 3, -19), Vector2(6, 5)), TOOL_HEAD_COLOR)
	draw_set_transform(Vector2.ZERO)


func _draw_eyes(head: Vector2) -> void:
	var eye_color := Color("2b2b2b")
	match facing:
		Facing.DOWN:
			draw_circle(head + Vector2(-2.5, 0), 1.2, eye_color)
			draw_circle(head + Vector2(2.5, 0), 1.2, eye_color)
		Facing.LEFT:
			draw_circle(head + Vector2(-3.5, 0), 1.2, eye_color)
		Facing.RIGHT:
			draw_circle(head + Vector2(3.5, 0), 1.2, eye_color)
		Facing.UP:
			pass
