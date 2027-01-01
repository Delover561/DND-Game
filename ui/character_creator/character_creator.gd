extends Control

signal lobby_character_selected(id: String)
var lobby_mode: bool = false

const Sheet = preload("res://ui/character_sheet/character_sheet.tscn")
const Inventory = preload("res://core/characters/character_inventory.gd")
const EquipmentPanel = preload("res://ui/character_creator/equipment_panel.gd")
const CharacterStore = preload("res://core/saves/character_store.gd")
const KEYS: Array[String] = ["strength","dexterity","constitution","intelligence","wisdom","charisma"]
const TITLES: Array[String] = ["Сила","Ловкость","Телосложение","Интеллект","Мудрость","Харизма"]
const ATTRIBUTES_SCENE = preload("res://ui/character_creator/attributes_ritual.tscn")

const GOLD := Color("#e5c181")
const BACKGROUND := Color("#141510")
const PANEL := Color("#211c16")
const BORDER := Color("#937749")

const PORTRAIT_PATH = "res://assets/characters/portraits"

const RACES = [
	"Человек",
	"Эльф",
	"Дварф",
	"Полурослик",
	"Полуорк"
]

const RACE_IDS = [
	"human",
	"elf",
	"dwarf",
	"halfling",
	"half_orc"
]

const CLASSES = [
	"Воин",
	"Маг",
	"Плут",
	"Жрец",
	"Следопыт",
	"Паладин"
]

const CLASS_IDS = [
	"warrior",
	"mage",
	"rogue",
	"cleric",
	"ranger",
	"paladin"
]

const GENDER_IDS = ["male", "female"]

var name_input: LineEdit
var race_option: OptionButton
var class_option: OptionButton
var gender_option: OptionButton

var portrait_preview: TextureRect
var portrait_status: Label
var portrait_buttons: Array[Button] = []

var upload_dialog: FileDialog
var selected_portrait: Texture2D
var custom_portrait: bool = false
var selected_portrait_path: String = ""

var identity_page: ScrollContainer
var ritual_page: Control
var story_page: ScrollContainer
var identity_status: Label
var story_name: Label
var story_details: Label
var story_stats: Label
var story_portrait: TextureRect
var story_input: TextEdit
var current_step: int = 1
var attribute_method: String = "ritual"
var manual_page: ScrollContainer
var manual_fields: Array[SpinBox] = []
var manual_modifiers: Array[Label] = []
var sheet_page: Control
var equipment_page: ScrollContainer
var equipment_data: Dictionary = {}
var saved_id: String = ""
var save_status: Label
var saved_dialog: AcceptDialog
var saved_list: ItemList
var saved_entries: Array[Dictionary] = []
var confirm_dialog: ConfirmationDialog
var confirmed_action: Callable


func _ready() -> void:
	build_theme()
	build_interface()
	create_upload_dialog()
	refresh_gallery()


func build_theme() -> void:
	var ui_theme := Theme.new()

	ui_theme.default_font_size = 18

	ui_theme.set_color(
		"font_color", "Label", GOLD
	)

	for type in ["Button", "OptionButton", "LineEdit"]:
		ui_theme.set_color(
			"font_color", type, GOLD
		)

		ui_theme.set_stylebox(
			"normal", type,
			create_style(Color("#30271c"))
		)

		ui_theme.set_stylebox(
			"hover", type,
			create_style(Color("#51402a"))
		)

		ui_theme.set_stylebox(
			"pressed", type,
			create_style(Color("#443522"))
		)

		ui_theme.set_stylebox(
			"disabled", type,
			create_style(PANEL)
		)

		ui_theme.set_stylebox(
			"focus", type,
			create_style(Color.TRANSPARENT)
		)

	theme = ui_theme


