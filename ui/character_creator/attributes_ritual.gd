extends Control
## Standalone screen, ready to be integrated into the character creator later.

signal ritual_completed(attributes: Dictionary)
signal back_requested
signal continue_requested

var embedded: bool = false
var back_button: Button
var continue_button: Button

const DiceStage = preload("res://ui/character_creator/ritual_dice_stage.gd")
const GOLD := Color("#e5c181")
const MUTED := Color("#b9a17c")
const BORDER := Color("#937749")
const BACKGROUND := Color("#141510")
const PANEL := Color("#211c16")
const ATTRIBUTES: Array[String] = [
	"Сила", "Ловкость", "Телосложение", "Интеллект", "Мудрость", "Харизма"
]
const ATTRIBUTE_IDS: Array[String] = [
	"strength", "dexterity", "constitution", "intelligence", "wisdom", "charisma"
]

var values: Array[int] = []
var value_labels: Array[Label] = []
var modifier_labels: Array[Label] = []
var attribute_cards: Array[PanelContainer] = []
var stage: Control
var roll_button: Button
var accept_button: Button
var reset_button: Button
var status_label: Label
var result_label: Label
var progress_label: Label
var progress_bar: ProgressBar
var pending_total: int = -1
var magic: Color
var glow: float

func _ready() -> void:
	magic = InterfaceManager.get_accent()
	glow = InterfaceManager.glow_intensity
	_build_interface()
	InterfaceManager.theme_changed.connect(_refresh_magic)
	_refresh_magic()
	_refresh()

