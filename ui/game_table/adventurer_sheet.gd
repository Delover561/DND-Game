extends AcceptDialog
## Character sheet / backpack view. Local equipment and session loot remain separate data sources.
const GoldUI = preload("res://ui/components/inventory_skin.gd")
const Slot = preload("res://ui/components/inventory_slot.gd")
const Inventory = preload("res://core/characters/character_inventory.gd")
const Store = preload("res://core/saves/character_store.gd")
const Hero = preload("res://core/network/lobby_character.gd")
const Chest = preload("res://core/session/chest_data.gd")
const SHORT_STATS := ["СИЛ","ЛОВ","ТЕЛ","ИНТ","МДР","ХАР"]
const SLOT_LABELS := {"head":"Голова","armor":"Доспех","main_hand":"Главная рука","off_hand":"Вторая рука","feet":"Обувь","amulet":"Амулет"}
const SLOT_ICONS := {"head":"head","armor":"armor","main_hand":"weapon","off_hand":"shield","feet":"feet","amulet":"amulet"}
var table: Control
var profile: Dictionary
var saved: Dictionary
var inventory: Dictionary
var preview := false
var health_label: Label
var health_bar: ProgressBar
var gold_label: Label
var count_label: Label
var detail_title: Label
var detail_info: Label
var detail_origin: Label
var backpack_grid: GridContainer
var equipment_slots: Dictionary = {}
var bag_slots: Dictionary = {}
var bag_data: Dictionary = {}
var selected := ""
var loot_key := ""
var current_hero: Dictionary = {}
var tabs: TabContainer

func setup(owner: Control,hero: Dictionary,character: Dictionary,local_save: Dictionary,portrait: Texture2D,inventory_first: bool) -> void:
	table = owner
	profile = character.duplicate(true)
	saved = local_save.duplicate(true)
	preview = table.offline
	current_hero = hero
	inventory = Store.inventory_for(saved) if not saved.is_empty() else (Inventory.starting(str(hero.get("class","warrior")),profile.get("attributes",{}),str(profile.get("race","human")),false) if preview else Inventory.empty())
	title = "Лист персонажа"
	ok_button_text = "Закрыть"
	min_size = Vector2i(880,0)
	theme = GoldUI.popup_theme(table.theme)
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	close_requested.connect(queue_free)
	var root := GoldUI.column(self,8)
	root.custom_minimum_size.x = 850
	var banner := GoldUI.panel(root,Color("#272117"),GoldUI.LIGHT,9)
	var top := GoldUI.row(banner,12)
	var image_frame := GoldUI.panel(top,Color("#1a1913"),GoldUI.EDGE,4)
	var image := _texture(image_frame,portrait,Vector2(84,84))
	var info := GoldUI.column(top,4)
	GoldUI.label(info,str(hero.get("name","Авантюрист")),25)
	GoldUI.label(info,"%s • %s • Уровень %d"%[Hero.RACES.get(profile.get("race",""),"Авантюрист"),Hero.CLASSES.get(hero.get("class","warrior"),"Герой"),hero.get("level",1)],14,GoldUI.MUTED)
	health_label = GoldUI.label(info,"",15,GoldUI.GOLD)
	health_bar = ProgressBar.new()
	health_bar.show_percentage = false
	health_bar.custom_minimum_size.y = 10
	health_bar.add_theme_stylebox_override("background",GoldUI.box(Color("#241917"),GoldUI.EDGE,0))
	health_bar.add_theme_stylebox_override("fill",GoldUI.box(Color("#a55040"),Color("#c87961"),0))
	info.add_child(health_bar)
	var tag := GoldUI.panel(top,Color("#1d1b14"),GoldUI.EDGE,8)
	var tag_col := GoldUI.column(tag)
	GoldUI.label(tag_col,"КЛАСС БРОНИ",12,GoldUI.MUTED)
	var ac := GoldUI.label(tag_col,str(hero.get("ac",10)),26)
	ac.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ac.name = "ArmorValue"
	tabs = TabContainer.new()
	tabs.custom_minimum_size = Vector2(0,420)
	root.add_child(tabs)
	_build_stats()
	_build_bag(hero)
	_build_story()
	tabs.current_tab = 1 if inventory_first else 0
	refresh(hero)

func present() -> void:
	GoldUI.present(self,Vector2i(880,660))