func create_style(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()

	style.bg_color = color
	style.border_color = BORDER

	style.set_border_width_all(2)
	style.set_corner_radius_all(4)
	style.set_content_margin_all(10)

	return style


func build_interface() -> void:
	var background := ColorRect.new()

	background.color = BACKGROUND
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE

	add_child(background)

	background.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var scroll := ScrollContainer.new()
	identity_page = scroll
	add_child(scroll)

	scroll.set_anchors_and_offsets_preset(
		Control.PRESET_FULL_RECT
	)

	var center := CenterContainer.new()

	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL

	scroll.add_child(center)

	var panel := PanelContainer.new()

	panel.custom_minimum_size.x = 920

	panel.add_theme_stylebox_override(
		"panel",
		create_style(PANEL)
	)

	center.add_child(panel)

	var content := VBoxContainer.new()

	content.add_theme_constant_override(
		"separation", 9
	)

	panel.add_child(content)

	var title := Label.new()

	title.text = "СОЗДАНИЕ ПЕРСОНАЖА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	title.add_theme_font_size_override(
		"font_size", 32
	)

	content.add_child(title)
	var step_label := Label.new()
	step_label.text = "Этап 1 из 4  •  Личность"
	step_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	step_label.add_theme_font_size_override("font_size", 15)
	step_label.add_theme_color_override("font_color", Color("#b9a17c"))
	content.add_child(step_label)
	content.add_child(HSeparator.new())

	var columns := HBoxContainer.new()

	columns.add_theme_constant_override(
		"separation", 20
	)

	content.add_child(columns)

	build_portrait_panel(columns)
	build_character_panel(columns)

	content.add_child(HSeparator.new())
	identity_status = Label.new()
	identity_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	identity_status.add_theme_font_size_override("font_size", 15)
	content.add_child(identity_status)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	content.add_child(actions)
	navigation_button(actions, "Мои персонажи").pressed.connect(_show_saved)
	navigation_button(actions, "Внести готового персонажа").pressed.connect(_open_manual)
	navigation_button(actions, "Далее — ритуал").pressed.connect(_open_ritual)
	name_input.text_changed.connect(func(_value: String): identity_status.text = "")


func build_portrait_panel(parent: Control) -> void:
	var column := VBoxContainer.new()

	column.custom_minimum_size.x = 300

	column.add_theme_constant_override(
		"separation", 10
	)

	parent.add_child(column)

	add_label(column, "Портрет персонажа")

	var frame := PanelContainer.new()

	frame.add_theme_stylebox_override(
		"panel",
		create_style(BACKGROUND)
	)

	column.add_child(frame)

	portrait_preview = TextureRect.new()

	portrait_preview.custom_minimum_size = Vector2(280, 280)

	portrait_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE

	portrait_preview.stretch_mode = (
		TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	)

	frame.add_child(portrait_preview)

	portrait_status = Label.new()
	portrait_status.text = "Портрет не выбран"

	portrait_status.horizontal_alignment = (
		HORIZONTAL_ALIGNMENT_CENTER
	)

	column.add_child(portrait_status)

	var upload_button := Button.new()

	upload_button.text = "Загрузить свой портрет"
	upload_button.custom_minimum_size.y = 44

	upload_button.pressed.connect(
		func():
			upload_dialog.popup_centered_ratio(0.8)
	)

	column.add_child(upload_button)


func build_character_panel(parent: Control) -> void:
	var column := VBoxContainer.new()

	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	column.add_theme_constant_override(
		"separation", 5
	)

	parent.add_child(column)

	add_label(column, "Имя персонажа")

	name_input = LineEdit.new()

	name_input.placeholder_text = "Введите имя"
	name_input.max_length = 32

	column.add_child(name_input)

	add_label(column, "Раса")
	race_option = create_option(column, RACES)

	add_label(column, "Класс")
	class_option = create_option(column, CLASSES)

	add_label(column, "Внешность")

	gender_option = create_option(
		column,
		["Мужская", "Женская"]
	)

	column.add_child(HSeparator.new())

	add_label(column, "Доступные портреты")

	var gallery := HBoxContainer.new()

	gallery.add_theme_constant_override(
		"separation", 8
	)

	column.add_child(gallery)

	for index in range(3):
		var button := Button.new()

		button.custom_minimum_size = Vector2(130, 110)

		button.size_flags_horizontal = (
			Control.SIZE_EXPAND_FILL
		)

		button.expand_icon = true

		button.pressed.connect(
			select_portrait.bind(index)
		)

		gallery.add_child(button)

		portrait_buttons.append(button)


func add_label(parent: Control, value: String) -> void:
	var label := Label.new()

	label.text = value
	parent.add_child(label)


func create_option(
	parent: Control,
	values: Array
) -> OptionButton:

	var option := OptionButton.new()

	for value in values:
		option.add_item(str(value))

	option.custom_minimum_size.y = 42

	option.item_selected.connect(
		func(_index):
			refresh_gallery()
	)

	parent.add_child(option)

	return option


func get_portrait_path(index: int) -> String:
	return "%s/%s/%s/%s/%02d.png" % [
		PORTRAIT_PATH,
		RACE_IDS[race_option.selected],
		CLASS_IDS[class_option.selected],
		GENDER_IDS[gender_option.selected],
		index + 1
	]


