extends ScrollContainer
## Reusable equipment view; the parent owns saving and navigation.
signal back_requested
signal sheet_requested
signal save_requested
signal collection_requested

const Inventory = preload("res://core/characters/character_inventory.gd")
const GOLD := Color("#e5c181")
const MUTED := Color("#b9a17c")
const DARK := Color("#141510")
const PANEL := Color("#211c16")
const BORDER := Color("#937749")

# Drag data is scoped to this panel; no external payload accepted.
class ItemButton extends Button:
	var owner_panel: Control
	var item_id: String = ""
	var slot_id: String = ""
	var backpack: bool = false

	func _get_drag_data(_position: Vector2) -> Variant:
		if item_id.is_empty() or owner_panel == null:
			return null
		var preview := Label.new()
		preview.text = text
		preview.add_theme_color_override("font_color", Color("#e5c181"))
		set_drag_preview(preview)
		return {"panel": owner_panel.get_instance_id(), "id": item_id, "slot": slot_id}

	func _can_drop_data(_position: Vector2, data: Variant) -> bool:
		if owner_panel == null:
			return false
		return owner_panel.can_move(data, slot_id, backpack)

	func _drop_data(_position: Vector2, data: Variant) -> void:
		owner_panel.move_item(data, slot_id, backpack)


var inventory: Dictionary = {}
var selected: String = ""
var slot_buttons: Dictionary = {}
var bag_list: VBoxContainer
var hero_label: Label
var status: Label
var explanation: Label
var stats: Dictionary = {}
var save_button: Button
var remove_button: Button
var equip_button: Button
var add_dialog: ConfirmationDialog
var add_name: LineEdit
var add_slot: OptionButton
var add_quantity: SpinBox
var add_error: Label
var refresh_pending := false

func _ready() -> void:
	horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_build()

func style(color: Color, outline: Color = BORDER) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = outline
	box.set_border_width_all(1)
	box.set_corner_radius_all(4)
	box.set_content_margin_all(9)
	return box

func label(parent: Control, message: String, size_value: int = 18, color: Color = GOLD) -> Label:
	var node := Label.new()
	node.text = message
	node.add_theme_font_size_override("font_size", size_value)
	node.add_theme_color_override("font_color", color)
	parent.add_child(node)
	return node

func button(parent: Control, message: String) -> Button:
	var node := Button.new()
	node.text = message
	node.custom_minimum_size.y = 40
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(node)
	return node

