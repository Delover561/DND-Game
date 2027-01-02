extends VBoxContainer
## Exploration HUD. GameTable retains the shared camera, network and combat.
const NetBadge = preload("res://ui/components/network_badge.gd")
const Rest = preload("res://core/session/rest_model.gd")
var clock_label: Label
var rest_button: Button
var previous_rest_phase: String=""
const Advancement = preload("res://core/characters/level_advancement.gd")
const LevelWindow = preload("res://ui/game_table/level_up_window.gd")
const World = preload("res://core/session/world_model.gd")
const Canvas = preload("res://ui/game_table/map_canvas.gd")
const MusicPanel = preload("res://ui/game_table/session_music.gd")
const Hero = preload("res://core/network/lobby_character.gd")
const Store = preload("res://core/saves/character_store.gd")
const Inventory = preload("res://core/characters/character_inventory.gd")
const PolyDice = preload("res://ui/character_sheet/polyhedral_stage.gd")
const D20 = preload("res://ui/character_sheet/d20_stage.gd")
const AdventurerSheet = preload("res://ui/game_table/adventurer_sheet.gd")
const Chest = preload("res://core/session/chest_data.gd")
const GOLD := Color("#e5c181")
const MUTED := Color("#b9a17c")
const DARK := Color("#141510")
const PANEL := Color("#211c16")
const RED := Color("#a64c40")
var table: Control
var board: Control
var status: Label
var journal: RichTextLabel
var chat: LineEdit
var fight_button: Button
var interact_button: Button
var inspect_button: Button
var move_button: Button
var session_music: HBoxContainer
var hero_card: PanelContainer
var hero_name: Label
var hero_level: Label
var level_button: Button
var level_window: AcceptDialog
var hero_hp: Label
var hero_bar: ProgressBar
var hero_ac: Label
var hero_speed: Label
var hero_portrait: TextureRect
var party_list: VBoxContainer
var quest_list: VBoxContainer
var right_sidebar: PanelContainer
var chat_panel: PanelContainer
var zoom_label: Label
var local_volume: HSlider
var roll_dialog: AcceptDialog
var roll_result: Label
var die: Control
var poly_dice: Control
var roll_button: Button
var roll_sides: OptionButton
var roll_count: SpinBox
var roll_modifier: SpinBox
var journal_dialog: AcceptDialog
var journal_quests: VBoxContainer
var sheet_dialog: AcceptDialog
var sheet_health: Label
var last_roll := ""
var party_key := ""
var quest_key := ""
var portraits: Dictionary = {}
var hero_asset := ""
var state: Dictionary = {}
var selected_id := ""

