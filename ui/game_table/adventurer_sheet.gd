extends AcceptDialog
## Character sheet / backpack view. Local equipment and session loot remain separate data sources.
const InventoryPanel = preload("res://ui/components/inventory_panel.gd")
const Progress = preload("res://core/characters/character_progress.gd")
const Notes = preload("res://core/saves/character_notes.gd")
const Skills = preload("res://core/characters/character_skills.gd")
const Magic = preload("res://core/characters/spellcasting.gd")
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
var inventory_panel: VBoxContainer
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
var magic_root: VBoxContainer
var magic_grid: GridContainer
var magic_info: Label
var magic_status: Label
var magic_choices: Dictionary = {}
var magic_signature := ""
var magic_grids: Dictionary={}
var magic_count_labels: Dictionary={}
var stat_values: Dictionary={}
var note_entries: Array=[]
var note_key := ""
var note_index := -1
var note_list: ItemList
var note_title: LineEdit
var note_body: TextEdit
var note_status: Label
var note_loading := false
var note_delete: Button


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
	var level_label:=GoldUI.label(info,"%s • %s • Уровень %d"%[Hero.RACES.get(profile.get("race",""),"Авантюрист"),Hero.CLASSES.get(hero.get("class","warrior"),"Герой"),hero.get("level",1)],14,GoldUI.MUTED)
	level_label.name="HeroLevel"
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
	if Magic.is_wizard(hero): _build_magic()
	_build_notes()
	tabs.current_tab = 1 if inventory_first else 0
	refresh(hero)

func present() -> void:
	GoldUI.present(self,Vector2i(950,665))

