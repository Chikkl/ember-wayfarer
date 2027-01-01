class_name Hud
extends CanvasLayer
## Screen bars and on-demand help. The comfort badge is visible from the start:
## the starting campfire already gives minimal comfort.

const STEP_DONE_TEXT := "Шаг 1 пройден: первое жилище под крышей"
## Seconds the step finale line stays before it fades.
const BANNER_TIME := 5.0

@export var player: Player
@export var build_mode: BuildMode

@onready var _comfort_badge: ComfortBadge = $Comfort
@onready var _stamina_meter: StaminaMeter = $Stamina
@onready var _help_button: Button = $HelpButton
@onready var _help: PanelContainer = $Help
@onready var _inventory_bar: InventoryBar = $Inventory
@onready var _xp_bar: XpBar = $Experience
@onready var _tree_screen: TreeScreen = $Tree
@onready var _craft_menu: CraftMenu = $Craft
@onready var _basket_panel: BasketPanel = $Basket


func _ready() -> void:
	_stamina_meter.setup(player.stamina)
	_help_button.size = _help_button.get_combined_minimum_size()
	_help_button.set_anchors_and_offsets_preset(
		Control.PRESET_TOP_RIGHT, Control.PRESET_MODE_KEEP_SIZE, 12
	)
	_help_button.pressed.connect(toggle_help)
	_help.size = _help.get_combined_minimum_size()
	_help.set_anchors_and_offsets_preset(Control.PRESET_CENTER, Control.PRESET_MODE_KEEP_SIZE)
	$Help/Margin/Content/Close.pressed.connect(_help.hide)
	_inventory_bar.setup(player.inventory)
	_inventory_bar.drop_requested.connect(player.drop_from_slot)
	_inventory_bar.quick_move_requested.connect(_to_basket)
	_basket_panel.hide()
	_basket_panel.drop_requested.connect(_drop_from_basket)
	_basket_panel.quick_move_requested.connect(_from_basket)
	player.basket_opened.connect(_on_basket_opened)
	player.basket_closed.connect(_basket_panel.hide)
	_xp_bar.setup(player.progression)
	_comfort_badge.setup(player)
	_tree_screen.setup(player.recipe_tree, player.progression, GameData.table("recipes"))
	_craft_menu.setup(player, GameData.table("items"))
	_craft_menu.build_requested.connect(_on_build_requested)
	player.step_completed.connect(_on_step_completed)


## The screens read the same actions as the player, in the physics frame,
## so capture mode can open them too. One screen at a time: they overlap.
func _physics_process(_delta: float) -> void:
	if Input.is_action_just_pressed("help"):
		toggle_help()
	elif Input.is_action_just_pressed("tree"):
		_help.hide()
		_craft_menu.close()
		_tree_screen.toggle()
	elif Input.is_action_just_pressed("craft"):
		_help.hide()
		_tree_screen.hide()
		_craft_menu.toggle()
	elif Input.is_action_just_pressed("build"):
		_help.hide()
		_tree_screen.hide()
		_craft_menu.close()
		if build_mode.is_dismantling():
			build_mode.stop()
		else:
			build_mode.start_dismantle()
	elif Input.is_action_just_pressed("ui_cancel"):
		_help.hide()
		_tree_screen.hide()
		_craft_menu.close()
		build_mode.stop()
		player.close_basket()


## One screen at a time: help closes competing menus and cancels placement.
func toggle_help() -> void:
	if _help.visible:
		_help.hide()
		return
	_tree_screen.hide()
	_craft_menu.close()
	build_mode.stop()
	player.close_basket()
	_help.show()


func _on_basket_opened(basket: Building) -> void:
	_help.hide()
	_basket_panel.open(basket.storage)


## Shift and the left button on the inventory: the stack goes into the open basket.
func _to_basket(index: int) -> void:
	if player.open_basket != null:
		SlotMoves.quick_move(player.inventory, index, player.open_basket.storage)


## Shift and the left button on the basket: the stack goes into the inventory.
func _from_basket(index: int) -> void:
	if player.open_basket != null:
		SlotMoves.quick_move(player.open_basket.storage, index, player.inventory)


func _drop_from_basket(index: int, whole_stack: bool) -> void:
	if player.open_basket != null:
		player.drop_from(player.open_basket.storage, index, whole_stack)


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


## Capture mode keeps the status bars, but hides the help entry point.
func hide_text() -> void:
	_help_button.hide()
	_help.hide()