func setup(owner: Control) -> void:
	table = owner
	add_theme_constant_override("separation",4)
	var header := _panel(self)
	var head = table._row(header)
	table._settings_title(head)
	var location: Label = table._label(head,"Лесная поляна" + (" • Предпросмотр" if table.offline else ""),16,MUTED)
	location.size_flags_horizontal = SIZE_EXPAND_FILL
	if not table.offline:
		var ping:=NetBadge.new()
		head.add_child(ping)
		ping.setup(0,true)
	clock_label=table._label(head,"",12,MUTED)
	rest_button=table._button(head,"Отдых",table._confirm_rest)
	table._button(head,"Персонаж",_open_sheet.bind(false))
	table._button(head,"Журнал",_open_journal)
	table._button(head,"Отряд",func(): right_sidebar.visible = not right_sidebar.visible)
	table._button(head,"Настройки",_open_settings)
	table._button(head,"Выйти",table._confirm_leave)

	var main = table._row(self)
	main.size_flags_vertical = SIZE_EXPAND_FILL
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(280,300)
	stage.size_flags_horizontal = SIZE_EXPAND_FILL
	stage.size_flags_vertical = SIZE_EXPAND_FILL
	main.add_child(stage)
	board = Canvas.new()
	board.master = false
	board.local_id = table.local_peer_id()
	stage.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board.selected.connect(table._select)
	board.move_requested.connect(table._move)
	# Overlay panels capture mouse input only within their own small bounds.
	hero_card = _panel(stage,308)
	hero_card.position = Vector2(8,8)
	var hero_row = table._row(hero_card)
	hero_portrait = _portrait(hero_row,76)
	var hero_column = table._column(hero_row)
	hero_name = table._label(hero_column,"—",19)
	hero_name.clip_text = true
	hero_name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hero_level = table._label(hero_column,"",13,MUTED)
	hero_level.clip_text = true
	hero_level.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	level_button=table._button(hero_column,"↑ Повысить уровень",_open_level_up)
	level_button.hide()
	if not table.offline: NetworkManager.level_up_result.connect(_level_reply)
	hero_bar = _health(hero_column,18)
	hero_hp = Label.new()
	hero_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_hp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hero_hp.add_theme_font_size_override("font_size",12)
	hero_bar.add_child(hero_hp)
	hero_hp.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hero_hp.mouse_filter = MOUSE_FILTER_IGNORE
	var stats = table._row(hero_column)
	hero_ac = table._label(stats,"КБ —",13)
	hero_speed = table._label(stats,"Скорость —",13,MUTED)
	hero_card.mouse_filter = MOUSE_FILTER_STOP

	chat_panel = _panel(stage,280)
	chat_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	chat_panel.offset_left = 8
	chat_panel.offset_right = 288
	chat_panel.offset_top = -126
	chat_panel.offset_bottom = -8
	var log_box = table._column(chat_panel)
	var log_head = table._row(log_box)
	var log_title: Label = table._label(log_head,"ЧАТ ОТРЯДА",13)
	log_title.size_flags_horizontal = SIZE_EXPAND_FILL
	table._button(log_head,"—",func(): chat_panel.hide())
	journal = RichTextLabel.new()
	journal.custom_minimum_size.y = 42
	journal.size_flags_vertical = SIZE_EXPAND_FILL
	journal.scroll_following = true
	journal.add_theme_font_size_override("normal_font_size",12)
	journal.add_theme_color_override("default_color",MUTED)
	log_box.add_child(journal)
	var chat_row = table._row(log_box)
	chat = LineEdit.new()
	chat.placeholder_text = "Сообщение отряду..."
	chat.max_length = 240
	chat.size_flags_horizontal = SIZE_EXPAND_FILL
	chat_row.add_child(chat)
	chat.text_submitted.connect(func(_value: String): table._send_chat())
	table._button(chat_row,"→",table._send_chat)

	right_sidebar = _panel(main,208)
	var side = table._column(right_sidebar)
	var party_head = table._row(side)
	var party_title: Label = table._label(party_head,"ОТРЯД",17)
	party_title.size_flags_horizontal = SIZE_EXPAND_FILL
	table._button(party_head,"−",func(): right_sidebar.hide())
	var scroll = table._scroll(side)
	var lists = table._column(scroll)
	party_list = table._column(lists)
	lists.add_child(HSeparator.new())
	table._label(lists,"ЗАДАНИЯ",17)
	quest_list = table._column(lists)
	table._button(lists,"Журнал заданий",_open_journal)

	# One-line status outside the map avoids covering player movement targets.
	status = table._label(self,"Выберите героя или объект. Колесо — масштаб, СКМ/ПКМ — камера.",13,MUTED)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var footer := _panel(self)
	var actions = table._row(footer)
	move_button = _action(actions,"↗","Движение",_toggle_move)
	move_button.toggle_mode = true
	inspect_button = _action(actions,"◉","Осмотреть",_inspect)
	interact_button = _action(actions,"✦","Взаимодействие",_interact)
	fight_button = _action(actions,"⚔","Атаковать",table._attack_selected)
	fight_button.add_theme_stylebox_override("normal",table._style(Color("#512f24"),Color("#c79b61"),6))
	fight_button.add_theme_stylebox_override("hover",table._style(Color("#71472e"),GOLD,6))
	actions.add_child(VSeparator.new())
	_action(actions,"▣","Инвентарь",_open_sheet.bind(true))
	_action(actions,"♙","Персонаж",_open_sheet.bind(false))
	_action(actions,"◇","Кубики",_open_dice)
	_action(actions,"✉","Чат",func(): chat_panel.visible = not chat_panel.visible)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	actions.add_child(spacer)
	session_music = MusicPanel.new()
	actions.add_child(session_music)
	session_music.setup(false,table.offline)
	session_music.track_label.hide()
	for child in session_music.get_children():
		if child is Button:
			child.text = "♫"
			child.tooltip_text = "Личная громкость музыки"
	var volume := HSlider.new()
	local_volume = volume
	volume.min_value = 0.0
	volume.max_value = 1.0
	volume.step = 0.01
	volume.value = session_music.personal
	volume.custom_minimum_size.x = 62
	volume.tooltip_text = "Громкость только на вашем компьютере"
	volume.value_changed.connect(session_music._personal_changed)
	actions.add_child(volume)
	actions.add_child(VSeparator.new())
	table._button(actions,"−",func(): board.set_zoom(board.zoom/1.15))
	zoom_label = table._label(actions,"100%",12)
	table._button(actions,"+",func(): board.set_zoom(board.zoom*1.15))
	var focus: Button = table._button(actions,"⌂",_focus_hero)
	focus.tooltip_text = "К своему герою"
	call_deferred("_focus_hero")

