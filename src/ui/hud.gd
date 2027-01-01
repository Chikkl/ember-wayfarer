class_name Hud
extends CanvasLayer
## Screen bars and hints. The comfort badge is visible from the start:
## the starting campfire already gives minimal comfort.

const STEP_DONE_TEXT := "Шаг 1 пройден: первое жилище под крышей"
## Seconds the step finale line stays before it fades.
const BANNER_TIME := 5.0

@export var player: Player
@export var build_mode: BuildMode

@onready var _comfort_badge: ComfortBadge = $Comfort
@onready var _debug_label: Label = $Debug
@onready var _hint_label: Label = $Hint
@onready var _inventory_bar: InventoryBar = $Inventory
@onready var _xp_bar: XpBar = $Experience
@onready var _tree_screen: TreeScreen = $Tree
@onready var _craft_menu: CraftMenu = $Craft
@onready var _basket_panel: BasketPanel = $Basket


func _ready() -> void:
	_inventory_bar.setup(player.inventory)
	_inventory_bar.drop_amount_requested.connect(player.drop_from_slot_amount)
	_inventory_bar.stack_released.connect(_release_stack.bind(_inventory_bar))
	_inventory_bar.can_interact = _can_use_slots
	_inventory_bar.quick_move_requested.connect(_to_basket)
	_basket_panel.hide()
	_basket_panel.drop_amount_requested.connect(_drop_from_basket_amount)
	_basket_panel.stack_released.connect(_release_stack.bind(_basket_panel))
	_basket_panel.can_interact = _can_use_slots
	_basket_panel.quick_move_requested.connect(_from_basket)
	player.basket_opened.connect(_open_basket)
	player.basket_closed.connect(_close_basket)
	_tree_screen.visibility_changed.connect(_cancel_drags)
	_craft_menu.visibility_changed.connect(_cancel_drags)
	_basket_panel.visibility_changed.connect(_cancel_drags)
	_inventory_bar.visibility_changed.connect(_cancel_drags)
	_xp_bar.setup(player.progression)
	_comfort_badge.setup(player)
	_tree_screen.setup(player.recipe_tree, player.progression, GameData.table("recipes"))
	_craft_menu.setup(player, GameData.table("items"))
	_craft_menu.build_requested.connect(_on_build_requested)
	player.step_completed.connect(_on_step_completed)


## The screens read the same actions as the player, in the physics frame,
## so capture mode can open them too. One screen at a time: they overlap.
func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("tree"):
		_craft_menu.close()
		_tree_screen.toggle()
	elif Input.is_action_just_pressed("craft"):
		_tree_screen.hide()
		_craft_menu.toggle()
	elif Input.is_action_just_pressed("build"):
		_cancel_drags()
		_tree_screen.hide()
		_craft_menu.close()
		if build_mode.is_dismantling():
			build_mode.stop()
		else:
			build_mode.start_dismantle()
	elif Input.is_action_just_pressed("ui_cancel"):
		_cancel_drags()
		_tree_screen.hide()
		_craft_menu.close()
		build_mode.stop()
		player.close_basket()


## Shift and the left button on the inventory: the stack goes into the open basket.
func _to_basket(index: int) -> void:
	if player.open_basket != null:
		SlotMoves.quick_move(player.inventory, index, player.open_basket.storage)


## Shift and the left button on the basket: the stack goes into the inventory.
func _from_basket(index: int) -> void:
	if player.open_basket != null:
		SlotMoves.quick_move(player.open_basket.storage, index, player.inventory)


func _drop_from_basket_amount(index: int, amount: int) -> void:
	if player.open_basket != null and _basket_panel.inventory == player.open_basket.storage:
		player.drop_from_amount(player.open_basket.storage, index, amount)


func _cancel_drags() -> void:
	_inventory_bar.cancel_drag()
	_basket_panel.cancel_drag()


func _open_basket(basket: Building) -> void:
	_cancel_drags()
	_basket_panel.open(basket.storage)


func _close_basket() -> void:
	_cancel_drags()
	_basket_panel.hide()


func _can_use_slots() -> bool:
	return not _tree_screen.visible and not _craft_menu.visible and not build_mode.active


func _valid_grid(grid: SlotGrid) -> bool:
	if not grid.is_visible_in_tree():
		return false
	if grid == _inventory_bar:
		return true
	return (
		grid == _basket_panel
		and player.open_basket != null
		and grid.inventory == player.open_basket.storage
	)


func _hud_blocks_release(at: Vector2) -> bool:
	# All non-grid controls take priority over slots and the ground.
	for child in get_children():
		var control := child as Control
		if control == null or control is SlotGrid or not control.is_visible_in_tree():
			continue
		if control.get_global_rect().has_point(at):
			return true
	return _comfort_badge.blocks_drop_at(at)


## Resolve an explicit screen release, distinguishing grid gaps and any HUD
## from actual world space. No former native drag-end failure can throw loot.
func _release_stack(index: int, amount: int, at: Vector2, source: SlotGrid) -> void:
	if not _can_use_slots() or not get_viewport().get_visible_rect().has_point(at):
		return
	if not _valid_grid(source) or _hud_blocks_release(at):
		return
	for target: SlotGrid in [_basket_panel, _inventory_bar]:
		if not target.is_visible_in_tree() or not target.get_global_rect().has_point(at):
			continue
		if not _valid_grid(target):
			return
		var target_index := target.slot_at(
			target.get_global_transform_with_canvas().affine_inverse() * at
		)
		if target_index >= 0:
			SlotMoves.move(source.inventory, index, target.inventory, target_index, amount)
		return
	if source == _basket_panel:
		_drop_from_basket_amount(index, amount)
	else:
		player.drop_from_slot_amount(index, amount)


## The inventory bar and the open basket, for capture mode drags.
func inventory_bar() -> InventoryBar:
	return _inventory_bar


func basket_panel() -> BasketPanel:
	return _basket_panel


func _on_build_requested(recipe_id: String) -> void:
	_craft_menu.close()
	build_mode.start(recipe_id)


## The finale of step 1: a line at the top that fades after a while.
func _on_step_completed() -> void:
	var banner := Label.new()
	banner.text = STEP_DONE_TEXT
	banner.add_theme_font_size_override("font_size", 22)
	banner.add_theme_color_override("font_outline_color", Color.BLACK)
	banner.add_theme_constant_override("outline_size", 5)
	banner.add_theme_color_override("font_color", Color("ffd25e"))
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	banner.offset_top = 70
	add_child(banner)
	var tween := banner.create_tween()
	tween.tween_interval(BANNER_TIME)
	tween.tween_property(banner, "modulate:a", 0.0, 1.0)
	tween.tween_callback(banner.queue_free)


## The recipe tree screen, for capture mode clicks.
func tree_screen() -> TreeScreen:
	return _tree_screen


## The crafting menu, for capture mode clicks.
func craft_menu() -> CraftMenu:
	return _craft_menu


## The comfort badge, for a capture mode hover.
func comfort_badge() -> ComfortBadge:
	return _comfort_badge


## Capture mode keeps the bars and the comfort badge: the text lines are debug
## values and the controls hint.
func hide_text() -> void:
	_debug_label.hide()
	_hint_label.hide()


func _process(_delta: float) -> void:
	var stamina := player.stamina
	_debug_label.text = (
		"Выносливость %.0f / %.0f · усталость %.1f%s%s"
		% [
			stamina.value,
			stamina.available_max(),
			stamina.fatigue,
			" · истощение" if stamina.is_exhausted() else "",
			" · отдых" if player.is_resting else "",
		]
	)