func _texture(parent: Node,tex: Texture2D,extent: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.custom_minimum_size = extent
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(rect)
	return rect

func _build_stats() -> void:
	var col := VBoxContainer.new()
	col.name = "Характеристики"
	col.add_theme_constant_override("separation",10)
	tabs.add_child(col)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	col.add_child(grid)
	var stats: Dictionary = profile.get("attributes",{})
	for i in range(Store.KEYS.size()):
		var card := GoldUI.panel(grid,Color("#272117"),GoldUI.EDGE,10)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card.custom_minimum_size = Vector2(0,100)
		var values := GoldUI.column(card,4)
		var top := GoldUI.row(values)
		GoldUI.label(top,SHORT_STATS[i],13,GoldUI.MUTED)
		var name_label := GoldUI.label(top,Hero.TITLES[i],15)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		var number := GoldUI.label(values,str(stats.get(Store.KEYS[i],10)),30)
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		var mod := floori((float(stats.get(Store.KEYS[i],10))-10.0)/2.0)
		var modifier := GoldUI.label(values,"Модификатор %+d"%mod,14,GoldUI.MUTED)
		modifier.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var prof := GoldUI.panel(col)
	var line := GoldUI.row(prof,15)
	GoldUI.label(line,"Уровень %d"%int(current_hero.get("level",1)),17)
	GoldUI.label(line,"Скорость %d фт."%int(profile.get("speed",30)),16)
	var note := GoldUI.label(col,"Боевые значения обновляются мастером в текущей сессии.",13,GoldUI.MUTED)
	note.custom_minimum_size.x = 730
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _build_bag(hero: Dictionary) -> void:
	var col := VBoxContainer.new()
	col.name = "Инвентарь"
	tabs.add_child(col)
	var sections := GoldUI.row(col,10)
	var gear := GoldUI.panel(sections,Color("#1c1a14"),GoldUI.EDGE,9)
	var gc := GoldUI.column(gear,7)
	GoldUI.label(gc,"ЭКИПИРОВКА",14,GoldUI.GOLD)
	var mannequin := GoldUI.row(gc,4)
	var left := GoldUI.column(mannequin,6)
	_equip_slot(left,"head")
	_equip_slot(left,"main_hand")
	_equip_slot(left,"feet")
	var art := GoldUI.panel(mannequin,Color("#181811"),Color("#453b2a"),3)
	art.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var art_col := GoldUI.column(art,3)
	var figure := _texture(art_col,table.board.image_for(str(hero.get("asset","warrior"))),Vector2(110,226))
	figure.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var right := GoldUI.column(mannequin,6)
	_equip_slot(right,"amulet")
	_equip_slot(right,"armor")
	_equip_slot(right,"off_hand")
	var gear_note := GoldUI.label(gc,"Экипировка из "+("предпросмотра" if preview else "сохранения героя"),12,GoldUI.MUTED)
	gear_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var bag := GoldUI.panel(sections,Color("#1b1913"),GoldUI.EDGE,9)
	bag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var bc := GoldUI.column(bag,7)
	var bh := GoldUI.row(bc)
	GoldUI.label(bh,"РЮКЗАК",14,GoldUI.GOLD)
	count_label = GoldUI.label(bh,"",13,GoldUI.MUTED)
	count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0,252)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bc.add_child(scroll)
	backpack_grid = GridContainer.new()
	backpack_grid.columns = 6
	backpack_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	backpack_grid.add_theme_constant_override("h_separation",5)
	backpack_grid.add_theme_constant_override("v_separation",5)
	scroll.add_child(backpack_grid)
	gold_label = GoldUI.label(bc,"",15,GoldUI.GOLD)
	gold_label.custom_minimum_size.x = 350
	gold_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var detail := GoldUI.panel(col,Color("#241f17"),GoldUI.EDGE,8)
	var detail_col := GoldUI.column(detail,3)
	detail_title = GoldUI.label(detail_col,"Выберите ячейку",17)
	detail_title.custom_minimum_size.x = 730
	detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_info = GoldUI.label(detail_col,"Нажмите на предмет, чтобы посмотреть его количество и тип.",13,GoldUI.MUTED)
	detail_info.custom_minimum_size.x = 730
	detail_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_origin = GoldUI.label(detail_col,"Добыча сохраняется в текущей сессии.",12,GoldUI.MUTED)
	detail_origin.custom_minimum_size.x = 730
	detail_origin.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _equip_slot(parent: Node,key: String) -> void:
	var col := GoldUI.column(parent,2)
	var title_label := GoldUI.label(col,SLOT_LABELS[key],11,GoldUI.MUTED)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var id := str(inventory["equipped"].get(key,""))
	var data: Dictionary = {}
	if inventory["items"].has(id):
		var raw: Dictionary = inventory["items"][id]
		data = {"name":raw["name"],"qty":1,"kind":GoldUI.kind_for(raw["name"],key),"slot":key,"source":"Экипировано"}
	var slot := Slot.new()
	col.add_child(slot)
	slot.setup(data,SLOT_ICONS[key],58)
	equipment_slots[key] = slot
	if not data.is_empty():
		slot.pressed.connect(_select.bind("equip:"+key,data))
	else:
		slot.tooltip_text = SLOT_LABELS[key]+": свободно"