func _build_interface() -> void:
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var frame := PanelContainer.new()
	frame.custom_minimum_size.x = 920
	frame.add_theme_stylebox_override("panel", _style(BACKGROUND, BORDER, 14))
	center.add_child(frame)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 9)
	frame.add_child(content)

	var title := _label(content, "РИТУАЛ СОТВОРЕНИЯ", 30, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if embedded:
		var step_label := _label(content, "Этап 2 из 4  •  Характеристики", 15, MUTED)
		step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_divider(content)

	var columns := HBoxContainer.new()
	columns.add_theme_constant_override("separation", 12)
	content.add_child(columns)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 295
	left.add_theme_constant_override("separation", 7)
	columns.add_child(left)
	_label(left, "ХАРАКТЕРИСТИКИ", 19, GOLD)
	for index in range(6):
		var panel := PanelContainer.new()
		panel.custom_minimum_size.y = 56
		left.add_child(panel)
		attribute_cards.append(panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		panel.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_theme_constant_override("separation", 0)
		row.add_child(info)
		_label(info, ATTRIBUTES[index], 17, GOLD)
		var modifier := _label(info, "Ожидание броска", 13, MUTED)
		modifier_labels.append(modifier)
		var value := _label(row, "—", 25, GOLD)
		value.custom_minimum_size.x = 44
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		value.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		value_labels.append(value)
	progress_label = _label(left, "", 15, MUTED)
	progress_bar = ProgressBar.new()
	progress_bar.min_value = 0
	progress_bar.max_value = 6
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size.y = 11
	progress_bar.add_theme_stylebox_override("background", _style(PANEL, BORDER, 0))
	left.add_child(progress_bar)

	var right := PanelContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_stylebox_override("panel", _style(PANEL, BORDER, 10))
	columns.add_child(right)
	var ritual := VBoxContainer.new()
	ritual.add_theme_constant_override("separation", 6)
	right.add_child(ritual)
	var heading := _label(ritual, "КРУГ СУДЬБЫ", 21, GOLD)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stage = DiceStage.new()
	ritual.add_child(stage)
	stage.roll_finished.connect(_on_roll_finished)

	status_label = _label(ritual, "", 16, MUTED)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	result_label = _label(ritual, "—", 23, GOLD)
	result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	ritual.add_child(actions)
	roll_button = _button(actions, "Призвать кубики")
	roll_button.pressed.connect(_on_roll_pressed)
	accept_button = _button(actions, "Принять судьбу")
	accept_button.pressed.connect(_on_accept_pressed)
	_divider(content)
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 8)
	content.add_child(footer)
	if embedded:
		back_button = _button(footer, "Назад")
		back_button.pressed.connect(func(): back_requested.emit())
	reset_button = _button(footer, "Начать ритуал заново")
	reset_button.pressed.connect(_on_reset_pressed)
	if embedded:
		continue_button = _button(footer, "Далее — предыстория")
		continue_button.pressed.connect(_on_continue_pressed)

func _on_roll_pressed() -> void:
	if pending_total >= 0 or values.size() >= 6 or stage.rolling:
		return
	if stage.start_roll():
		roll_button.disabled = true
		accept_button.disabled = true
		reset_button.disabled = true
		_refresh_navigation()
		status_label.text = "Ритуал: " + ATTRIBUTES[values.size()]
		result_label.text = "Кубики судьбы вращаются…"

func _on_roll_finished(dice: Array[int], discarded_index: int, total: int) -> void:
	pending_total = total
	var parts := PackedStringArray()
	for index in range(dice.size()):
		if index != discarded_index:
			parts.append(str(dice[index]))
	status_label.text = "Отброшен кубик: %d" % dice[discarded_index]
	result_label.text = "%s = %d" % [" + ".join(parts), total]
	accept_button.disabled = false
	reset_button.disabled = false
	_refresh_navigation()

func _on_accept_pressed() -> void:
	if pending_total < 3 or values.size() >= 6 or stage.rolling:
		return
	values.append(pending_total)
	pending_total = -1
	_refresh()
	if values.size() == 6:
		ritual_completed.emit(get_attributes())

func get_attributes() -> Dictionary:
	if values.size() != 6:
		return {}
	var attributes: Dictionary = {}
	for index in range(6):
		attributes[ATTRIBUTE_IDS[index]] = values[index]
	return attributes

func restore_attributes(attributes: Dictionary) -> bool:
	var restored: Array[int] = []
	for key in ATTRIBUTE_IDS:
		var value: Variant = attributes.get(key)
		if typeof(value) != TYPE_INT or int(value) < 3 or int(value) > 18:
			return false
		restored.append(int(value))
	stage.reset_stage()
	values = restored
	pending_total = -1
	_refresh()
	return true

func _on_reset_pressed() -> void:
	if stage.rolling:
		return
	values.clear()
	pending_total = -1
	stage.reset_stage()
	_refresh()

func _refresh() -> void:
	for index in range(6):
		var active := index == values.size()
		attribute_cards[index].add_theme_stylebox_override("panel",
			_style(PANEL, GOLD if active else BORDER, 8))
		if index < values.size():
			var value := values[index]
			var modifier := floori(float(value - 10) / 2.0)
			value_labels[index].text = str(value)
			modifier_labels[index].text = "Модификатор: %+d" % modifier
		else:
			value_labels[index].text = "—"
			modifier_labels[index].text = "Текущий бросок" if active else "Ожидание броска"
	progress_label.text = "Завершено ритуалов: %d / 6" % values.size()
	progress_bar.value = values.size()
	roll_button.disabled = values.size() >= 6
	accept_button.disabled = true
	reset_button.disabled = false
	_refresh_navigation()
	if values.size() >= 6:
		status_label.text = "Ритуал завершён"
		result_label.text = "Характеристики определены"
	else:
		status_label.text = "Характеристика: " + ATTRIBUTES[values.size()]
		result_label.text = "Ожидание призыва"

func _refresh_navigation() -> void:
	if back_button != null:
		back_button.disabled = stage.rolling
	if continue_button != null:
		continue_button.disabled = stage.rolling or values.size() != 6


func _on_continue_pressed() -> void:
	if not stage.rolling and values.size() == 6:
		continue_requested.emit()


func set_page_active(active: bool) -> void:
	# Leave the page and its round state intact, but pause its rendering and processing.
	visible = active
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	if stage != null and stage.viewport != null:
		stage.viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED


func _refresh_magic() -> void:
	magic = InterfaceManager.get_accent()
	glow = InterfaceManager.glow_intensity
	stage.set_magic(magic, glow)
	var fill := StyleBoxFlat.new()
	fill.bg_color = magic
	fill.set_corner_radius_all(3)
	var halo := magic
	halo.a = glow * 0.26
	fill.shadow_color = halo
	fill.shadow_size = roundi(5 * glow)
	progress_bar.add_theme_stylebox_override("fill", fill)

func _style(bg: Color, border_color: Color, margin: float, width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border_color
	style.set_border_width_all(width)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(margin)
	return style

func _label(parent: Control, message: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = message
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label

func _divider(parent: Control) -> void:
	var line := ColorRect.new()
	line.color = BORDER.darkened(0.25)
	line.custom_minimum_size.y = 1
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(line)

func _button(parent: Control, message: String) -> Button:
	var button := Button.new()
	button.text = message
	button.custom_minimum_size.y = 42
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 17)
	for property in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(property, GOLD)
	button.add_theme_color_override("font_disabled_color", GOLD.darkened(0.45))
	button.add_theme_stylebox_override("normal", _style(Color("#30271c"), BORDER, 7, 2))
	button.add_theme_stylebox_override("hover", _style(Color("#51402a"), GOLD, 7, 2))
	button.add_theme_stylebox_override("pressed", _style(Color("#443522"), GOLD, 7, 2))
	button.add_theme_stylebox_override("disabled", _style(PANEL, BORDER.darkened(0.35), 7, 2))
	button.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, GOLD, 0))
	parent.add_child(button)
	return button