func refresh_gallery() -> void:
	for index in range(portrait_buttons.size()):
		var button := portrait_buttons[index]
		var path := get_portrait_path(index)

		button.icon = null

		if ResourceLoader.exists(path):
			button.icon = load(path) as Texture2D
			button.text = ""
			button.disabled = button.icon == null
		else:
			button.text = "Портрет %d\nНет изображения" % (
				index + 1
			)

			button.disabled = true

	if not custom_portrait:
		selected_portrait = null
		selected_portrait_path = ""
		portrait_preview.texture = null
		portrait_status.text = "Портрет не выбран"

		for index in range(portrait_buttons.size()):
			if not portrait_buttons[index].disabled:
				select_portrait(index)
				break


func select_portrait(index: int) -> void:
	var path := get_portrait_path(index)

	if not ResourceLoader.exists(path):
		return

	selected_portrait = load(path) as Texture2D

	if selected_portrait == null:
		return

	custom_portrait = false
	selected_portrait_path = path

	portrait_preview.texture = selected_portrait

	portrait_status.text = "Портрет %d" % (index + 1)


func create_upload_dialog() -> void:
	upload_dialog = FileDialog.new()

	upload_dialog.title = "Выбор портрета"
	upload_dialog.access = FileDialog.ACCESS_FILESYSTEM
	upload_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE

	upload_dialog.filters = PackedStringArray([
		"*.png ; PNG",
		"*.jpg, *.jpeg ; JPEG",
	"*.webp ; WEBP"
	])

	upload_dialog.file_selected.connect(
		load_custom_portrait
	)

	add_child(upload_dialog)


func load_custom_portrait(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)

	if file == null:
		portrait_status.text = "Не удалось открыть файл"
		return

	if file.get_length() > 10 * 1024 * 1024:
		portrait_status.text = "Размер файла больше 10 МБ"
		file.close()
		return

	file.close()

	var image := Image.new()
	var error := image.load(path)

	if error != OK or image.is_empty():
		portrait_status.text = "Не удалось загрузить изображение"
		return

	var largest: int = maxi(
		image.get_width(),
		image.get_height()
	)

	if largest > 512:
		var ratio := 512.0 / float(largest)

		image.resize(
			maxi(1, roundi(image.get_width() * ratio)),
			maxi(1, roundi(image.get_height() * ratio)),
			Image.INTERPOLATE_LANCZOS
		)

	selected_portrait = ImageTexture.create_from_image(
		image
	)

	portrait_preview.texture = selected_portrait

	custom_portrait = true
	selected_portrait_path = ""

	portrait_status.text = "Собственный портрет"


# Navigation retains each page instance instead of changing scenes.
func navigation_button(parent: Control, message: String) -> Button:
	var button := Button.new()
	button.text = message
	button.custom_minimum_size.y = 42
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(button)
	return button


func _open_ritual() -> void:
	if equipment_page != null:
		equipment_page.hide()
	if name_input.text.strip_edges().is_empty():
		identity_status.text = "Введите имя персонажа"
		name_input.grab_focus()
		return
	attribute_method = "ritual"
	if manual_page != null:
		manual_page.hide()
	_ensure_ritual()
	identity_page.hide()
	if story_page != null:
		story_page.hide()
	ritual_page.set_page_active(true)
	current_step = 2


func _ensure_ritual() -> void:
	if ritual_page == null:
		ritual_page = ATTRIBUTES_SCENE.instantiate()
		ritual_page.embedded = true
		add_child(ritual_page)
		ritual_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ritual_page.back_requested.connect(_open_identity)
		ritual_page.continue_requested.connect(_open_story)


func _open_identity() -> void:
	if equipment_page != null:
		equipment_page.hide()
	if manual_page != null:
		manual_page.hide()
	if ritual_page != null:
		ritual_page.set_page_active(false)
	if story_page != null:
		story_page.hide()
	identity_page.show()
	current_step = 1


func _open_story() -> void:
	if equipment_page != null:
		equipment_page.hide()
	var attrs := _collect_attributes()
	if attrs.size() != 6:
		return
	if story_page == null:
		_build_story_page()
	identity_page.hide()
	if ritual_page != null:
		ritual_page.set_page_active(false)
	if manual_page != null:
		manual_page.hide()
	story_name.text = name_input.text.strip_edges()
	story_details.text = "%s  •  %s  •  %s" % [
		RACES[race_option.selected],
		CLASSES[class_option.selected],
		"Мужская внешность" if gender_option.selected == 0 else "Женская внешность"
	]
	story_portrait.texture = selected_portrait
	var parts := PackedStringArray()
	for index in range(6):
		var key: String = KEYS[index]
		parts.append("%s: %d" % [TITLES[index], int(attrs[key])])
	story_stats.text = "