func _focus_hero() -> void:
	var e := own()
	if e.is_empty() or board.size.x<=1 or board.size.y<=1:
		return
	board.set_zoom(2.1)
	board.pan_camera(board.size*0.5-board._point(Vector2(e["cell"])))

func _panel(parent: Control,width: int = 0) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size.x = width
	p.add_theme_stylebox_override("panel",table._style(Color(0.08,0.08,0.06,0.95),Color("#937749"),6))
	parent.add_child(p)
	return p

func _action(parent: Control,symbol: String,title: String,callback: Callable) -> Button:
	var b: Button = table._button(parent,symbol+"\n"+title,callback)
	b.custom_minimum_size.y = 52
	b.add_theme_font_size_override("font_size",13)
	return b

func _portrait(parent: Control,width: int) -> TextureRect:
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = Vector2(width,width)
	portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	portrait.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(portrait)
	return portrait

func _health(parent: Control,height_value: int) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = height_value
	bar.size_flags_horizontal = SIZE_EXPAND_FILL
	bar.add_theme_stylebox_override("background",table._style(Color("#38231e"),Color("#6a4b38"),0))
	bar.add_theme_stylebox_override("fill",table._style(RED,Color("#bf7561"),0))
	parent.add_child(bar)
	return bar

func _profile(peer_id: int) -> Dictionary:
	return table.profile_for(peer_id)

func _texture(e: Dictionary) -> Texture2D:
	var id := int(e.get("owner",0))
	if portraits.has(id):
		return portraits[id]
	var tex := Hero.texture_for(_profile(id))
	if tex == null:
		tex = board.image_for(str(e.get("asset","warrior")))
	if tex != null:
		portraits[id] = tex
	return tex

func own() -> Dictionary:
	return state.get("entities",{}).get("hero_%d"%table.local_peer_id(),{})