func _texture(parent: Node,tex: Texture2D,extent: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.custom_minimum_size = extent
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	parent.add_child(rect)
	return rect

func _stat_scroll(tab_name: String) -> VBoxContainer:
	var scroll:=ScrollContainer.new()
	scroll.name=tab_name
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var col:=GoldUI.column(scroll,7)
	col.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return col

func _center_label(parent: Node,value: String,sz: int,color: Color=GoldUI.GOLD) -> Label:
	var l:=GoldUI.label(parent,value,sz,color)
	l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	return l

func _metric(parent: Node,key: String,caption: String,value: String) -> void:
	var p:=GoldUI.panel(parent,Color("#241f17"),GoldUI.EDGE,5)
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var col:=GoldUI.column(p,1)
	_center_label(col,caption,12,GoldUI.MUTED)
	stat_values[key]=_center_label(col,value,24)

func _build_stats() -> void:
	var root:=_stat_scroll("Характеристики")
	var line:=GoldUI.row(root,8)
	var attrs:=GoldUI.column(line,3)
	attrs.size_flags_horizontal=Control.SIZE_FILL
	attrs.custom_minimum_size.x=125
	var stats: Dictionary=current_hero.get("attributes",profile.get("attributes",{}))
	for i in range(Store.KEYS.size()):
		var key: String=Store.KEYS[i]
		var score:=int(stats.get(key,10))
		var modifier:=floori((score-10)/2.0)
		var p:=GoldUI.panel(attrs,Color("#282218"),GoldUI.LIGHT,4)
		var col:=GoldUI.column(p,0)
		_center_label(col,Hero.TITLES[i],12,GoldUI.MUTED)
		_center_label(col,"%+d"%modifier,24)
		_center_label(col,str(score),13,Color("#e9d8b3"))
	var middle:=GoldUI.column(line,5)
	middle.custom_minimum_size.x=275
	var skills_panel:=GoldUI.panel(middle,Color("#1c1b15"),GoldUI.EDGE,7)
	var sk:=GoldUI.column(skills_panel,2)
	GoldUI.label(sk,"НАВЫКИ",14)
	var rank_data: Dictionary=saved.get("skills",{})
	for id in Skills.SKILLS:
		var r:=GoldUI.row(sk,6)
		var rank:=int(rank_data.get(id,0))
		GoldUI.label(r,"◆" if rank>0 else "◇",13,GoldUI.GOLD if rank>0 else GoldUI.MUTED)
		var label:=GoldUI.label(r,Skills.title(id),13,Color("#e7d9bb"))
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		GoldUI.label(r,"%+d"%Skills.bonus(id,stats,rank_data,int(current_hero.get("level",1))),13)
	var right:=GoldUI.column(line,6)
	right.custom_minimum_size.x=300
	var defenses:=GoldUI.row(right,5)
	_metric(defenses,"ac","КД",str(current_hero.get("ac",10)))
	_metric(defenses,"initiative","ИНИЦИАТИВА","%+d"%int(current_hero.get("dex_mod",floori((float(stats.get("dexterity",10))-10)/2))))
	_metric(defenses,"speed","СКОРОСТЬ","%d фт."%int(profile.get("speed",30)))
	var health:=GoldUI.panel(right,Color("#281e19"),GoldUI.LIGHT,8)
	var hc:=GoldUI.column(health,4)
	_center_label(hc,"ЗДОРОВЬЕ",13,GoldUI.MUTED)
	stat_values["hp"]=_center_label(hc,"",32,Color("#e8b6a0"))
	stat_values["tmp"]=_center_label(hc,"",13,Color("#b7d6e5"))
	var proficiency:=GoldUI.row(right,5)
	_metric(proficiency,"prof","МАСТЕРСТВО","%+d"%Skills.proficiency(int(current_hero.get("level",1))))
	_metric(proficiency,"passive","ПАСС. ВОСПРИЯТИЕ",str(10+Skills.bonus("perception",stats,rank_data,int(current_hero.get("level",1)))))
	var saves:=GoldUI.column(GoldUI.panel(right,Color("#1c1b15"),GoldUI.EDGE,7),3)
	GoldUI.label(saves,"СПАСБРОСКИ",14)
	var primary: Array={"warrior":["strength","constitution"],"mage":["intelligence","wisdom"],"rogue":["dexterity","intelligence"],"cleric":["wisdom","charisma"],"ranger":["strength","dexterity"],"paladin":["wisdom","charisma"]}.get(current_hero.get("class",""),[])
	for key in Store.KEYS:
		var r:=GoldUI.row(saves,5)
		var proficient:=primary.has(key)
		var label:=GoldUI.label(r,("◆  " if proficient else "◇  ")+Skills.ATTRIBUTES[key],13,GoldUI.GOLD if proficient else GoldUI.MUTED)
		label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var mod:=floori((float(stats.get(key,10))-10)/2.0)
		GoldUI.label(r,"%+d"%(mod+(Skills.proficiency(int(current_hero.get("level",1))) if proficient else 0)),13)
	if Magic.is_wizard(current_hero):
		var magic_row:=GoldUI.row(right,5)
		var mod:=int(current_hero.get("int_mod",0))+Skills.proficiency(int(current_hero.get("level",1)))
		_metric(magic_row,"spell_hit","АТАКА МАГИЕЙ","%+d"%mod)
		_metric(magic_row,"spell_dc","КС ЗАКЛИНАНИЙ",str(8+mod))

func _build_bag(hero: Dictionary) -> void:
	var col:=_stat_scroll("Инвентарь")
	inventory_panel=InventoryPanel.new()
	col.add_child(inventory_panel)
	inventory_panel.setup(hero,table.board.image_for(str(hero.get("asset","warrior"))),table.inventory_action,not preview)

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
	var level:=int(hero.get("level",1))
	var xp:=int(hero.get("xp",0))
	var level_label:=find_child("HeroLevel",true,false) as Label
	if level_label!=null: level_label.text="%s • Уровень %d • %d XP"%[Hero.CLASSES.get(hero.get("class","warrior"),"Герой"),level,xp]+(" / %d"%Progress.threshold(level+1) if level<20 else " · MAX")+(" • "+str(hero["advance"]["subclass"]) if not str(hero.get("advance",{}).get("subclass","")).is_empty() else "")
	if stat_values.has("prof"): stat_values["prof"].text="%+d"%Skills.proficiency(level)
	if stat_values.has("spell_hit"):
		var mod:=int(hero.get("int_mod",0))+Skills.proficiency(level)
		stat_values["spell_hit"].text="%+d"%mod
		stat_values["spell_dc"].text=str(8+mod)
	_refresh_magic()
	if stat_values.has("hp"):
		stat_values["hp"].text="%d / %d"%[hero["hp"],hero["max_hp"]]
		stat_values["tmp"].text="Временные ХП: %d"%int(hero.get("temp_hp",0))
		stat_values["ac"].text=str(hero["ac"])
	health_label.text = "HP %d/%d  •  КБ %d  •  Скорость %d фт."%[hero["hp"],hero["max_hp"],hero["ac"],profile.get("speed",30)]
	health_bar.max_value = maxi(1,int(hero["max_hp"]))
	health_bar.value = int(hero["hp"])
	var ac := find_child("ArmorValue",true,false) as Label
	if ac!=null: ac.text = str(hero["ac"])
	if is_instance_valid(inventory_panel):
		var fighting: bool=table.state.get("combat",{}).get("active",false)
		inventory_panel.refresh(hero,not fighting,not fighting)
		# Legacy field aliases remain available for the test harness.
		backpack_grid=inventory_panel.grid
		bag_data=inventory_panel.bag_data
		bag_slots=inventory_panel.bag_slots
		equipment_slots=inventory_panel.gear_slots
		gold_label=inventory_panel.gold_label
		count_label=inventory_panel.count_label

func _build_magic() -> void:
	magic_root=VBoxContainer.new()
	magic_root.name="Гримуар"
	tabs.add_child(magic_root)
	magic_info=GoldUI.label(magic_root,"",15)
	magic_status=GoldUI.label(magic_root,"",13,GoldUI.MUTED)
	var groups:=TabContainer.new()
	groups.size_flags_vertical=Control.SIZE_EXPAND_FILL
	magic_root.add_child(groups)
	for category in ["Заговоры","Заклинания"]:
		var col:=VBoxContainer.new()
		col.name=category
		groups.add_child(col)
		magic_count_labels[category]=GoldUI.label(col,"",15)
		var scroll:=ScrollContainer.new()
		scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
		col.add_child(scroll)
		var grid:=GridContainer.new()
		grid.columns=2
		grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation",7)
		grid.add_theme_constant_override("v_separation",6)
		scroll.add_child(grid)
		magic_grids[category]=grid
	var save_button:=Button.new()
	save_button.text="Закрепить выбор навсегда"
	save_button.name="SaveMagic"
	magic_root.add_child(save_button)
	save_button.pressed.connect(_confirm_magic)
	if not preview: NetworkManager.magic_choice_result.connect(_magic_result)
	_refresh_magic()

func _magic_result(_ok: bool,message: String) -> void:
	if is_instance_valid(magic_status): magic_status.text=message

func _refresh_magic() -> void:
	if not is_instance_valid(magic_root): return
	var m:=Magic.state(current_hero)
	var locked: bool=m.get("sealed",false) or table.state.get("combat",{}).get("active",false)
	var signature:=str(m)+str(locked)
	if magic_signature==signature: return
	magic_signature=signature
	magic_info.text="ЯЧЕЙКИ  •  "+Magic.slot_text(current_hero)
	magic_choices.clear()
	for grid in magic_grids.values(): GoldUI.clear(grid)
	for id in Magic.SPELLS:
		var d: Dictionary=Magic.SPELLS[id]
		var tier: int=d["level"]
		if tier>0 and not Magic.book(current_hero).has(id): continue
		var category: String="Заговоры" if tier==0 else "Заклинания"
		var card:=GoldUI.panel(magic_grids[category],Color("#262117"),GoldUI.EDGE,6)
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var col:=GoldUI.column(card,3)
		var b:=CheckButton.new()
		b.text=str(d["name"])
		b.button_pressed=id in (m["cantrips"] if tier==0 else m["prepared"])
		b.disabled=locked
		col.add_child(b)
		var spell:=Magic.card(current_hero,id,tier)
		var details:=("✧  ЗАГОВОР · БЕЗ ЯЧЕЙКИ" if tier==0 else "◇  КРУГ %d · 1 ЯЧЕЙКА"%tier)
		details+="  •  "+str(spell.get("formula","Эффект"))
		GoldUI.label(col,details,12,Color("#a8c9db") if tier==0 else GoldUI.GOLD)
		var method: String="D20 %+d против КД"%spell["hit"] if d["kind"] in ["attack","rays"] else ("Спасбросок · КС %d"%spell["dc"] if d["kind"] in ["save","blind"] else ("На себя" if d["kind"]=="temp_hp" else "Автоматическое попадание"))
		GoldUI.label(col,"Основное действие  •  "+method,12,GoldUI.MUTED)
		var desc:=GoldUI.label(col,d["description"],13,Color("#dfd0af"))
		desc.custom_minimum_size=Vector2(350,44)
		desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		magic_choices[id]=b
		b.toggled.connect(_magic_toggle.bind(id))
	_magic_count()

func _magic_toggle(value: bool,id: String) -> void:
	var chosen:=_chosen_magic()
	var is_cantrip: bool=Magic.SPELLS[id]["level"]==0
	var limit:=Magic.cantrip_limit(current_hero) if is_cantrip else mini(Magic.PREPARED[Magic.level(current_hero)-1],Magic.book(current_hero).size())
	if value and chosen[1 if is_cantrip else 0].size()>limit:
		magic_choices[id].set_pressed_no_signal(false)
	_magic_count()

func _chosen_magic() -> Array:
	var p: Array=[]
	var c: Array=[]
	for id in magic_choices:
		if magic_choices[id].button_pressed:
			if Magic.SPELLS[id]["level"]==0: c.append(id)
			else: p.append(id)
	return [p,c]

func _magic_count() -> void:
	var chosen:=_chosen_magic()
	var p: Array=chosen[0]
	var c: Array=chosen[1]
	var cap:=mini(Magic.PREPARED[Magic.level(current_hero)-1],Magic.book(current_hero).size())
	var ccap:=Magic.cantrip_limit(current_hero)
	var m:=Magic.state(current_hero)
	var locked: bool=m.get("sealed",false) or table.state.get("combat",{}).get("active",false)
	magic_count_labels["Заговоры"].text="Изучено %d / %d  •  Не расходуют ячейки"%[c.size(),ccap]
	magic_count_labels["Заклинания"].text="Выбрано %d / %d  •  Расходуют ячейки"%[p.size(),cap]
	magic_status.text="Гримуар запечатан. Отдых восстановит только ячейки." if m.get("sealed",false) else "Выбери набор до боя. После подтверждения изменить его нельзя."
	for id in magic_choices:
		var b: CheckButton=magic_choices[id]
		var full: bool=c.size()>=ccap if Magic.SPELLS[id]["level"]==0 else p.size()>=cap
		b.disabled=locked or (full and not b.button_pressed)
	(magic_root.get_node("SaveMagic") as Button).disabled=locked or p.size()!=cap or c.size()!=ccap

func _confirm_magic() -> void:
	var chosen:=_chosen_magic()
	var dialog:=ConfirmationDialog.new()
	dialog.title="Запечатать гримуар?"
	dialog.dialog_text="Выбор заговоров и заклинаний станет постоянным. Даже длительный отдых его не изменит. Подтвердить?"
	add_child(dialog)
	dialog.confirmed.connect(func():
		if table.prepare_spells(chosen[0],chosen[1]):
			magic_status.text="Гримуар запечатан." if preview else "Выбор отправлен мастеру..."
		else: magic_status.text="Не удалось закрепить выбор."
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func _build_notes() -> void:
	var root:=VBoxContainer.new()
	root.name="Заметки"
	tabs.add_child(root)
	var id:=str(profile.get("id",""))
	note_key=id if Store.valid_id(id) else "preview:"+str(current_hero.get("name",""))+":"+str(current_hero.get("class",""))
	note_entries=Notes.read(note_key)
	var split:=GoldUI.row(root,8)
	split.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var left:=GoldUI.column(GoldUI.panel(split,Color("#201d16"),GoldUI.EDGE,7),5)
	left.custom_minimum_size.x=200
	GoldUI.label(left,"ЗАПИСИ",15)
	note_list=ItemList.new()
	note_list.size_flags_vertical=Control.SIZE_EXPAND_FILL
	left.add_child(note_list)
	note_list.item_selected.connect(_open_note)
	var add:=Button.new()
	add.text="+ Новая запись"
	left.add_child(add)
	add.pressed.connect(_new_note)
	note_delete=Button.new()
	note_delete.text="Удалить запись"
	left.add_child(note_delete)
	note_delete.pressed.connect(_confirm_delete_note)
	var right_panel:=GoldUI.panel(split,Color("#282218"),GoldUI.LIGHT,9)
	right_panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var right:=GoldUI.column(right_panel,7)
	GoldUI.label(right,"ЛИЧНЫЙ ЖУРНАЛ",15)
	note_title=LineEdit.new()
	note_title.max_length=96
	note_title.placeholder_text="Заголовок записи"
	note_title.add_theme_font_size_override("font_size",19)
	right.add_child(note_title)
	note_title.text_changed.connect(func(_value): _note_changed())
	note_body=TextEdit.new()
	note_body.placeholder_text="Записывай имена, подсказки, планы и события..."
	note_body.wrap_mode=TextEdit.LINE_WRAPPING_BOUNDARY
	note_body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	note_body.add_theme_stylebox_override("normal",GoldUI.box(Color("#1b1913"),GoldUI.EDGE,10))
	note_body.add_theme_color_override("font_color",Color("#ebd9b8"))
	right.add_child(note_body)
	note_body.text_changed.connect(_note_changed)
	note_status=GoldUI.label(right,"Заметки личные, хранятся на этом ПК.",12,GoldUI.MUTED)
	_rebuild_notes()
	_open_note(0 if not note_entries.is_empty() else -1)

func _rebuild_notes() -> void:
	note_list.clear()
	for entry in note_entries:
		note_list.add_item(str(entry["title"]) if not str(entry["title"]).strip_edges().is_empty() else "Без названия")

func _open_note(index: int) -> void:
	note_loading=true
	note_index=index
	var valid:=index>=0 and index<note_entries.size()
	note_title.editable=valid
	note_body.editable=valid
	note_delete.disabled=not valid
	note_title.text=str(note_entries[index]["title"]) if valid else ""
	note_body.text=str(note_entries[index]["body"]) if valid else ""
	if valid: note_list.select(index)
	note_loading=false

func _new_note() -> void:
	note_entries.append({"title":"Новая запись","body":""})
	_rebuild_notes()
	_open_note(note_entries.size()-1)
	_save_notes()
	note_title.grab_focus()
	note_title.select_all()

func _note_changed() -> void:
	if note_loading or note_index<0 or note_index>=note_entries.size(): return
	if note_body.text.length()>30000:
		note_loading=true
		note_body.text=note_body.text.left(30000)
		note_loading=false
	note_entries[note_index]={"title":note_title.text,"body":note_body.text}
	note_list.set_item_text(note_index,note_title.text if not note_title.text.strip_edges().is_empty() else "Без названия")
	_save_notes()

func _save_notes() -> void:
	note_status.text="Сохранено на этом ПК • %d записей"%note_entries.size() if Notes.write(note_key,note_entries)==OK else "Ошибка сохранения заметок."

func _confirm_delete_note() -> void:
	if note_index<0: return
	var index:=note_index
	var dialog:=ConfirmationDialog.new()
	dialog.title="Удалить запись?"
	dialog.dialog_text="Запись будет удалена из личного журнала."
	add_child(dialog)
	dialog.confirmed.connect(func():
		note_entries.remove_at(index)
		_rebuild_notes()
		_open_note(mini(index,note_entries.size()-1))
		_save_notes()
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()