".join(parts)
	save_status.text = ""
	story_page.show()
	current_step = 3


func _build_story_page() -> void:
	story_page = ScrollContainer.new()
	add_child(story_page)
	story_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	story_page.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 920
	panel.add_theme_stylebox_override("panel", create_style(PANEL))
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 12)
	panel.add_child(content)

	var title := Label.new()
	title.text = "ПРЕДЫСТОРИЯ ПЕРСОНАЖА"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 30)
	content.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "Этап 3 из 4  •  История героя"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 15)
	subtitle.add_theme_color_override("font_color", Color("#b9a17c"))
	content.add_child(subtitle)
	content.add_child(HSeparator.new())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	content.add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 260
	left.add_theme_constant_override("separation", 8)
	row.add_child(left)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", create_style(BACKGROUND))
	left.add_child(frame)
	story_portrait = TextureRect.new()
	story_portrait.custom_minimum_size = Vector2(220, 220)
	story_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	story_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(story_portrait)
	story_name = Label.new()
	story_name.add_theme_font_size_override("font_size", 23)
	story_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	left.add_child(story_name)
	story_details = Label.new()
	story_details.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	story_details.add_theme_font_size_override("font_size", 15)
	left.add_child(story_details)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 8)
	row.add_child(right)
	add_label(right, "Характеристики")
	story_stats = Label.new()
	story_stats.add_theme_font_size_override("font_size", 16)
	right.add_child(story_stats)
	add_label(right, "История героя")
	story_input = TextEdit.new()
	story_input.custom_minimum_size.y = 168
	story_input.placeholder_text = "Откуда родом герой? Что привело его в приключение?"
	story_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	story_input.add_theme_color_override("font_color", GOLD)
	story_input.add_theme_stylebox_override("normal", create_style(BACKGROUND))
	right.add_child(story_input)
	content.add_child(HSeparator.new())
	var note := Label.new()
	note.text = "Далее выберите снаряжение и сохраните героя в коллекции."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.add_theme_font_size_override("font_size", 14)
	note.add_theme_color_override("font_color", Color("#b9a17c"))
	content.add_child(note)
	save_status = Label.new()
	save_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	save_status.add_theme_font_size_override("font_size", 15)
	content.add_child(save_status)
	story_input.text_changed.connect(func(): save_status.text = "")
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	content.add_child(actions)
	navigation_button(actions, "Назад — характеристики").pressed.connect(_back_from_story)
	navigation_button(actions, "Далее — снаряжение").pressed.connect(_open_equipment)
	navigation_button(actions, "Мои персонажи").pressed.connect(_show_saved)


# Runtime draft for future save / equipment integration. Texture is kept in
# memory so custom portraits survive navigation without copying source files.
func get_character_draft() -> Dictionary:
	var attrs := _collect_attributes()
	return {
		"name": name_input.text.strip_edges(),
		"race": RACE_IDS[race_option.selected],
		"class": CLASS_IDS[class_option.selected],
		"gender": GENDER_IDS[gender_option.selected],
		"portrait_path": selected_portrait_path,
		"portrait_texture": selected_portrait,
		"custom_portrait": custom_portrait,
		"attributes": attrs,
		"attribute_method": attribute_method,
		"backstory": story_input.text if story_input != null else "",
		"inventory": equipment_data.duplicate(true)
	}


func _collect_attributes() -> Dictionary:
	if attribute_method == "manual":
		var attrs: Dictionary = {}
		for index in range(manual_fields.size()):
			attrs[KEYS[index]] = int(manual_fields[index].value)
		return attrs
	if ritual_page != null:
		return ritual_page.get_attributes()
	return {}


func _open_manual() -> void:
	if equipment_page != null:
		equipment_page.hide()
	if name_input.text.strip_edges().is_empty():
		identity_status.text = "Введите имя персонажа"
		_open_identity()
		name_input.grab_focus()
		return
	attribute_method = "manual"
	if manual_page == null:
		_build_manual_page()
	identity_page.hide()
	if ritual_page != null:
		ritual_page.set_page_active(false)
	if story_page != null:
		story_page.hide()
	manual_page.show()
	current_step = 2