func _build_story() -> void:
	var scroll := ScrollContainer.new()
	scroll.name = "Предыстория"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var col := GoldUI.column(scroll,10)
	GoldUI.label(col,"История героя",19)
	var label := GoldUI.label(col,str(saved.get("backstory","Предыстория не записана.")),15,GoldUI.MUTED)
	label.custom_minimum_size.x = 730
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func refresh(hero: Dictionary) -> void:
	if hero.is_empty():
		hide()
		queue_free()
		return
	current_hero = hero
	health_label.text = "HP %d/%d  •  КБ %d  •  Скорость %d фт."%[hero["hp"],hero["max_hp"],hero["ac"],profile.get("speed",30)]
	health_bar.max_value = maxi(1,int(hero["max_hp"]))
	health_bar.value = int(hero["hp"])
	var ac := find_child("ArmorValue",true,false) as Label
	if ac!=null: ac.text = str(hero["ac"])
	var loot: Dictionary = hero.get("loot",{})
	var key := str(loot)
	if key==loot_key and backpack_grid.get_child_count()>0:
		return
	loot_key = key
	bag_data.clear()
	for id in inventory["items"]:
		var item: Dictionary = inventory["items"][id]
		var count := Inventory.available(inventory,id)
		if count>0:
			bag_data["local:"+str(id)] = {"name":item["name"],"qty":count,"kind":GoldUI.kind_for(item["name"],item["slot"]),"slot":item["slot"],"source":"Локальный инвентарь" if not preview else "Пример стартовых вещей"}
	var session_gold := 0
	for id in loot:
		var item: Dictionary = loot[id].duplicate(true)
		item["source"] = "Добыча текущей сессии"
		bag_data["loot:"+str(id)] = item
		if item["kind"]=="gold":
			session_gold += int(item["qty"])
	gold_label.text = "Золото: %d  +  %d за сессию"%[inventory["gold"],session_gold]
	if saved.is_empty() and not preview:
		gold_label.text = "Золото за сессию: %d  •  сохранение героя не найдено"%session_gold
	count_label.text = "%d наборов"%bag_data.size()
	GoldUI.clear(backpack_grid)
	bag_slots.clear()
	var ids := bag_data.keys()
	var slots := maxi(24,ceili(float(ids.size())/6.0)*6)
	for i in range(slots):
		var slot := Slot.new()
		backpack_grid.add_child(slot)
		if i<ids.size():
			var id := str(ids[i])
			var item: Dictionary = bag_data[id]
			slot.setup(item,"",58)
			slot.pressed.connect(_select.bind(id,item))
			bag_slots[id] = slot
		else:
			slot.setup({},"",58)
	if selected.begins_with("equip:"):
		return
	if bag_data.has(selected):
		_select(selected,bag_data[selected])
	else:
		selected = ""
		detail_title.text = "Выберите ячейку"
		detail_info.text = "Нажмите на предмет, чтобы посмотреть его количество и тип."
		detail_origin.text = "Добыча хранится на сервере текущей сессии."

func _select(id: String,item: Dictionary) -> void:
	selected = id
	for key in bag_slots:
		bag_slots[key].set_pressed_no_signal(key==id)
	for key in equipment_slots:
		equipment_slots[key].set_pressed_no_signal("equip:"+str(key)==id)
	detail_title.text = str(item.get("name","Предмет"))
	var type_name: String = str(Chest.KINDS.get(item.get("kind"),"Снаряжение"))
	var slot_name: String = str(SLOT_LABELS.get(item.get("slot",""),"Рюкзак"))
	detail_info.text = "%s  •  × %d  •  %s"%[type_name,int(item.get("qty",1)),slot_name]
	detail_origin.text = str(item.get("source",""))
