class_name HelpScreen
extends PanelContainer
## Modal reference: fixed header/footer, scrollable content with keycaps.

const SECTIONS := [
	[
		"01  Движение и взаимодействие",
		[
			["WASD / ↑↓←→", "Двигаться"],
			["E · нажать", "Подобрать предмет или взаимодействовать"],
			["E · удерживать", "Добывать ресурсы, строить или разбирать"],
		]
	],
	[
		"02  Рюкзак и быстрый доступ",
		[
			["I", "Открыть или свернуть рюкзак. Инструменты работают из 8 нижних ячеек."],
			["ЛКМ · перенос", "Перетянуть всю стопку"],
			["Ctrl + ЛКМ", "Перетянуть половину стопки"],
			["Колесо", "Во время переноса изменить количество на ±1"],
			["Отпустить ЛКМ", "Над ячейкой — переложить; над доступным местом мира — выбросить"],
			["ПКМ", "Выбросить один предмет"],
			["Shift + ПКМ", "Выбросить всю стопку"],
			["Shift + ЛКМ", "Быстро переложить стопку между сумкой и открытой корзиной"],
		]
	],
	[
		"03  Развитие, крафт и стройка",
		[
			["C", "Открыть крафт"],
			["T", "Открыть дерево рецептов"],
			["B", "Режим разбора построек"],
			["ЛКМ / ПКМ", "Поставить чертёж / отменить размещение"],
		]
	],
	[
		"04  Выносливость и отдых",
		[
			["R", "Сесть или встать; движение тоже поднимает героя"],
			["Усталость", "Снижает максимальный запас сил и повышает стоимость работы"],
			["Комфорт", "Чем выше комфорт рядом, тем эффективнее отдых"],
		]
	],
]
const TEXT := Color("ece5d4")
const MUTED := Color("b9b2a1")
const ACCENT := Color("f5d29a")

var scroll: ScrollContainer
var footer: Button
var _margin: MarginContainer


func _ready() -> void:
	size = Vector2(760, 620)
	add_theme_stylebox_override("panel", _box(Color("24241f"), 14, 0))
	_margin = MarginContainer.new()
	add_child(_margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	_margin.add_child(content)
	var title := _label("Справка", 24, TEXT)
	content.add_child(title)
	scroll = ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	scroll.focus_mode = Control.FOCUS_ALL
	var scroll_area := Control.new()
	scroll_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(scroll_area)
	scroll_area.add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 10)
	scroll.add_child(list)
	for section: Array in SECTIONS:
		_add_section(list, section)
	var hint := _label(
		"Колесо / ↑↓ / PgUp / PgDn · прокрутка    •    Esc · отмена переноса", 13, MUTED
	)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(hint)
	footer = Button.new()
	footer.name = "Close"
	footer.text = "Закрыть · F1 / Esc"
	footer.custom_minimum_size.y = 36
	footer.add_theme_color_override("font_color", ACCENT)
	footer.add_theme_stylebox_override("normal", _box(Color("4b4335"), 6, 8))
	footer.add_theme_stylebox_override("hover", _box(Color("61513c"), 6, 8))
	footer.pressed.connect(hide)
	content.add_child(footer)
	get_viewport().size_changed.connect(_resize)
	visibility_changed.connect(_on_visibility)
	minimum_size_changed.connect(_resize.call_deferred)
	_resize()


func _add_section(list: VBoxContainer, section: Array) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _box(Color("30312a"), 9, 12))
	list.add_child(card)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	card.add_child(rows)
	var heading := _label(section[0], 18, ACCENT)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(heading)
	for row: Array in section[1]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 10)
		rows.add_child(line)
		var key := PanelContainer.new()
		key.custom_minimum_size.x = 128
		key.add_theme_stylebox_override("panel", _box(Color("4b4335"), 5, 5))
		line.add_child(key)
		var key_text := _label(row[0], 14, ACCENT)
		key_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		key_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		key.add_child(key_text)
		var description := _label(row[1], 15, TEXT)
		description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(description)


func _resize() -> void:
	var viewport_size := get_viewport_rect().size
	var margin := 20 if viewport_size.x >= 600 and viewport_size.y >= 500 else 12
	for side in ["left", "right", "top", "bottom"]:
		_margin.add_theme_constant_override("margin_" + side, margin)
	size = Vector2(minf(760, viewport_size.x - 32), minf(620, viewport_size.y - 32))
	position = (viewport_size - size) / 2.0


func _on_visibility() -> void:
	if visible:
		_resize()
		_resize.call_deferred()
		scroll.scroll_vertical = 0
		scroll.grab_focus()
	else:
		scroll.release_focus()


func _physics_process(delta: float) -> void:
	if not visible:
		return
	if Input.is_action_just_pressed("ui_page_down"):
		scroll.scroll_vertical += int(scroll.size.y * 0.85)
	elif Input.is_action_just_pressed("ui_page_up"):
		scroll.scroll_vertical -= int(scroll.size.y * 0.85)
	else:
		var direction := (
			int(Input.is_action_pressed("ui_down")) - int(Input.is_action_pressed("ui_up"))
		)
		scroll.scroll_vertical += int(direction * 480 * delta)


static func _label(value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


static func _box(color: Color, radius: int, padding: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.content_margin_left = padding
	box.content_margin_right = padding
	box.content_margin_top = padding
	box.content_margin_bottom = padding
	return box