func _build_manual_page() -> void:
	manual_page = ScrollContainer.new()
	add_child(manual_page)
	manual_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	manual_page.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 680
	panel.add_theme_stylebox_override("panel", create_style(PANEL))
	center.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)
	var heading := Label.new()
	heading.text = "ХАРАКТЕРИСТИКИ ГОТОВОГО ГЕРОЯ"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 26)
	content.add_child(heading)
	add_label(content, "Этап 2 из 4  •  Перенесите итоговые значения из листа персонажа (1–30).")
	content.add_child(HSeparator.new())
	for index in range(6):
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		content.add_child(line)
		var title := Label.new()
		title.text = TITLES[index]
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(title)
		var spin := SpinBox.new()
		spin.min_value = 1
		spin.max_value = 30
		spin.step = 1
		spin.value = 10
		spin.custom_minimum_size = Vector2(115, 44)
		line.add_child(spin)
		manual_fields.append(spin)
		var modifier := Label.new()
		modifier.custom_minimum_size.x = 120
		modifier.text = "Мод.: +0"
		line.add_child(modifier)
		manual_modifiers.append(modifier)
		spin.value_changed.connect(_on_manual_changed.bind(index))
	content.add_child(HSeparator.new())
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	content.add_child(actions)
	navigation_button(actions, "Назад").pressed.connect(_open_identity)
	navigation_button(actions, "Далее — предыстория").pressed.connect(_open_story)


func _on_manual_changed(value: float, index: int) -> void:
	manual_modifiers[index].text = "Мод.: %+d" % floori((value - 10.0) / 2.0)


func _back_from_story() -> void:
	if attribute_method == "manual":
		_open_manual()
	else:
		_open_ritual()


func _open_equipment() -> void:
	if sheet_page != null:
		sheet_page.hide()
	var attrs := _collect_attributes()
	if attrs.size() != 6:
		return
	if equipment_data.is_empty():
		equipment_data = Inventory.starting(CLASS_IDS[class_option.selected], attrs, RACE_IDS[race_option.selected], attribute_method == "manual")
	if equipment_page == null:
		equipment_page = EquipmentPanel.new()
		add_child(equipment_page)
		equipment_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		equipment_page.back_requested.connect(_open_story)
		equipment_page.save_requested.connect(_save_for_lobby if lobby_mode else _save_character)
		if lobby_mode:
			equipment_page.save_button.text = "Сохранить и выбрать"
		equipment_page.sheet_requested.connect(_open_sheet)
		equipment_page.collection_requested.connect(_show_saved)
	story_page.hide()
	identity_page.hide()
	if manual_page != null:
		manual_page.hide()
	if ritual_page != null:
		ritual_page.set_page_active(false)
	equipment_page.set_inventory(equipment_data, name_input.text.strip_edges())
	equipment_page.show()
	current_step = 4


func _open_sheet() -> void:
	if not _save_character():
		return
	if sheet_page == null:
		sheet_page = Sheet.instantiate()
		sheet_page.embedded = true
		add_child(sheet_page)
		sheet_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		sheet_page.back_requested.connect(_open_equipment)
	if sheet_page.open_character(saved_id):
		equipment_page.hide()
		sheet_page.show()
		current_step = 5
	else:
		sheet_page.hide()
		equipment_page.status.text = "Не удалось открыть сохранённого героя"


func _save_for_lobby() -> void:
	if _save_character():
		lobby_character_selected.emit(saved_id)


func _save_character() -> bool:
	var message: Label = equipment_page.status if equipment_page != null and current_step == 4 else save_status
	var result := CharacterStore.save_character(get_character_draft(), saved_id)
	if int(result.get("error", FAILED)) != OK:
		message.text = "Не удалось сохранить персонажа. Проверьте данные."
		return false
	saved_id = str(result["id"])
	message.text = "Персонаж сохранён"
	return true