func block(parent: Control, heading: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", style(DARK))
	parent.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	panel.add_child(column)
	label(column, heading, 19)
	column.add_child(HSeparator.new())
	return column

func _build() -> void:
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 920
	panel.add_theme_stylebox_override("panel", style(PANEL))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var title := label(column, "СНАРЯЖЕНИЕ ГЕРОЯ", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_label = label(column, "Этап 4 из 4", 15, MUTED)
	hero_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	column.add_child(row)
	var left := block(row, "ЭКИПИРОВКА")
	left.custom_minimum_size.x = 400
	for i in range(Inventory.SLOTS.size()):
		var slot: String = Inventory.SLOTS[i]
		var line := HBoxContainer.new()
		left.add_child(line)
		var heading := label(line, Inventory.SLOT_NAMES[i], 16, MUTED)
		heading.custom_minimum_size.x = 142
		var target := ItemButton.new()
		target.owner_panel = self
		target.slot_id = slot
		target.custom_minimum_size.y = 39
		target.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		target.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		line.add_child(target)
		target.pressed.connect(_slot_clicked.bind(slot))
		slot_buttons[slot] = target
	var right := block(row, "РЮКЗАК")
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 190
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	bag_list = VBoxContainer.new()
	bag_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(bag_list)
	var target := ItemButton.new()
	target.owner_panel = self
	target.backpack = true
	target.text = "Вернуть предмет сюда"
	target.custom_minimum_size.y = 34
	target.add_theme_font_size_override("font_size", 14)
	right.add_child(target)
	target.pressed.connect(func(): selected = ""; _refresh())
	var row_actions := HBoxContainer.new()
	right.add_child(row_actions)
	button(row_actions, "Добавить").pressed.connect(_open_add)
	equip_button = button(row_actions, "Надеть")
	equip_button.pressed.connect(_equip_selected)
	remove_button = button(row_actions, "Удалить 1")
	remove_button.pressed.connect(_remove_selected)
	explanation = label(column, "Перетащите предмет в подходящий слот или выберите его и нажмите «Надеть».", 15, MUTED)
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(HSeparator.new())
	label(column, "БОЕВЫЕ ПАРАМЕТРЫ", 18)
	var battle := HBoxContainer.new()
	column.add_child(battle)
	for pair in [["hp","Макс. здоровье"],["ac","Класс брони"],["speed","Скорость (футы)"],["gold","Золото"]]:
		var key: String = pair[0]
		var field := VBoxContainer.new()
		field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		battle.add_child(field)
		label(field, pair[1], 15, MUTED)
		var spin := SpinBox.new()
		spin.min_value = Inventory.STATS[key][0]
		spin.max_value = Inventory.STATS[key][1]
		spin.step = 1
		spin.custom_minimum_size.y = 38
		field.add_child(spin)
		stats[key] = spin
		spin.value_changed.connect(_stat_changed.bind(key))
	label(column, "Боевые значения редактируются вручную; смена вещей пока их не пересчитывает.", 14, MUTED)
	status = label(column, "", 15)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(HSeparator.new())
	var footer := HBoxContainer.new()
	column.add_child(footer)
	button(footer, "Назад — предыстория").pressed.connect(func(): back_requested.emit())
	save_button = button(footer, "Сохранить")
	save_button.pressed.connect(func(): save_requested.emit())
	button(footer, "Лист героя").pressed.connect(func(): sheet_requested.emit())
	button(footer, "Мои персонажи").pressed.connect(func(): collection_requested.emit())

func set_inventory(data: Dictionary, hero: String) -> void:
	inventory = data
	selected = ""
	hero_label.text = "Этап 4 из 4  •  " + hero
	for key in stats:
		stats[key].set_value_no_signal(float(inventory[key]))
	status.text = ""
	_refresh()

func _stat_changed(value: float, key: String) -> void:
	if not inventory.is_empty():
		inventory[key] = int(value)
		status.text = ""

func _refresh() -> void:
	if inventory.is_empty():
		return
	for slot in slot_buttons:
		var node: ItemButton = slot_buttons[slot]
		node.item_id = str(inventory["equipped"].get(slot, ""))
		node.text = "Свободно" if node.item_id.is_empty() else str(inventory["items"][node.item_id]["name"])
		node.tooltip_text = "Перетащите сюда подходящий предмет" if node.item_id.is_empty() else node.text + " — нажмите, чтобы снять"
	for child in bag_list.get_children():
		bag_list.remove_child(child)
		child.queue_free()
	if Inventory.available(inventory, selected) <= 0:
		selected = ""
	for id in inventory["items"]:
		var quantity := Inventory.available(inventory, id)
		if quantity <= 0:
			continue
		var item: Dictionary = inventory["items"][id]
		var node := ItemButton.new()
		node.owner_panel = self
		node.item_id = id
		node.backpack = true
		node.text = "%s  ×%d" % [item["name"], quantity]
		node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		node.tooltip_text = str(item["name"])
		node.custom_minimum_size.y = 35
		node.alignment = HORIZONTAL_ALIGNMENT_LEFT
		if id == selected:
			node.add_theme_stylebox_override("normal", style(Color("#51402a"), GOLD))
		node.pressed.connect(_select.bind(id))
		bag_list.add_child(node)
	if bag_list.get_child_count() == 0:
		label(bag_list, "Рюкзак пуст", 16, MUTED)
	remove_button.disabled = selected.is_empty()
	equip_button.disabled = selected.is_empty() or str(inventory["items"].get(selected, {}).get("slot", "")).is_empty()

func _select(id: String) -> void:
	selected = "" if selected == id else id
	_refresh()

func _slot_clicked(slot: String) -> void:
	if not selected.is_empty():
		if Inventory.equip(inventory, selected, slot):
			selected = ""
			status.text = "Предмет экипирован"
		else:
			status.text = "Предмет не подходит к этому слоту"
	elif Inventory.unequip(inventory, slot):
		status.text = "Предмет возвращён в рюкзак"
	_refresh()

func _equip_selected() -> void:
	if not selected.is_empty() and inventory["items"].has(selected):
		_slot_clicked(str(inventory["items"][selected]["slot"]))

func _remove_selected() -> void:
	if Inventory.remove_one(inventory, selected):
		status.text = "Один предмет удалён"
	_refresh()

func can_move(data: Variant, slot: String, bag: bool) -> bool:
	if not data is Dictionary or data.get("panel") != get_instance_id() or inventory.is_empty():
		return false
	var id: String = str(data.get("id",""))
	var source: String = str(data.get("slot",""))
	if not inventory["items"].has(id):
		return false
	if bag:
		return not source.is_empty() and inventory["equipped"].get(source) == id
	return source.is_empty() and Inventory.SLOTS.has(slot) and inventory["items"][id]["slot"] == slot and Inventory.available(inventory, id) > 0

func move_item(data: Variant, slot: String, bag: bool) -> void:
	if not can_move(data, slot, bag):
		return
	if bag:
		Inventory.unequip(inventory, str(data["slot"]))
		status.text = "Предмет возвращён в рюкзак"
	else:
		Inventory.equip(inventory, str(data["id"]), slot)
		status.text = "Предмет экипирован"
	selected = ""
	# Drag source must survive until the viewport finishes the drop.
	if not refresh_pending:
		refresh_pending = true
		_finish_drag.call_deferred()

func _finish_drag() -> void:
	refresh_pending = false
	_refresh()

func _open_add() -> void:
	if add_dialog == null:
		add_dialog = ConfirmationDialog.new()
		add_dialog.title = "ДОБАВИТЬ ПРЕДМЕТ"
		add_dialog.ok_button_text = "Добавить"
		add_dialog.cancel_button_text = "Отмена"
		add_dialog.dialog_hide_on_ok = false
		add_child(add_dialog)
		var form := VBoxContainer.new()
		form.custom_minimum_size.x = 380
		add_dialog.add_child(form)
		label(form, "Название", 16)
		add_name = LineEdit.new()
		add_name.max_length = 60
		form.add_child(add_name)
		label(form, "Тип предмета", 16)
		add_slot = OptionButton.new()
		add_slot.add_item("Обычный предмет")
		for title in Inventory.SLOT_NAMES:
			add_slot.add_item(title)
		form.add_child(add_slot)
		label(form, "Количество", 16)
		add_quantity = SpinBox.new()
		add_quantity.min_value = 1
		add_quantity.max_value = 999
		form.add_child(add_quantity)
		add_error = label(form, "", 14)
		add_dialog.confirmed.connect(_add_item)
	add_name.text = ""
	add_slot.select(0)
	add_quantity.value = 1
	add_error.text = ""
	add_dialog.popup_centered()
	add_name.grab_focus()

func _add_item() -> void:
	var slot: String = "" if add_slot.selected == 0 else Inventory.SLOTS[add_slot.selected - 1]
	var id := Inventory.add_item(inventory, add_name.text, slot, int(add_quantity.value))
	if id.is_empty():
		add_error.text = "Введите название или проверьте лимит предметов."
		return
	add_dialog.hide()
	selected = id
	status.text = "Предмет добавлен"
	_refresh()
