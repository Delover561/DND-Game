extends Control
## Sheet usable both in the editor and as an independent scene.
signal back_requested

const SkillPanel = preload("res://ui/character_sheet/skills_panel.gd")
const Store = preload("res://core/saves/character_store.gd")
const InventoryPanel = preload("res://ui/components/inventory_panel.gd")
const Items = preload("res://core/characters/inventory_actions.gd")
const Inventory = preload("res://core/characters/character_inventory.gd")
const Progress = preload("res://core/characters/character_progress.gd")
const GOLD := Color("#e5c181")
const MUTED := Color("#b9a17c")
const DARK := Color("#141510")
const PANEL := Color("#211c16")
const BORDER := Color("#937749")
const RACE_NAMES := {"human":"Человек","elf":"Эльф","dwarf":"Дварф","halfling":"Полурослик","half_orc":"Полуорк"}
const CLASS_NAMES := {"warrior":"Воин","mage":"Маг","rogue":"Плут","cleric":"Жрец","ranger":"Следопыт","paladin":"Паладин"}
const TITLES := ["Сила","Ловкость","Телосложение","Интеллект","Мудрость","Харизма"]

var embedded := false
var character_id := ""
var character: Dictionary = {}
var inventory: Dictionary = {}
var inventory_dialog: AcceptDialog
var local_inventory_panel: VBoxContainer
var progress: Dictionary = {}
var collection: OptionButton
var content: HBoxContainer
var empty_message: Label
var portrait: TextureRect
var portrait_placeholder: Label
var hero_name: Label
var hero_class: Label
var level_label: Label
var xp_label: Label
var xp_bar: ProgressBar
var hp_label: Label
var hp_bar: ProgressBar
var ac_label: Label
var speed_label: Label
var gold_label: Label
var attribute_labels: Array[Label] = []
var modifier_labels: Array[Label] = []
var amount_hp: SpinBox
var amount_xp: SpinBox
var status: Label
var equipment_text: Label
var bag_text: Label
var story_text: Label
var skill_panel: VBoxContainer
var sheet_button: Button
var magic := GOLD
var xp_dialog: ConfirmationDialog
var pending_xp := 0

func _ready() -> void:
	magic = InterfaceManager.get_accent()
	InterfaceManager.theme_changed.connect(_refresh_magic)
	_build()
	_show_empty("Выберите сохранённого героя." if not embedded else "")
	if not embedded:
		_refresh_collection()
	else:
		collection.hide()