func _show_saved() -> void:
	if saved_dialog == null:
		saved_dialog = AcceptDialog.new()
		saved_dialog.title = "МОИ ПЕРСОНАЖИ"
		saved_dialog.ok_button_text = "Закрыть"
		saved_dialog.unresizable = true
		saved_dialog.theme = theme
		add_child(saved_dialog)
		saved_list = ItemList.new()
		saved_list.custom_minimum_size = Vector2(560, 280)
		saved_dialog.add_child(saved_list)
		saved_dialog.add_button("Открыть", true, "open")
		saved_dialog.add_button("Новый персонаж", true, "new")
		saved_dialog.custom_action.connect(_on_saved_action)
		saved_list.item_activated.connect(func(_index: int): _on_saved_action("open"))
	saved_entries = CharacterStore.list_characters()
	saved_list.clear()
	for entry in saved_entries:
		var race_index := RACE_IDS.find(entry["race"])
		var class_index := CLASS_IDS.find(entry["class"])
		saved_list.add_item("%s — %s / %s" % [entry["name"], RACES[race_index], CLASSES[class_index]])
	if saved_entries.is_empty():
		saved_list.add_item("Пока нет сохранённых персонажей")
		saved_list.set_item_disabled(0,true)
	saved_dialog.popup_centered()


func _on_saved_action(action: StringName) -> void:
	var callback: Callable
	if action == "new":
		callback = _new_character
	elif action == "open":
		var selection := saved_list.get_selected_items()
		if selection.is_empty() or selection[0] >= saved_entries.size():
			return
		var data := CharacterStore.load_character(str(saved_entries[selection[0]]["id"]))
		if data.is_empty():
			return
		callback = _load_character.bind(data)
	else:
		return
	saved_dialog.hide()
	# Never silently discard an existing local draft when switching characters.
	if not name_input.text.strip_edges().is_empty() or not _collect_attributes().is_empty() or selected_portrait != null:
		confirmed_action = callback
		if confirm_dialog == null:
			confirm_dialog = ConfirmationDialog.new()
			confirm_dialog.title = "Смена персонажа"
			confirm_dialog.dialog_text = "Несохранённые изменения текущего героя могут быть потеряны. Продолжить?"
			confirm_dialog.ok_button_text = "Продолжить"
			confirm_dialog.cancel_button_text = "Отмена"
			confirm_dialog.theme = theme
			add_child(confirm_dialog)
			confirm_dialog.confirmed.connect(_on_confirm_switch)
		confirm_dialog.popup_centered()
	else:
		callback.call()


func _on_confirm_switch() -> void:
	if confirmed_action.is_valid():
		confirmed_action.call()
	confirmed_action = Callable()


func _new_character() -> void:
	if sheet_page != null:
		sheet_page.hide()
	equipment_data = {}
	saved_id = ""
	attribute_method = "ritual"
	name_input.text = ""
	race_option.select(0)
	class_option.select(0)
	gender_option.select(0)
	custom_portrait = false
	selected_portrait = null
	selected_portrait_path = ""
	refresh_gallery()
	if ritual_page != null:
		ritual_page._on_reset_pressed()
	for field in manual_fields:
		field.value = 10
	if story_input != null:
		story_input.text = ""
		save_status.text = ""
	identity_status.text = ""
	_open_identity()


func _load_character(data: Dictionary) -> void:
	_new_character()
	saved_id = str(data["id"])
	name_input.text = str(data["name"])
	race_option.select(RACE_IDS.find(data["race"]))
	class_option.select(CLASS_IDS.find(data["class"]))
	gender_option.select(GENDER_IDS.find(data["gender"]))
	refresh_gallery()
	# Restore the selected gallery entry rather than the default entry.
	var path: String = str(data["portrait_path"])
	var matched := false
	if bool(data["custom_portrait"]):
		var bytes: PackedByteArray = data["portrait_png"]
		var image := Image.new()
		if not bytes.is_empty() and image.load_png_from_buffer(bytes) == OK and not image.is_empty():
			selected_portrait = ImageTexture.create_from_image(image)
			portrait_preview.texture = selected_portrait
			custom_portrait = true
			selected_portrait_path = ""
			portrait_status.text = "Собственный портрет"
			matched = true
	else:
		for index in range(3):
			if get_portrait_path(index) == path and ResourceLoader.exists(path):
				select_portrait(index)
				matched = true
				break
	if not matched:
		selected_portrait = null
		selected_portrait_path = ""
		custom_portrait = false
		portrait_preview.texture = null
		portrait_status.text = "Портрет не выбран"
	attribute_method = str(data["attribute_method"])
	if attribute_method == "manual":
		if manual_page == null:
			_build_manual_page()
		for index in range(6):
			manual_fields[index].value = int(data["attributes"][KEYS[index]])
	else:
		_ensure_ritual()
		ritual_page.restore_attributes(data["attributes"])
	_open_story()
	story_input.text = str(data["backstory"])
	equipment_data = data.get("inventory", {}).duplicate(true)
	_open_equipment()
	equipment_page.status.text = "Персонаж загружен"