func refresh(next: Dictionary,selection: String) -> void:
	state = next
	clock_label.text=Rest.clock_text(state)
	selected_id = selection
	var e := own()
	var rest_phase:=Rest.phase(e)
	rest_button.text={"requested":"Отдых ⏳","resting":"Отдыхаем","interrupted":"Отдых прерван","complete":"Отдых ✓"}.get(rest_phase,"Отдых")
	rest_button.tooltip_text="Короткий или длительный отдых"
	if rest_phase!=previous_rest_phase:
		if previous_rest_phase!="" and rest_phase in ["resting","interrupted","complete"]:
			status.text={"resting":"Мастер разрешил отдых.","interrupted":"Отдых прерван.","complete":"Отдых завершён. Откройте окно отдыха."}[rest_phase]
		previous_rest_phase=rest_phase
	if not e.is_empty():
		var profile := _profile(table.local_peer_id())
		hero_name.text = str(e["name"])
		hero_level.text = "%s • Уровень %d" % [Hero.CLASSES.get(e.get("class","warrior"),"Герой"),e.get("level",1)]+" • %d XP"%int(e.get("xp",0))
		hero_ac.text = "КБ %d" % int(e["ac"])
		hero_speed.text = "Скорость %d фт." % int(profile.get("speed",e.get("speed",30)))
		hero_bar.max_value = maxi(1,int(e["max_hp"]))
		hero_bar.value = int(e["hp"])
		hero_hp.text = "HP %d/%d" % [e["hp"],e["max_hp"]]
		var key := str(e["asset"])+str(e["owner"])
		if key!=hero_asset:
			hero_portrait.texture = _texture(e)
			hero_asset = key
		if is_instance_valid(sheet_dialog) and sheet_dialog.visible:
			sheet_dialog.refresh(e)
	level_button.visible=Advancement.eligible(e)
	level_button.disabled=state.get("combat",{}).get("active",false)
	if is_instance_valid(level_window) and level_window.visible: level_window.refresh(e)
	move_button.disabled = e.is_empty() or int(e.get("hp",0))<=0 or Rest.active(e)
	if move_button.disabled and board.player_move_mode:
		board.set_player_move_mode(false)
	refresh_selection(selection)
	_refresh_party()
	_refresh_quests()
	var roll: Dictionary = state.get("last_roll",{})
	if not roll.is_empty() and str(roll.get("id",""))!=last_roll:
		last_roll = str(roll["id"])
		if int(roll["actor"])==table.local_peer_id() and is_instance_valid(roll_dialog):
			_present_roll(roll)

func refresh_selection(selection: String) -> void:
	selected_id = selection
	var visible := not selection.is_empty() and World.can_interact(state,table.local_peer_id(),selection,6)
	inspect_button.disabled = not visible
	interact_button.disabled = not visible or not World.can_interact(state,table.local_peer_id(),selection)
	var target: Dictionary = state.get("entities",{}).get(selection,{})
	interact_button.text = "✦\nСундук" if target.get("asset","") in Chest.ASSETS else ("✦\nПоговорить" if target.get("has_dialogue",target.get("dialogue",{}).get("enabled",false)) else "✦\nВзаимодействие")
	move_button.set_pressed_no_signal(board.player_move_mode)
	if visible:
		var e: Dictionary = state["entities"][selection]
		status.text = "Выбрано: %s • расстояние %d кл." % [e["name"],World.cell_distance(own(),e)]

func _process(_delta: float) -> void:
	if is_instance_valid(zoom_label):
		zoom_label.text = "%d%%" % roundi(board.zoom*100.0)
	if is_instance_valid(local_volume) and not is_equal_approx(local_volume.value,session_music.personal):
		local_volume.set_value_no_signal(session_music.personal)