func _style(bg: Color, outline: Color = BORDER, margin: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = outline
	s.set_border_width_all(1)
	s.set_corner_radius_all(4)
	s.set_content_margin_all(margin)
	return s

func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 17
	t.set_color("font_color","Label",GOLD)
	for kind in ["Button","OptionButton","LineEdit"]:
		t.set_color("font_color",kind,GOLD)
		t.set_color("font_hover_color",kind,GOLD)
		t.set_color("font_pressed_color",kind,GOLD)
		t.set_color("font_disabled_color",kind,Color("#786a55"))
		t.set_stylebox("normal",kind,_style(Color("#30271c")))
		t.set_stylebox("hover",kind,_style(Color("#433524")))
		t.set_stylebox("pressed",kind,_style(Color("#51402a")))
		t.set_stylebox("disabled",kind,_style(DARK,Color("#64543c")))
		t.set_stylebox("focus",kind,_style(Color.TRANSPARENT,GOLD,0))
	for state in ["tab_selected","tab_unselected","tab_hovered"]:
		t.set_stylebox(state,"TabContainer",_style(Color("#30271c") if state == "tab_selected" else DARK))
	t.set_color("font_selected_color","TabContainer",GOLD)
	t.set_color("font_unselected_color","TabContainer",MUTED)
	t.set_color("font_hovered_color","TabContainer",GOLD)
	t.set_stylebox("panel","TabContainer",_style(DARK))
	return t

func _label(parent: Control, title: String, font_size: int = 17, color: Color = GOLD, centered: bool = false) -> Label:
	var node := Label.new()
	node.text = title
	node.add_theme_font_size_override("font_size",font_size)
	node.add_theme_color_override("font_color",color)
	node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	parent.add_child(node)
	return node

func _button(parent: Control, title: String, action: Callable) -> Button:
	var node := Button.new()
	node.text = title
	node.custom_minimum_size.y = 36
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(node)
	node.pressed.connect(action)
	return node

func _column(parent: Control, width: int = 0) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.custom_minimum_size.x = width
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.add_theme_constant_override("separation",7)
	parent.add_child(node)
	return node

func _row(parent: Control) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation",7)
	parent.add_child(node)
	return node

func _card(parent: Control, width: int = 0) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = width
	panel.add_theme_stylebox_override("panel",_style(PANEL))
	parent.add_child(panel)
	return _column(panel)

func _bar(parent: Control, color: Color) -> ProgressBar:
	var node := ProgressBar.new()
	node.show_percentage = false
	node.custom_minimum_size.y = 9
	var bg := _style(DARK,BORDER,0)
	node.add_theme_stylebox_override("background",bg)
	node.add_theme_stylebox_override("fill",_style(color,color,0))
	parent.add_child(node)
	return node

func _spin(parent: Control, min_value: int, max_value: int, start: int) -> SpinBox:
	var field := SpinBox.new()
	field.min_value = min_value
	field.max_value = max_value
	field.step = 1
	field.value = start
	field.custom_minimum_size = Vector2(108,36)
	parent.add_child(field)
	return field

func _build() -> void:
	theme = _make_theme()
	var bg := ColorRect.new()
	bg.color = DARK
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)
	var frame := PanelContainer.new()
	frame.custom_minimum_size.x = 960
	frame.add_theme_stylebox_override("panel",_style(DARK,BORDER,10))
	center.add_child(frame)
	var main := _column(frame)
	_label(main,"ЛИСТ АВАНТЮРИСТА",29,GOLD,true)
	var toolbar := _row(main)
	collection = OptionButton.new()
	collection.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	collection.item_selected.connect(_collection_selected)
	toolbar.add_child(collection)
	sheet_button = _button(toolbar,"Редактор персонажа",_back)
	main.add_child(HSeparator.new())
	empty_message = _label(main,"",18,MUTED,true)
	empty_message.custom_minimum_size.y = 80
	empty_message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

	content = _row(main)
	var left := _card(content,270)
	left.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var picture := PanelContainer.new()
	picture.add_theme_stylebox_override("panel",_style(DARK))
	left.add_child(picture)
	portrait = TextureRect.new()
	portrait.custom_minimum_size = Vector2(230,178)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.add_child(portrait)
	portrait_placeholder = _label(picture,"Нет портрета",16,MUTED,true)
	portrait_placeholder.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hero_name = _label(left,"",24,GOLD,true)
	hero_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hero_class = _label(left,"",16,MUTED,true)
	left.add_child(HSeparator.new())
	level_label = _label(left,"Уровень 1",23,GOLD,true)
	xp_label = _label(left,"",15,MUTED,true)
	xp_bar = _bar(left,magic)
	_refresh_magic()
	var xp_row := _row(left)
	amount_xp = _spin(xp_row,0,Progress.MAX_XP,75)
	amount_xp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(xp_row,"+ Опыт",_gain_xp)
	_button(left,"Установить общий опыт",_confirm_xp)
	gold_label = _label(left,"Золото: 0",17,GOLD,true)

	var right := _column(content,620)
	var combat := _row(right)
	var health := _card(combat,225)
	_label(health,"Здоровье",16,MUTED,true)
	hp_label = _label(health,"",26,GOLD,true)
	hp_bar = _bar(health,Color("#b28d50"))
	var ac := _card(combat)
	_label(ac,"Класс брони",16,MUTED,true)
	ac_label = _label(ac,"",26,GOLD,true)
	var speed := _card(combat)
	_label(speed,"Скорость (футы)",16,MUTED,true)
	speed_label = _label(speed,"",26,GOLD,true)

	var hp_actions := _row(right)
	amount_hp = _spin(hp_actions,1,9999,1)
	_button(hp_actions,"Получить урон",func(): _change_health(-int(amount_hp.value)))
	_button(hp_actions,"Лечение",func(): _change_health(int(amount_hp.value)))
	_button(hp_actions,"Восстановить",_restore_health)
	_label(right,"ХАРАКТЕРИСТИКИ",17)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",7)
	grid.add_theme_constant_override("v_separation",7)
	right.add_child(grid)
	for title in TITLES:
		var cell := _card(grid)
		_label(cell,title,15,MUTED,true)
		attribute_labels.append(_label(cell,"—",24,GOLD,true))
		modifier_labels.append(_label(cell,"—",16,GOLD,true))

	var tabs := TabContainer.new()
	tabs.custom_minimum_size.y = 145
	right.add_child(tabs)
	var bag_scroll := ScrollContainer.new()
	bag_scroll.name = "Инвентарь"
	bag_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(bag_scroll)
	var bag_row := _row(bag_scroll)
	bag_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var gear := _column(bag_row,280)
	_label(gear,"Экипировка",17)
	equipment_text = _label(gear,"",15,MUTED)
	equipment_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var bag := _column(bag_row)
	_label(bag,"Рюкзак",17)
	bag_text = _label(bag,"",15,MUTED)
	bag_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_button(bag,"Открыть рюкзак",_open_inventory)
	var story_scroll := ScrollContainer.new()
	story_scroll.name = "Предыстория"
	story_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(story_scroll)
	story_text = _label(story_scroll,"",16,MUTED)
	story_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	skill_panel = SkillPanel.new()
	skill_panel.name = "Навыки и D20"
	tabs.add_child(skill_panel)
	status = _label(main,"",15,MUTED,true)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _refresh_collection() -> void:
	collection.clear()
	collection.add_item("Выберите героя")
	collection.set_item_disabled(0,true)
	for entry in Store.list_characters():
		collection.add_item("%s — %s" % [entry["name"], CLASS_NAMES.get(entry["class"],"")])
		collection.set_item_metadata(collection.item_count - 1,entry["id"])
	collection.select(0)
	if collection.item_count > 1:
		collection.select(1)
		_collection_selected(1)

func _collection_selected(index: int) -> void:
	if index > 0:
		open_character(str(collection.get_item_metadata(index)))

func _show_empty(message: String) -> void:
	content.hide()
	empty_message.text = message
	empty_message.show()
	status.text = ""

func open_character(id: String) -> bool:
	var loaded := Store.load_character(id)
	if loaded.is_empty():
		character_id = ""
		character = {}
		inventory = {}
		progress = {}
		_show_empty("Персонаж не найден. Откройте редактор или выберите другого героя.")
		return false
	character_id = id
	character = loaded
	inventory = Store.inventory_for(loaded)
	progress = Progress.adapted(loaded.get("progress",{}),int(inventory["hp"]))
	amount_hp.value = 1
	amount_xp.value = 75
	empty_message.hide()
	content.show()
	skill_panel.setup(id,Progress.attributes(loaded["attributes"],progress),loaded.get("skills",{}),Progress.actual(progress))
	_refresh_character()
	status.text = "Изменения здоровья и опыта сохраняются автоматически."
	return true

func _refresh_character() -> void:
	hero_name.text = str(character["name"])
	hero_class.text = "%s  •  %s" % [RACE_NAMES.get(character["race"],""),CLASS_NAMES.get(character["class"],"")]
	var path_name:=str(progress["advance"].get("subclass",""))
	if not path_name.is_empty(): hero_class.text+=" • "+path_name
	portrait.texture = null
	if bool(character.get("custom_portrait",false)):
		var data: PackedByteArray = character.get("portrait_png",PackedByteArray())
		var image := Image.new()
		if not data.is_empty() and image.load_png_from_buffer(data) == OK and not image.is_empty():
			portrait.texture = ImageTexture.create_from_image(image)
	else:
		var path := str(character.get("portrait_path",""))
		if not path.is_empty() and ResourceLoader.exists(path):
			portrait.texture = load(path) as Texture2D
	portrait_placeholder.visible = portrait.texture == null
	var attrs: Dictionary = Progress.attributes(character["attributes"],progress)
	for i in range(Store.KEYS.size()):
		var score := int(attrs[Store.KEYS[i]])
		attribute_labels[i].text = str(score)
		modifier_labels[i].text = "%+d" % Progress.modifier(score)
	ac_label.text = str(inventory["ac"])
	speed_label.text = str(inventory["speed"])
	gold_label.text = "Золото: %d" % int(inventory["gold"])
	var gear := PackedStringArray()
	for i in range(Inventory.SLOTS.size()):
		var id: String = str(inventory["equipped"].get(Inventory.SLOTS[i],""))
		gear.append("%s: %s" % [Inventory.SLOT_NAMES[i],"—" if id.is_empty() else inventory["items"][id]["name"]])
	equipment_text.text = "\n".join(gear)
	var bag := PackedStringArray()
	for id in inventory["items"]:
		var available := Inventory.available(inventory,id)
		if available > 0:
			bag.append("%s × %d" % [inventory["items"][id]["name"],available])
	bag_text.text = "Рюкзак пуст" if bag.is_empty() else "\n".join(bag)
	story_text.text = "История пока не записана." if str(character["backstory"]).strip_edges().is_empty() else str(character["backstory"])
	_refresh_progress()

func _refresh_progress() -> void:
	var max_hp := int(inventory["hp"])+int(progress["advance"]["hp_bonus"])
	var hp := int(progress["hp"])
	hp_label.text = "%d / %d" % [hp,max_hp]
	hp_bar.max_value = max_hp
	hp_bar.value = hp
	var xp := int(progress["xp"])
	var level := Progress.actual(progress)
	level_label.text = "Уровень %d" % level + (" • доступен %d"%Progress.level_for(xp) if Progress.level_for(xp)>level else "")
	if skill_panel != null and skill_panel.level != level:
		skill_panel.set_level(level)
	if level >= Progress.MAX_LEVEL:
		xp_label.text = "%d опыта  •  Макс. уровень" % xp
		xp_bar.max_value = 1
		xp_bar.value = 1
	else:
		var start := Progress.threshold(level)
		var finish := Progress.threshold(level + 1)
		xp_label.text = "%d / %d опыта" % [xp,finish]
		xp_bar.max_value = finish - start
		xp_bar.value = xp - start