func _clear_children(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func _refresh_party() -> void:
	var entries: Array = []
	var party: Dictionary = state.get("party",state.get("entities",{}))
	for id in party:
		var e: Dictionary = party[id]
		if e.get("player",false) and int(e["owner"])!=table.local_peer_id():
			entries.append([id,e["name"],e["hp"],e["max_hp"],e["asset"],e.get("offline",false)])
	var key := str(entries)
	if key==party_key:
		return
	party_key = key
	_clear_children(party_list)
	for entry in entries:
		var e: Dictionary = party[entry[0]]
		var card := _panel(party_list)
		var row = table._row(card)
		_portrait(row,39).texture = _texture(e)
		var col = table._column(row)
		var name_label: Label = table._label(col,str(e["name"]),14)
		name_label.clip_text = true
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		table._label(col,"HP %d/%d"%[e["hp"],e["max_hp"]],12,MUTED)
		if not table.offline:
			var ping:=NetBadge.new()
			col.add_child(ping)
			ping.setup(int(e["owner"]),false,e.get("offline",false))
		elif e.get("offline",false): table._label(col,"Нет связи",11,Color("#d09a6b"))
		var bar := _health(col,6)
		bar.max_value = maxi(1,int(e["max_hp"]))
		bar.value = int(e["hp"])
	if entries.is_empty():
		table._label(party_list,"В отряде только вы",12,MUTED)

func _refresh_quests() -> void:
	var quests: Array = state.get("quests",[])
	var key := str(quests)
	if key==quest_key:
		return
	quest_key = key
	_clear_children(quest_list)
	for q in quests:
		if q["done"]:
			continue
		var b: Button = table._button(quest_list,"○ "+str(q["title"]),_quest_detail.bind(str(q["id"])))
		b.clip_text = true
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if quest_list.get_child_count()==0:
		table._label(quest_list,"Нет активных заданий",12,MUTED)
	if is_instance_valid(journal_dialog) and journal_dialog.visible:
		_fill_journal()

func _dialog(title: String,width: int = 420) -> AcceptDialog:
	# Close the preceding HUD popup before creating a new exclusive window.
	for child in get_children():
		if child is AcceptDialog and child.visible:
			child.hide()
			child.queue_free()
	var d := AcceptDialog.new()
	d.title = title
	d.ok_button_text = "Закрыть"
	d.min_size = Vector2i(width,0)
	add_child(d)
	d.confirmed.connect(d.queue_free)
	d.canceled.connect(d.queue_free)
	return d

func _wrap(parent: Control,value: String,size_value: int = 14) -> Label:
	var label: Label = table._label(parent,value,size_value,MUTED)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = SIZE_EXPAND_FILL
	return label

func _toggle_move() -> void:
	var enabled: bool = not board.player_move_mode
	board.set_player_move_mode(enabled)
	if enabled:
		table._select("hero_%d"%table.local_peer_id())
		status.text = "Движение: нажмите на свободную клетку. Повторное нажатие выключает режим."
	else:
		status.text = "Выбор: нажмите на существо или предмет."
	move_button.set_pressed_no_signal(enabled)

func _inspect() -> void:
	if not World.can_interact(state,table.local_peer_id(),selected_id,6):
		return
	var e: Dictionary = state["entities"][selected_id]
	var d := _dialog("Осмотр")
	var col = table._column(d,380)
	_portrait(col,110).texture = board.image_for(e["asset"])
	table._label(col,str(e["name"]),20)
	_wrap(col,("Существо" if e["kind"]=="creature" else "Объект")+" • расстояние %d клеток" % World.cell_distance(own(),e))
	_wrap(col,"Подойдите на соседнюю клетку и нажмите «Взаимодействие», чтобы сообщить мастеру о своём намерении.")
	d.popup_centered()

func _interact() -> void:
	if not World.can_interact(state,table.local_peer_id(),selected_id):
		return
	if state["entities"][selected_id].get("asset","") in Chest.ASSETS:
		table.open_chest(selected_id)
		return
	var target: Dictionary = state["entities"][selected_id]
	if target.get("has_dialogue",target.get("dialogue",{}).get("enabled",false)):
		table.open_npc(selected_id)
		return
	if table.explore("interact",selected_id):
		status.text = "Запрос отправлен мастеру. Дождитесь его решения."
	else:
		status.text = "Взаимодействие недоступно."

func _open_journal() -> void:
	journal_dialog = _dialog("Журнал приключения",500)
	var col = table._column(journal_dialog,460)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size.y = 300
	col.add_child(scroll)
	journal_quests = table._column(scroll)
	_fill_journal()
	journal_dialog.popup_centered()

func _fill_journal() -> void:
	if not is_instance_valid(journal_quests):
		return
	_clear_children(journal_quests)
	var list = journal_quests
	var quests: Array = state.get("quests",[])
	if quests.is_empty():
		_wrap(list,"Мастер пока не добавил задания.")
	for q in quests:
		var card := _panel(list)
		var c = table._column(card)
		table._label(c,("✓ " if q["done"] else "○ ")+str(q["title"]),16)
		_wrap(c,str(q.get("description","")))
		_wrap(c,"Выполнено" if q["done"] else "Активно",12)

func _quest_detail(id: String) -> void:
	for q in state.get("quests",[]):
		if q["id"]!=id:
			continue
		var d := _dialog("Задание")
		var col = table._column(d,380)
		table._label(col,str(q["title"]),18)
		_wrap(col,str(q.get("description","")))
		_wrap(col,"Выполнено" if q["done"] else "Активно")
		d.popup_centered()
		return

func _open_sheet(inventory_first: bool) -> void:
	for child in get_children():
		if child is AcceptDialog and child.visible:
			child.hide()
			child.queue_free()
	var e := own()
	if e.is_empty():
		return
	var profile := _profile(table.local_peer_id())
	var saved := Store.load_character(str(profile.get("id",""))) if Store.valid_id(str(profile.get("id",""))) else {}
	sheet_dialog = AdventurerSheet.new()
	add_child(sheet_dialog)
	sheet_dialog.setup(table,e,profile,saved,_texture(e),inventory_first)
	sheet_health = sheet_dialog.health_label
	sheet_dialog.present()

func _open_dice() -> void:
	if is_instance_valid(roll_dialog):
		roll_dialog.popup_centered()
		return
	roll_dialog = _dialog("Бросок кубиков",460)
	var col = table._column(roll_dialog,420)
	var row = table._row(col)
	roll_count = SpinBox.new()
	roll_count.min_value = 1
	roll_count.max_value = 10
	roll_count.value = 1
	row.add_child(roll_count)
	roll_sides = OptionButton.new()
	for sides in [4,6,8,10,12,20,100]:
		roll_sides.add_item("D%d"%sides,sides)
	roll_sides.select(5)
	row.add_child(roll_sides)
	table._label(row,"Модификатор",12)
	roll_modifier = SpinBox.new()
	roll_modifier.min_value = -30
	roll_modifier.max_value = 30
	row.add_child(roll_modifier)
	die = D20.new()
	col.add_child(die)
	die.hide()
	poly_dice=PolyDice.new()
	col.add_child(poly_dice)
	poly_dice.hide()
	roll_result = table._label(col,"Выберите кубики и нажмите «Бросить».",16)
	roll_result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	roll_button = table._button(col,"Бросить",_request_roll)
	_wrap(col,"Результат определяет сервер; его увидит весь отряд.",12)
	roll_dialog.popup_centered()

func _request_roll() -> void:
	if not is_instance_valid(roll_dialog):
		return
	roll_result.text = "Бросок..."
	die.hide()
	poly_dice.hide()
	roll_button.disabled = true
	if not table.explore("roll","",roll_sides.get_selected_id(),int(roll_count.value),int(roll_modifier.value)):
		roll_result.text = "Бросок недоступен."
		roll_button.disabled = false
	else:
		# A rejected or delayed request must not lock the dialog forever.
		var button := roll_button
		get_tree().create_timer(4.0).timeout.connect(func():
			if is_instance_valid(button) and button.disabled:
				button.disabled = false)

func _present_roll(roll: Dictionary) -> void:
	var faces := PackedStringArray()
	for value in roll["values"]:
		faces.append(str(value))
	var caption := "%dd%d: [%s] %+d = %d" %[roll["count"],roll["sides"],", ".join(faces),roll["modifier"],roll["total"]]
	if int(roll["sides"])==20 and int(roll["count"])==1:
		die.show()
		roll_result.text = "D20 вращается..."
		var label := roll_result
		var button := roll_button
		die.finished.connect(func(_face: int):
			if is_instance_valid(label):
				label.text = caption
			if is_instance_valid(button):
				button.disabled = false,CONNECT_ONE_SHOT)
		if die.begin(int(roll["values"][0])):
			return
	die.hide()
	roll_result.text = "Кубики вращаются..."
	var label:=roll_result
	var button:=roll_button
	poly_dice.finished.connect(func():
		if is_instance_valid(label): label.text=caption
		if is_instance_valid(button): button.disabled=false
	,CONNECT_ONE_SHOT)
	if poly_dice.begin(int(roll["sides"]),roll["values"]): return
	poly_dice.hide()
	roll_result.text = caption
	roll_button.disabled = false

func _open_settings() -> void:
	table._open_settings()

func close_popups() -> void:
	if is_instance_valid(session_music.dialog):
		session_music.dialog.hide()
	for child in get_children():
		if child is Window:
			child.hide()
			child.queue_free()


func _open_level_up() -> void:
	if not Advancement.eligible(own()): return
	close_popups()
	level_window=LevelWindow.new()
	add_child(level_window)
	level_window.setup(own(),table.level_up,table.theme)
	level_window.popup_centered(Vector2i(610,570))

func _level_reply(ok: bool,message: String) -> void:
	if is_instance_valid(level_window) and level_window.visible: level_window.response(ok,message)
	status.text=message