func _refresh_magic() -> void:
	magic = InterfaceManager.get_accent()
	if xp_bar != null:
		var fill := _style(magic,magic,0)
		var glow := clampf(float(InterfaceManager.glow_intensity),0.0,2.0)
		fill.shadow_color = Color(magic.r,magic.g,magic.b,clampf(glow * 0.3,0.0,0.6))
		fill.shadow_size = roundi(4.0 * glow)
		xp_bar.add_theme_stylebox_override("fill",fill)

func _commit(next: Dictionary, message: String) -> void:
	if character_id.is_empty():
		return
	var before := Progress.level_for(int(progress["xp"]))
	var error := Store.update_progress(character_id,next)
	if error != OK:
		status.text = "Не удалось сохранить изменение. Попробуйте снова."
		return
	progress = next
	_refresh_progress()
	var after := Progress.level_for(int(progress["xp"]))
	status.text = message + ("  •  Доступен уровень %d!" % after if after > before else "")

func _change_health(delta: int) -> void:
	if not character_id.is_empty():
		_commit(Progress.changed_hp(progress,int(inventory["hp"]),delta),"Здоровье обновлено")

func _restore_health() -> void:
	if not character_id.is_empty():
		_commit(Progress.changed_hp(progress,int(inventory["hp"]),int(inventory["hp"])+int(progress["advance"]["hp_bonus"])),"Здоровье восстановлено")

func _gain_xp() -> void:
	if not character_id.is_empty():
		_commit(Progress.changed_xp(progress,int(inventory["hp"]),int(progress["xp"]) + int(amount_xp.value)),"Опыт обновлён")

func _confirm_xp() -> void:
	if character_id.is_empty():
		return
	if xp_dialog == null:
		xp_dialog = ConfirmationDialog.new()
		xp_dialog.title = "Изменение опыта"
		xp_dialog.ok_button_text = "Установить"
		xp_dialog.cancel_button_text = "Отмена"
		add_child(xp_dialog)
		xp_dialog.confirmed.connect(_set_xp)
	pending_xp = int(amount_xp.value)
	xp_dialog.dialog_text = "Установить общий опыт: %d? Уровень подтверждается в приключении; уже полученные уровни сохраняются." % pending_xp
	xp_dialog.popup_centered()

func _set_xp() -> void:
	if not character_id.is_empty():
		_commit(Progress.changed_xp(progress,int(inventory["hp"]),pending_xp),"Общий опыт обновлён")

func _back() -> void:
	if embedded:
		back_requested.emit()
	else:
		get_tree().change_scene_to_file("res://ui/character_creator/character_creator.tscn")

func _local_inventory_hero() -> Dictionary:
	return {"name":character.get("name","Герой"),"inventory":inventory.duplicate(true),"loot":{},"hp":progress["hp"],"max_hp":int(inventory["hp"])+int(progress["advance"]["hp_bonus"]),"ac":inventory["ac"],"attributes":Progress.attributes(character["attributes"],progress)}

func _open_inventory() -> void:
	if character_id.is_empty() or inventory.is_empty(): return
	if is_instance_valid(inventory_dialog):
		inventory_dialog.hide()
		inventory_dialog.queue_free()
	inventory_dialog=AcceptDialog.new()
	inventory_dialog.title="Рюкзак • "+str(character["name"])
	inventory_dialog.ok_button_text="Закрыть"
	inventory_dialog.theme=preload("res://ui/components/inventory_skin.gd").popup_theme(theme)
	add_child(inventory_dialog)
	inventory_dialog.confirmed.connect(inventory_dialog.queue_free)
	inventory_dialog.canceled.connect(inventory_dialog.queue_free)
	inventory_dialog.close_requested.connect(inventory_dialog.queue_free)
	local_inventory_panel=InventoryPanel.new()
	inventory_dialog.add_child(local_inventory_panel)
	local_inventory_panel.setup(_local_inventory_hero(),portrait.texture,_local_inventory_action)
	inventory_dialog.popup_centered(Vector2i(800,450))

func _local_inventory_action(op: String,args: Dictionary) -> Dictionary:
	var e:=_local_inventory_hero()
	var result:=Items.action(e,op,args)
	if not result.get("ok",false): return result
	var next_inventory:=Items.persistent(e["inventory"])
	var next_progress:=progress.duplicate(true)
	next_progress["hp"]=int(e["hp"])
	if Store.update_inventory(character_id,next_inventory,next_progress)!=OK:
		return {"ok":false,"message":"Не удалось записать изменения."}
	inventory=next_inventory
	progress=next_progress
	_refresh_character()
	if is_instance_valid(local_inventory_panel): local_inventory_panel.refresh(_local_inventory_hero())
	return result
