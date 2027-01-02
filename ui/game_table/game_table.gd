extends Control
var settings_layer: CanvasLayer
var settings_overlay: Control
var reconnect_window: AcceptDialog
var reconnect_message: Label
var reconnect_retry: Button
const NetBadge = preload("res://ui/components/network_badge.gd")
const Campaign = preload("res://core/saves/campaign_store.gd")
const CampaignWindow = preload("res://ui/game_table/campaign_window.gd")
const CampaignUI = preload("res://ui/components/inventory_skin.gd")
var campaign_window: AcceptDialog
var preview_campaign_id := ""
var preview_campaign_name := "Предпросмотр приключения"
const Rest = preload("res://core/session/rest_model.gd")
const RestWindow = preload("res://ui/game_table/rest_window.gd")
var rest_window: AcceptDialog
var rest_clock_label: Label
var master_rest_button: Button
const InventoryData = preload("res://core/characters/character_inventory.gd")
const InventoryItems = preload("res://core/characters/inventory_actions.gd")
const InventoryPanel = preload("res://ui/components/inventory_panel.gd")
var battle_inventory: AcceptDialog
var battle_inventory_panel: VBoxContainer
const Progress = preload("res://core/characters/character_progress.gd")
const World = preload("res://core/session/world_model.gd")
const Combat = preload("res://core/session/combat_model.gd")
const CombatScreen = preload("res://ui/combat/combat_screen.gd")
const Canvas = preload("res://ui/game_table/map_canvas.gd")
const MusicPanel = preload("res://ui/game_table/session_music.gd")
const PlayerHUD = preload("res://ui/game_table/player_hud.gd")
const ChestWindow = preload("res://ui/game_table/chest_window.gd")
const Chest = preload("res://core/session/chest_data.gd")
const NPCWindow = preload("res://ui/game_table/npc_window.gd")
var npc_window: AcceptDialog
var npc_button: Button
var chest_window: AcceptDialog
var chest_button: Button
var chest_token := 0
const GOLD := Color("#e5c181")
const MUTED := Color("#b9a17c")
const DARK := Color("#141510")
const PANEL := Color("#211c16")
const BORDER := Color("#937749")

class AssetButton extends Button:
	var asset := ""
	func _get_drag_data(_position: Vector2) -> Variant:
		var preview := VBoxContainer.new()
		var picture := TextureRect.new()
		picture.texture = icon
		picture.custom_minimum_size = Vector2(76,76)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		preview.add_child(picture)
		var label := Label.new()
		label.text = text
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		preview.add_child(label)
		set_drag_preview(preview)
		return {"map_asset":asset}

# Simple gold pictograms: fixed-size vector strokes, independent of atlas loading.
class CategoryIcon extends Control:
	var key := ""
	const INK := Color("#d9b677")
	func _line(points: Array) -> void:
		draw_polyline(PackedVector2Array(points),INK,1.8,true)
	func _draw() -> void:
		match key:
			"buildings":
				_line([Vector2(3,12),Vector2(13,3),Vector2(23,12)])
				_line([Vector2(6,10),Vector2(6,23),Vector2(20,23),Vector2(20,10)])
				_line([Vector2(11,23),Vector2(11,15),Vector2(15,15),Vector2(15,23)])
			"furniture":
				_line([Vector2(5,5),Vector2(5,16),Vector2(21,16),Vector2(21,10)])
				_line([Vector2(5,16),Vector2(5,23)])
				_line([Vector2(21,16),Vector2(21,23)])
				_line([Vector2(5,12),Vector2(21,12)])
			"vegetation":
				_line([Vector2(13,2),Vector2(4,12),Vector2(8,12),Vector2(2,20),Vector2(24,20),Vector2(18,12),Vector2(22,12),Vector2(13,2)])
				_line([Vector2(13,20),Vector2(13,25)])
			"storage":
				draw_rect(Rect2(3,7,20,16),INK,false,1.8)
				_line([Vector2(3,13),Vector2(23,13)])
				draw_rect(Rect2(11,11,4,6),INK,false,1.5)
			"decor":
				_line([Vector2(8,3),Vector2(18,3),Vector2(16,7),Vector2(20,14),Vector2(18,23),Vector2(8,23),Vector2(6,14),Vector2(10,7),Vector2(8,3)])
			"lighting":
				_line([Vector2(13,2),Vector2(18,10),Vector2(15,15),Vector2(9,15),Vector2(8,10),Vector2(13,2)])
				_line([Vector2(10,15),Vector2(11,24),Vector2(15,24),Vector2(16,15)])
			"fortifications":
				_line([Vector2(3,23),Vector2(3,5),Vector2(8,5),Vector2(8,10),Vector2(12,10),Vector2(12,5),Vector2(16,5),Vector2(16,10),Vector2(21,10),Vector2(21,5),Vector2(24,5),Vector2(24,23),Vector2(3,23)])
				_line([Vector2(11,23),Vector2(11,17),Vector2(16,17),Vector2(16,23)])
			"dungeons":
				_line([Vector2(4,23),Vector2(4,10),Vector2(8,4),Vector2(18,4),Vector2(22,10),Vector2(22,23),Vector2(4,23)])
				for x in [9,13,17]:
					_line([Vector2(x,6),Vector2(x,23)])
			"nature":
				_line([Vector2(2,23),Vector2(9,7),Vector2(15,16),Vector2(19,11),Vector2(25,23),Vector2(2,23)])
			"magic":
				_line([Vector2(13,2),Vector2(21,12),Vector2(13,24),Vector2(5,12),Vector2(13,2)])
				_line([Vector2(5,12),Vector2(21,12)])
				_line([Vector2(13,2),Vector2(13,24)])

			"heroes":
				_line([Vector2(13,2),Vector2(21,5),Vector2(21,14),Vector2(17,21),Vector2(13,24),Vector2(9,21),Vector2(5,14),Vector2(5,5),Vector2(13,2)])
				_line([Vector2(13,7),Vector2(13,19)])
				_line([Vector2(9,11),Vector2(17,11)])
			"villagers":
				draw_arc(Vector2(13,7),4,0,TAU,20,INK,1.8,true)
				_line([Vector2(4,23),Vector2(5,17),Vector2(9,13),Vector2(17,13),Vector2(21,17),Vector2(22,23)])
			"humanoids":
				_line([Vector2(4,22),Vector2(18,8),Vector2(22,3),Vector2(23,9),Vector2(10,22)])
				_line([Vector2(3,14),Vector2(12,23)])
			"beasts":
				for point in [Vector2(5,8),Vector2(11,5),Vector2(17,5),Vector2(23,8)]:
					draw_circle(point,2.1,INK)
				_line([Vector2(4,18),Vector2(8,13),Vector2(13,11),Vector2(18,13),Vector2(22,18),Vector2(21,22),Vector2(13,20),Vector2(5,22),Vector2(4,18)])
			"undead":
				_line([Vector2(7,19),Vector2(3,14),Vector2(4,7),Vector2(9,3),Vector2(17,3),Vector2(22,7),Vector2(23,14),Vector2(19,19),Vector2(19,24),Vector2(7,24),Vector2(7,19)])
				draw_circle(Vector2(9,12),2.2,INK)
				draw_circle(Vector2(17,12),2.2,INK)
				_line([Vector2(10,20),Vector2(16,20)])
			"monsters":
				_line([Vector2(5,12),Vector2(2,3),Vector2(10,8),Vector2(16,8),Vector2(24,3),Vector2(21,12),Vector2(21,20),Vector2(13,24),Vector2(5,20),Vector2(5,12)])
				draw_circle(Vector2(9,14),1.6,INK)
				draw_circle(Vector2(17,14),1.6,INK)
			"bosses":
				_line([Vector2(3,7),Vector2(8,13),Vector2(13,3),Vector2(18,13),Vector2(23,7),Vector2(21,21),Vector2(5,21),Vector2(3,7)])
				_line([Vector2(5,24),Vector2(21,24)])

@export var preview_as_player := false
@export var preview_as_mage := false
@export var preview_xp := 0
@export var preview_inventory_demo := false
@export var preview_rest_demo := false
@export var preparation_mode := false
var spawn_select: OptionButton
var spawn_button: Button
var demo_players: Dictionary = {}
var player_hud: VBoxContainer
var quest_dialog: AcceptDialog
var quest_items: ItemList
var quest_title: LineEdit
var quest_description: TextEdit
var map_layout: VBoxContainer
var combat_screen: Control
var fight_button: Button
var offline := false
var master := false
var state: Dictionary = {}
var board: Control
var selected_id := ""
var library: VBoxContainer
var category_grid: GridContainer
var object_scroll: ScrollContainer
var category_back: Button
var category_heading: Label
var object_search: LineEdit
var favorite_filter: Button
var brush_toggle: CheckBox
var current_category := ""
var creature_library: VBoxContainer
var creature_grid: GridContainer
var creature_scroll: ScrollContainer
var creature_back: Button
var creature_heading: Label
var creature_search: LineEdit
var creature_favorites: Button
var creature_brush: CheckBox
var current_creature_category := ""
var favorites: Dictionary = {}
const FAVORITES_FILE := "user://world_library_favorites.cfg"
var props: VBoxContainer
var party: VBoxContainer
var roster_heading: Label
var party_tab: Button
var enemy_tab: Button
var enemy_view := false
var flip_button: Button
var camera_mode_button: Button
var fog_dark_button: Button
var fog_light_button: Button
var hero_move_button: Button
var session_music: HBoxContainer
var right_panel: PanelContainer
var left_panel: PanelContainer
var status: Label
var journal: RichTextLabel
var chat: LineEdit
var edit_name: LineEdit
var edit_hidden: CheckBox
var edit_team: OptionButton
var edit_hp: SpinBox
var edit_max: SpinBox
var edit_ac: SpinBox
var edit_scale: SpinBox
var edit_rotation: SpinBox
var edit_cells_x: SpinBox
var edit_cells_y: SpinBox
var map_size_button: Button
var size_dialog: ConfirmationDialog
var size_width: SpinBox
var size_height: SpinBox
var size_preset: OptionButton
var property_title: Label
var editing := false
var leave_dialog: ConfirmationDialog
var load_dialog: ConfirmationDialog

func _ready() -> void:
	offline = not NetworkManager.session_active
	master = (offline and not preview_as_player) or (not offline and NetworkManager.is_host)
	if preparation_mode:
		offline = true
		master = true
		state = World.empty()
		state["width"] = World.NEW_WIDTH
		state["height"] = World.NEW_HEIGHT
		if FileAccess.file_exists(World.PREPARED_MAP_FILE):
			World.load_map(state,World.PREPARED_MAP_FILE)
	elif offline:
		demo_players = {2:{"character":{"class":"warrior","name":"Альрик","hp":12,"max_hp":12,"ac":18,"race":"human","speed":30,"attributes":{"strength":16,"dexterity":12,"constitution":14,"intelligence":10,"wisdom":10,"charisma":10}}},3:{"character":{"class":"mage","name":"Элира","hp":8,"max_hp":8,"ac":11,"race":"elf","speed":30}}}
		if preview_as_mage:
			demo_players[2]["character"]={"class":"mage","name":"Элира","hp":10,"max_hp":10,"ac":12,"race":"elf","level":1,"speed":30,"attributes":{"strength":8,"dexterity":14,"constitution":14,"intelligence":16,"wisdom":12,"charisma":10}}
		if preview_as_player:
			demo_players[4] = {"character":{"class":"cleric","name":"Бран","hp":10,"max_hp":10,"ac":16,"race":"dwarf","speed":25}}
		if preview_rest_demo:
			demo_players[2]["character"]["level"]=3
			demo_players[2]["character"]["xp"]=900
			demo_players[2]["character"]["hp"]=5
		state = World.from_players(demo_players)
		if preview_xp>0: World.award_xp(state,"hero_2",preview_xp)
		if preview_inventory_demo:
			var hero: Dictionary=state["entities"]["hero_2"]
			hero["hp"]=maxi(1,int(hero["max_hp"])-7)
			InventoryData.add_item(hero["inventory"],"Стальной щит","off_hand")
			InventoryData.add_item(hero["inventory"],"Кожаный доспех","armor")
			hero["inventory"]["layout"]=InventoryItems.layout(hero["inventory"])
		World.spawn(state,"goblin",Vector2i(16,6))
		World.spawn(state,"guard",Vector2i(10,12))
		if preview_as_player:
			World.spawn(state,"wolf",Vector2i(13,10))
			World.fog_area(state,Vector2i(20,0),Vector2i(39,9),true)
			World.quest_command(state,"add","","Дорога к деревне","Найдите путь к деревне и осмотрите окрестности.")
	else:
		state = NetworkManager.world_state
		NetworkManager.world_updated.connect(_network_update)
		NetworkManager.chest_result.connect(_chest_reply)
		NetworkManager.npc_result.connect(_npc_result)
		NetworkManager.npc_notice.connect(_npc_notice)
		NetworkManager.connection_lost.connect(_connection_lost)
		NetworkManager.reconnect_status.connect(_show_reconnect)
		NetworkManager.reconnected.connect(_on_reconnected)
		NetworkManager.players_updated.connect(_network_update)
	_build()
	_refresh()
	if not master:
		_select("hero_%d" % local_peer_id())

func local_peer_id() -> int:
	return (1 if master else 2) if offline else NetworkManager.get_local_player_id()

func profile_for(peer_id: int) -> Dictionary:
	var source: Dictionary = demo_players if offline else NetworkManager.players
	return source.get(peer_id,{}).get("character",{})

func explore(op: String,target: String = "",sides: int = 20,count: int = 1,modifier: int = 0) -> bool:
	if master or Combat.active(state):
		return false
	if offline:
		var ok := World.interaction(state,local_peer_id(),target) if op=="interact" else (World.roll_exploration(state,local_peer_id(),sides,count,modifier) if op=="roll" else false)
		if ok:
			_refresh()
		return ok
	return NetworkManager.explore_command(op,target,sides,count,modifier)==OK

func open_npc(id: String) -> void:
	var e: Dictionary = state["entities"].get(id,{})
	if Combat.active(state) or e.get("kind")!="creature" or e.get("player",false) or (not master and not World.can_interact(state,local_peer_id(),id)):
		return
	if is_instance_valid(npc_window):
		npc_window.hide()
		npc_window.queue_free()
	npc_window = NPCWindow.new()
	add_child(npc_window)
	npc_window.setup(self,id)
	npc_window.present()

func edit_npc(id: String,config: Dictionary) -> bool:
	if not master:
		return false
	if offline:
		var ok := World.edit_dialogue(state,id,config)
		if ok: _refresh()
		return ok
	return NetworkManager.edit_npc(id,config)

func npc_action(id: String,op: String,value: String) -> bool:
	if master:
		return false
	if offline:
		var result := World.npc_action(state,local_peer_id(),id,op,value)
		_refresh()
		_npc_result(id,result)
		return true
	return NetworkManager.request_npc(id,op,value)==OK

func reply_npc(actor: int,id: String,line: String) -> bool:
	return NetworkManager.reply_npc(actor,id,line) if master and not offline else false

func _npc_notice(actor: int,id: String) -> void:
	if master and is_instance_valid(status):
		var who: Dictionary = state["entities"].get("hero_%d"%actor,{})
		var npc: Dictionary = state["entities"].get(id,{})
		status.text = "%s ведёт диалог с %s."%[who.get("name","Игрок"),npc.get("name","NPC")]

func _npc_result(id: String,result: Dictionary) -> void:
	if is_instance_valid(npc_window) and npc_window.target==id:
		npc_window.receive(result)

func open_chest(id: String) -> void:
	var e: Dictionary = state.get("entities",{}).get(id,{})
	if Combat.active(state) or not e.get("asset","") in Chest.ASSETS or (not master and not World.can_interact(state,local_peer_id(),id)):
		return
	if is_instance_valid(chest_window):
		chest_window.hide()
		chest_window.queue_free()
	chest_window = ChestWindow.new()
	add_child(chest_window)
	chest_window.setup(self,id)
	chest_window.present()

func chest_edit(id: String,op: String,args: Dictionary) -> Dictionary:
	if not master:
		return {"ok":false,"message":"Только мастер может редактировать."}
	if offline:
		var result := World.chest_command(state,1,id,op,args)
		if result.get("ok",false):
			_refresh()
		return result
	return NetworkManager.edit_chest(id,op,args)

func next_chest_token() -> int:
	chest_token += 1
	return chest_token

func chest_action(id: String,op: String,item: String,token: int) -> bool:
	if master or Combat.active(state):
		return false
	if offline:
		var result := World.chest_command(state,local_peer_id(),id,op,{"item":item})
		_refresh()
		_chest_reply(id,result,token)
		return true
	return NetworkManager.request_chest(id,op,item,token)==OK

func _chest_reply(id: String,result: Dictionary,token: int) -> void:
	if is_instance_valid(chest_window) and chest_window.target==id and chest_window.request_token==token:
		chest_window.receive(result)

func _style(bg: Color,outline: Color = BORDER,margin: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = outline
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.set_content_margin_all(margin)
	return s

func _theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 14
	t.set_color("font_color","Label",GOLD)
	for kind in ["Button","OptionButton","LineEdit","CheckBox"]:
		t.set_color("font_color",kind,GOLD)
		t.set_color("font_hover_color",kind,GOLD)
		t.set_stylebox("normal",kind,_style(Color("#30271c")))
		t.set_stylebox("hover",kind,_style(Color("#433524")))
		t.set_stylebox("pressed",kind,_style(Color("#51402a"),GOLD))
		t.set_stylebox("disabled",kind,_style(DARK))
	return t

func _label(parent: Control,value: String,size_value: int = 14,color: Color = GOLD) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size",size_value)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

func _button(parent: Control,title: String,action: Callable) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size.y = 31
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	b.pressed.connect(action)
	return b

func _column(parent: Node,width: int = 0) -> VBoxContainer:
	var node := VBoxContainer.new()
	node.custom_minimum_size.x = width
	node.add_theme_constant_override("separation",4)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(node)
	return node

func _row(parent: Control) -> HBoxContainer:
	var node := HBoxContainer.new()
	node.add_theme_constant_override("separation",5)
	parent.add_child(node)
	return node

func _panel(parent: Control,width: int = 0) -> PanelContainer:
	var node := PanelContainer.new()
	node.custom_minimum_size.x = width
	node.add_theme_stylebox_override("panel",_style(PANEL))
	parent.add_child(node)
	return node

func _scroll(parent: Control) -> ScrollContainer:
	var node := ScrollContainer.new()
	node.size_flags_vertical = Control.SIZE_EXPAND_FILL
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(node)
	return node

func _build() -> void:
	theme = _theme()
	if not master:
		_build_player()
		return
	var background := ColorRect.new()
	background.color = DARK
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	map_layout = layout
	layout.add_theme_constant_override("separation",5)
	add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var header := _row(layout)
	_settings_title(header)
	_label(header,"ПУЛЬТ МАСТЕРА" if master else "АВАНТЮРИСТ",17)
	var location := _label(header,"Подготовка приключения" if preparation_mode else "Лесная поляна" + ("  •  Предпросмотр" if offline else ""),15,MUTED)
	location.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(header,"Отряд",func(): left_panel.visible = not left_panel.visible)
	if master:
		_button(header,"Библиотека",func(): right_panel.visible = not right_panel.visible)
		map_size_button = _button(header,"Размер карты",_open_map_size)
		_button(header,"Сохранить карту",_save_map)
		_button(header,"Загрузить карту",_confirm_load)
		if not preparation_mode: _button(header,"Кампания",_open_campaign)
	_button(header,"Выйти",_confirm_leave)
	var main := _row(layout)
	main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_panel = _panel(main,184)
	var left := _column(left_panel)
	if master:
		var roster_tabs := _row(left)
		var group := ButtonGroup.new()
		party_tab = _button(roster_tabs,"Отряд",_show_roster.bind(false))
		enemy_tab = _button(roster_tabs,"Враги",_show_roster.bind(true))
		for tab in [party_tab,enemy_tab]:
			tab.toggle_mode = true
			tab.button_group = group
			tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		party_tab.set_pressed_no_signal(true)
	roster_heading = _label(left,"ОТРЯД",16)
	left.add_child(HSeparator.new())
	party = _column(_scroll(left))
	var center := _column(main)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board = Canvas.new()
	board.master = master
	board.local_id = NetworkManager.get_local_player_id()
	center.add_child(board)
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.selected.connect(_select)
	board.move_requested.connect(_move)
	board.place_requested.connect(_place)
	board.fog_requested.connect(_fog_area)
	board.spawn_requested.connect(_place_spawn)
	var tools := _row(center)
	_button(tools,"Выбор",_selection_mode)
	camera_mode_button = _button(tools,"Камера",func(): _set_camera_mode(not board.camera_mode))
	camera_mode_button.toggle_mode = true
	camera_mode_button.tooltip_text = "Перетаскивание карты ЛКМ. Также работает СКМ, ПКМ или пробел + ЛКМ."
	if master:
		flip_button = _button(tools,"Развернуть",_flip_creature)
		flip_button.tooltip_text = "Зеркально развернуть выбранное существо или предмет"
		flip_button.disabled = true
	if not master:
		fight_button = _button(tools,"Атаковать",_attack_selected)
		fight_button.disabled = true
	if preparation_mode:
		spawn_select = OptionButton.new()
		for i in range(1,8):
			spawn_select.add_item("Старт %d"%i,i)
		tools.add_child(spawn_select)
		spawn_select.item_selected.connect(func(_index: int):
			if board.spawn_slot>0:
				board.spawn_slot = spawn_select.get_selected_id()
		)
		spawn_button = _button(tools,"Точка",_toggle_spawn)
		spawn_button.toggle_mode = true
		_button(tools,"Снять",_remove_spawn)
	_button(tools,"Сетка",func(): board.grid_visible = not board.grid_visible)
	_button(tools,"−",func(): board.set_zoom(board.zoom/1.15))
	_button(tools,"Вся карта",board.reset_camera)
	_button(tools,"+",func(): board.set_zoom(board.zoom*1.15))
	status = _label(center,"ЛКМ — выбор • тянуть — ход • СКМ/ПКМ — камера • WASD • колесо — масштаб",12,MUTED)
	status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var bottom := _panel(center)
	var log_box := _column(bottom)
	var journal_header := _row(log_box)
	var log_title := _label(journal_header,"ЖУРНАЛ ПРИКЛЮЧЕНИЯ",15)
	log_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if master and not preparation_mode:
		_button(journal_header,"Задания",_open_quest_editor)
		rest_clock_label=_label(journal_header,Rest.clock_text(state),13,MUTED)
		master_rest_button=_button(journal_header,"Отдых",_confirm_rest)
	journal = RichTextLabel.new()
	journal.bbcode_enabled = false
	journal.custom_minimum_size.y = 68
	journal.scroll_following = true
	journal.fit_content = false
	journal.add_theme_color_override("default_color",MUTED)
	log_box.add_child(journal)
	var chat_row := _row(log_box)
	chat = LineEdit.new()
	chat.placeholder_text = "Сообщение отряду..."
	chat.max_length = 240
	chat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_row.add_child(chat)
	chat.text_submitted.connect(func(_value: String): _send_chat())
	_button(chat_row,"Отправить",_send_chat)
	right_panel = _panel(main,250)
	var right := _column(right_panel)
	_label(right,"БИБЛИОТЕКА",17)
	if master:
		var tabs := TabContainer.new()
		tabs.custom_minimum_size.y = 250
		tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
		right.add_child(tabs)
		_build_object_library(tabs)
		_build_creature_library(tabs)
		right.add_child(HSeparator.new())
		_build_properties(right)
	else:
		_label(right,"УПРАВЛЕНИЕ",15)
		var note := _label(right,"Перетащите своего героя на свободную клетку. Повторный клик по нему или по пустому полю снимает выделение.",14,MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_build_properties(right)
	right_panel.visible = master
	# Full-width lower command bar leaves the map toolbar focused on the camera.
	var footer := _panel(layout)
	var commands := _row(footer)
	if master:
		var battle := _button(commands,"⚔  БОЙ",_open_fight_dialog)
		battle.custom_minimum_size = Vector2(158,48)
		battle.visible = not preparation_mode
		battle.add_theme_font_size_override("font_size",22)
		battle.add_theme_stylebox_override("normal",_style(Color("#512f24"),Color("#c79b61"),9))
		battle.add_theme_stylebox_override("hover",_style(Color("#71472e"),GOLD,9))
		commands.add_child(VSeparator.new())
		hero_move_button = _button(commands,"Перенос героев",_hero_mode)
		hero_move_button.toggle_mode = true
		hero_move_button.visible = not preparation_mode
		hero_move_button.tooltip_text = "Перетаскивайте фигурки любого игрока; другие объекты не выбираются."
		fog_dark_button = _button(commands,"Туман",_toggle_fog.bind(1))
		fog_light_button = _button(commands,"Открыть",_toggle_fog.bind(2))
		for b in [fog_dark_button,fog_light_button,hero_move_button]:
			b.toggle_mode = true
			b.custom_minimum_size.y = 40
		fog_dark_button.tooltip_text = "Проведите ЛКМ по области. Туман скрывает всё за пределами обзора отряда."
		fog_light_button.tooltip_text = "Проведите ЛКМ по области, чтобы убрать туман."
		commands.add_child(VSeparator.new())
	session_music = MusicPanel.new()
	session_music.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	commands.add_child(session_music)
	session_music.setup(master,offline)
	combat_screen = CombatScreen.new()
	add_child(combat_screen)
	combat_screen.setup(self)
	combat_screen.hide()

func _build_player() -> void:
	var bg := ColorRect.new()
	bg.color = DARK
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	player_hud = PlayerHUD.new()
	map_layout = player_hud
	add_child(player_hud)
	player_hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	player_hud.setup(self)
	board = player_hud.board
	status = player_hud.status
	journal = player_hud.journal
	chat = player_hud.chat
	fight_button = player_hud.fight_button
	session_music = player_hud.session_music
	# Legacy editor properties must never be shown to an adventurer.
	right_panel = PanelContainer.new()
	add_child(right_panel)
	right_panel.hide()
	combat_screen = CombatScreen.new()
	add_child(combat_screen)
	combat_screen.setup(self)
	combat_screen.hide()

func _open_quest_editor() -> void:
	if not master:
		return
	if is_instance_valid(quest_dialog):
		quest_dialog.popup_centered()
		return
	quest_dialog = AcceptDialog.new()
	quest_dialog.title = "Задания отряда"
	quest_dialog.ok_button_text = "Закрыть"
	add_child(quest_dialog)
	quest_dialog.confirmed.connect(quest_dialog.queue_free)
	quest_dialog.canceled.connect(quest_dialog.queue_free)
	var col := _column(quest_dialog,460)
	quest_items = ItemList.new()
	quest_items.custom_minimum_size = Vector2(460,160)
	col.add_child(quest_items)
	var row := _row(col)
	_button(row,"Выполнено / активно",_quest_edit.bind("toggle"))
	_button(row,"Удалить",_quest_edit.bind("delete"))
	_label(col,"Название задания",14)
	quest_title = LineEdit.new()
	quest_title.max_length = 96
	quest_title.placeholder_text = "Например, дорога к деревне"
	col.add_child(quest_title)
	_label(col,"Описание",14)
	quest_description = TextEdit.new()
	quest_description.custom_minimum_size.y = 90
	col.add_child(quest_description)
	_button(col,"Выдать задание отряду",_quest_edit.bind("add"))
	_refresh_quest_editor()
	quest_dialog.popup_centered()

func _refresh_quest_editor() -> void:
	if not is_instance_valid(quest_dialog) or not is_instance_valid(quest_items):
		return
	var selected := quest_items.get_selected_items()
	var old := "" if selected.is_empty() else str(quest_items.get_item_metadata(selected[0]))
	quest_items.clear()
	for q in state.get("quests",[]):
		var i := quest_items.add_item(("✓ " if q["done"] else "○ ")+str(q["title"]))
		quest_items.set_item_metadata(i,q["id"])
		quest_items.set_item_tooltip(i,str(q.get("description","")))
		if str(q["id"])==old:
			quest_items.select(i)

func _quest_edit(op: String) -> void:
	if not master or not is_instance_valid(quest_dialog):
		return
	var id := ""
	if op!="add":
		var selected := quest_items.get_selected_items()
		if selected.is_empty():
			return
		id = str(quest_items.get_item_metadata(selected[0]))
	var ok := World.quest_command(state,op,id,quest_title.text,quest_description.text) if offline else NetworkManager.update_quests(op,id,quest_title.text,quest_description.text)
	if ok:
		if op=="add":
			quest_title.clear()
			quest_description.clear()
		if offline:
			_refresh()
	else:
		status.text = "Не удалось изменить задание."

func _build_object_library(tabs: TabContainer) -> void:
	library = VBoxContainer.new()
	library.name = "Объекты"
	library.add_theme_constant_override("separation",4)
	tabs.add_child(library)
	var nav := _row(library)
	category_back = _button(nav,"←",_return_categories)
	category_back.tooltip_text = "Все категории"
	category_heading = _label(nav,"Категории",13)
	category_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	category_heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	favorite_filter = _button(nav,"☆",_rebuild_object_library)
	favorite_filter.toggle_mode = true
	favorite_filter.tooltip_text = "Только избранное"
	object_search = LineEdit.new()
	object_search.placeholder_text = "Поиск объектов..."
	object_search.clear_button_enabled = true
	library.add_child(object_search)
	object_search.text_changed.connect(func(_value: String): _rebuild_object_library())
	brush_toggle = CheckBox.new()
	brush_toggle.text = "Кисть размещения"
	brush_toggle.tooltip_text = "Сохраняет выбранный объект для повторного размещения. ПКМ — отмена."
	library.add_child(brush_toggle)
	object_scroll = _scroll(library)
	category_grid = GridContainer.new()
	category_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	category_grid.custom_minimum_size.x = 208
	category_grid.add_theme_constant_override("h_separation",4)
	category_grid.add_theme_constant_override("v_separation",4)
	object_scroll.add_child(category_grid)
	var config := ConfigFile.new()
	if config.load(FAVORITES_FILE) == OK:
		var saved: Variant = config.get_value("library","favorites",[])
		if saved is Array:
			for asset in saved:
				if asset is String and World.CATALOG.has(asset):
					favorites[asset] = true
	_rebuild_object_library()

func _return_categories() -> void:
	current_category = ""
	object_search.set_text("")
	favorite_filter.set_pressed_no_signal(false)
	_rebuild_object_library()

func _open_category(id: String) -> void:
	current_category = id
	object_search.set_text("")
	favorite_filter.set_pressed_no_signal(false)
	_rebuild_object_library()

func _toggle_favorite(asset: String) -> void:
	if favorites.has(asset):
		favorites.erase(asset)
	else:
		favorites[asset] = true
	var config := ConfigFile.new()
	config.set_value("library","favorites",favorites.keys())
	config.save(FAVORITES_FILE)
	if World.CATALOG.get(asset,{}).get("kind","") == "creature":
		_rebuild_creature_library()
	else:
		_rebuild_object_library()

func _asset_card(parent: Control,asset: String,with_favorite: bool) -> void:
	var holder := _column(parent) if with_favorite else parent
	var b := AssetButton.new()
	b.asset = asset
	b.text = World.CATALOG[asset]["name"]
	var coverage := World.default_footprint(asset)
	b.tooltip_text = "%s • %d×%d кл." % [b.text,coverage.x,coverage.y]
	b.icon = board.image_for(asset)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	b.expand_icon = true
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.custom_minimum_size = Vector2(102,79)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size",12)
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	holder.add_child(b)
	b.pressed.connect(_choose_asset.bind(asset))
	if with_favorite and World.CATALOG[asset]["kind"] == "creature":
		var details := _label(holder,"%d HP • %d×%d" % [World.CATALOG[asset]["hp"],coverage.x,coverage.y],11,MUTED)
		details.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		details.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	if with_favorite:
		var star := _button(holder,"★" if favorites.has(asset) else "☆",_toggle_favorite.bind(asset))
		star.custom_minimum_size.y = 25
		star.tooltip_text = "Убрать из избранного" if favorites.has(asset) else "Добавить в избранное"

func _build_creature_library(tabs: TabContainer) -> void:
	creature_library = VBoxContainer.new()
	creature_library.name = "Существа"
	creature_library.add_theme_constant_override("separation",4)
	tabs.add_child(creature_library)
	var nav := _row(creature_library)
	creature_back = _button(nav,"←",_return_creature_categories)
	creature_back.tooltip_text = "Все категории существ"
	creature_heading = _label(nav,"Категории",13)
	creature_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	creature_heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	creature_favorites = _button(nav,"☆",_rebuild_creature_library)
	creature_favorites.toggle_mode = true
	creature_favorites.tooltip_text = "Только избранные существа"
	creature_search = LineEdit.new()
	creature_search.placeholder_text = "Поиск существ..."
	creature_search.clear_button_enabled = true
	creature_library.add_child(creature_search)
	creature_search.text_changed.connect(func(_value: String): _rebuild_creature_library())
	creature_brush = CheckBox.new()
	creature_brush.text = "Кисть размещения"
	creature_brush.tooltip_text = "Повторно размещает выбранное существо. ПКМ — отмена."
	creature_library.add_child(creature_brush)
	creature_scroll = _scroll(creature_library)
	creature_grid = GridContainer.new()
	creature_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	creature_grid.custom_minimum_size.x = 208
	creature_grid.add_theme_constant_override("h_separation",4)
	creature_grid.add_theme_constant_override("v_separation",4)
	creature_scroll.add_child(creature_grid)
	_rebuild_creature_library()

func _return_creature_categories() -> void:
	current_creature_category = ""
	creature_search.set_text("")
	creature_favorites.set_pressed_no_signal(false)
	_rebuild_creature_library()

func _open_creature_category(id: String) -> void:
	current_creature_category = id
	creature_search.set_text("")
	creature_favorites.set_pressed_no_signal(false)
	_rebuild_creature_library()

func _category_button(parent: Control,category: Dictionary,count: int,action: Callable) -> void:
	var b := _button(parent,"%s (%d)  ›" % [category["name"],count],action)
	b.custom_minimum_size = Vector2(198,46)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.clip_text = false
	for mode in ["normal","hover","pressed","disabled"]:
		var style := b.get_theme_stylebox(mode).duplicate() as StyleBox
		style.set_content_margin(SIDE_LEFT,43)
		b.add_theme_stylebox_override(mode,style)
	var icon := CategoryIcon.new()
	icon.key = category["id"]
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(icon)
	icon.position = Vector2(10,10)
	icon.size = Vector2(26,26)
	icon.queue_redraw()

func _rebuild_object_library() -> void:
	if category_grid != null:
		_rebuild_library("object",category_grid,object_scroll,category_back,category_heading,object_search,favorite_filter,current_category)

func _rebuild_creature_library() -> void:
	if creature_grid != null:
		_rebuild_library("creature",creature_grid,creature_scroll,creature_back,creature_heading,creature_search,creature_favorites,current_creature_category)

func _rebuild_library(kind: String,grid: GridContainer,scroll: ScrollContainer,back: Button,heading: Label,search: LineEdit,favorite: Button,selected_category: String) -> void:
	var categories: Array = World.OBJECT_CATEGORIES if kind == "object" else World.CREATURE_CATEGORIES
	for child in grid.get_children():
		grid.remove_child(child)
		child.queue_free()
	var query := search.text.strip_edges().to_lower()
	var only_favorites := favorite.button_pressed
	favorite.text = "★" if only_favorites else "☆"
	var root_view := selected_category.is_empty() and query.is_empty() and not only_favorites
	back.visible = not root_view
	grid.columns = 1 if root_view else 2
	scroll.scroll_vertical = 0
	if root_view:
		heading.text = "Категории"
		for category in categories:
			var count := 0
			for asset in World.CATALOG:
				if World.CATALOG[asset]["kind"] == kind and World.CATALOG[asset].get("category","") == category["id"]:
					count += 1
			var action := _open_category.bind(category["id"]) if kind == "object" else _open_creature_category.bind(category["id"])
			_category_button(grid,category,count,action)
		return
	heading.text = "Поиск" if not query.is_empty() else ("Избранное" if only_favorites else "")
	if heading.text.is_empty():
		for category in categories:
			if category["id"] == selected_category:
				heading.text = category["name"]
	var count := 0
	for asset in World.CATALOG:
		var data: Dictionary = World.CATALOG[asset]
		if data["kind"] != kind:
			continue
		if only_favorites and not favorites.has(asset):
			continue
		if not query.is_empty():
			var category_match := false
			for category in categories:
				if category["id"] == data.get("category","") and query in str(category["name"]).to_lower():
					category_match = true
			if query not in str(data["name"]).to_lower() and query not in str(asset).to_lower() and not category_match:
				continue
		elif not only_favorites and data.get("category","") != selected_category:
			continue
		_asset_card(grid,asset,true)
		count += 1
	if count == 0:
		grid.columns = 1
		_label(grid,"Ничего не найдено",13,MUTED)

func _spin(parent: Control,label_text: String,minimum: float,maximum: float,step_value: float,field_name: String) -> SpinBox:
	var row := _row(parent)
	var l := _label(row,label_text,13,MUTED)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var field := SpinBox.new()
	field.min_value = minimum
	field.max_value = maximum
	field.step = step_value
	field.custom_minimum_size.x = 78
	row.add_child(field)
	field.value_changed.connect(func(value: float):
		if not editing: _change({field_name:value if field_name=="scale" else int(value)})
	)
	return field

func _build_properties(parent: Control) -> void:
	var scroll := _scroll(parent)
	scroll.custom_minimum_size.y = 180 if master else 100
	props = _column(scroll)
	property_title = _label(props,"Выберите объект",17)
	property_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	edit_name = LineEdit.new()
	edit_name.max_length = 40
	props.add_child(edit_name)
	edit_name.text_submitted.connect(func(value: String): _change({"name":value}))
	edit_hidden = CheckBox.new()
	edit_hidden.text = "Скрыть от игроков"
	props.add_child(edit_hidden)
	edit_hidden.toggled.connect(func(value: bool): _change({"hidden":value}))
	edit_team = OptionButton.new()
	for name_value in ["Союзник","Противник","Нейтральный"]:
		edit_team.add_item(name_value)
	props.add_child(edit_team)
	edit_team.item_selected.connect(func(index: int): _change({"team":World.TEAMS[index]}))
	edit_hp = _spin(props,"Здоровье",0,9999,1,"hp")
	edit_max = _spin(props,"Макс. HP",1,9999,1,"max_hp")
	edit_ac = _spin(props,"Класс брони",0,100,1,"ac")
	edit_cells_x = _spin(props,"Ширина (кл.)",1,World.MAX_FOOTPRINT,1,"footprint_x")
	edit_cells_y = _spin(props,"Длина (кл.)",1,World.MAX_FOOTPRINT,1,"footprint_y")
	edit_scale = _spin(props,"Видимый масштаб",0.5,4,0.1,"scale")
	edit_rotation = _spin(props,"Поворот",0,360,90,"rotation")
	chest_button = _button(props,"Содержимое сундука",func(): open_chest(selected_id))
	npc_button = _button(props,"Диалог NPC",func(): open_npc(selected_id))
	var actions := _row(props)
	_button(actions,"Копировать",_duplicate)
	_button(actions,"Удалить",_delete)
	props.hide()
	scroll.hide()

func _network_update() -> void:
	if not offline:
		state = NetworkManager.world_state
		_refresh()

func _refresh() -> void:
	board.update_state(state)
	if is_instance_valid(rest_clock_label): rest_clock_label.text=Rest.clock_text(state)
	if is_instance_valid(master_rest_button):
		var pending_count:=0
		for e in state.get("entities",{}).values():
			if e.get("player",false) and Rest.phase(e)=="requested": pending_count+=1
		master_rest_button.text="Отдых (%d)"%pending_count if pending_count>0 else "Отдых"
	if is_instance_valid(rest_window) and rest_window.visible: rest_window.refresh(state)
	if map_size_button != null:
		var dims := World.dimensions(state)
		map_size_button.text = "Карта %d×%d" % [dims.x,dims.y]
	_refresh_roster()
	if is_instance_valid(player_hud):
		player_hud.refresh(state,selected_id)
	_refresh_quest_editor()
	journal.text = "\n".join(PackedStringArray(state["journal"]))
	_refresh_properties()
	_refresh_battle()
	if is_instance_valid(chest_window):
		chest_window.refresh(state)
	if is_instance_valid(npc_window):
		npc_window.refresh(state)
	_refresh_attack()

func _show_roster(show_enemies: bool) -> void:
	enemy_view = show_enemies and master
	if master:
		party_tab.set_pressed_no_signal(not enemy_view)
		enemy_tab.set_pressed_no_signal(enemy_view)
	_refresh_roster()

func _refresh_roster() -> void:
	if party == null:
		return
	var count := 0
	for e in state["entities"].values():
		if e["kind"] == "creature" and e["team"] == "enemy" and not e["player"]:
			count += 1
	roster_heading.text = "ВРАГИ  •  %d" % count if enemy_view else "ОТРЯД"
	if enemy_tab != null:
		enemy_tab.text = "Враги (%d)" % count
	for child in party.get_children():
		party.remove_child(child)
		child.queue_free()
	for id in state["entities"]:
		var e: Dictionary = state["entities"][id]
		if enemy_view:
			if e["kind"] != "creature" or e["team"] != "enemy" or e["player"]:
				continue
		elif not e["player"]:
			continue
		var card := _panel(party)
		var content := _column(card)
		var row := _row(content)
		var icon := TextureRect.new()
		icon.texture = board.image_for(e["asset"])
		icon.custom_minimum_size = Vector2(40,42)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
		var name_column := _column(row)
		var b := _button(name_column,str(e["name"]),_select.bind(id))
		b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		b.custom_minimum_size.x = 0
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.tooltip_text = "%s • клетка %d, %d" % [e["name"],e["cell"].x+1,e["cell"].y+1]
		if enemy_view and bool(e["hidden"]):
			_label(name_column,"Скрыт от игроков",11,MUTED)
		elif e.get("offline",false):
			_label(name_column,"Нет связи",11,Color("#d09a6b"))
		elif int(e["hp"]) <= 0:
			_label(name_column,"Повержен",11,MUTED)
		if master and not offline and not enemy_view:
			var ping:=NetBadge.new()
			content.add_child(ping)
			ping.setup(int(e["owner"]),false,e.get("offline",false))
		_label(content,"HP %d/%d  •  КБ %d" % [e["hp"],e["max_hp"],e["ac"]],12,MUTED)
		var bar := ProgressBar.new()
		bar.show_percentage = false
		bar.custom_minimum_size.y = 6
		bar.max_value = maxi(1,int(e["max_hp"]))
		bar.value = int(e["hp"])
		var hp_color := Color("#bc6254") if enemy_view else Color("#90a96d")
		bar.add_theme_stylebox_override("fill",_style(hp_color,hp_color,0))
		content.add_child(bar)
		if master and not enemy_view:
			var xp:=int(e.get("xp",0))
			var level:=int(e.get("level",1))
			_label(content,"Ур. %d • %d XP"%[level,xp],12,GOLD)
			var xp_bar:=ProgressBar.new()
			xp_bar.show_percentage=false
			xp_bar.custom_minimum_size.y=5
			xp_bar.max_value=maxi(1,Progress.threshold(level+1)-Progress.threshold(level))
			xp_bar.value=xp-Progress.threshold(level) if level<20 else 1
			content.add_child(xp_bar)
			_button(content,"+ Опыт",_open_xp_award.bind(id))
			var grab := _button(content,"Перенести",_grab_hero.bind(id))
			grab.tooltip_text = "Выделить героя на карте; затем перетащить фигурку ЛКМ."
		if enemy_view:
			var quick := _row(content)
			var minus := _button(quick,"−1 HP",_enemy_hp.bind(id,-1))
			var plus := _button(quick,"+1 HP",_enemy_hp.bind(id,1))
			minus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			plus.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			minus.disabled = int(e["hp"]) <= 0
			plus.disabled = int(e["hp"]) >= int(e["max_hp"])
	if party.get_child_count() == 0:
		_label(party,"Нет противников" if enemy_view else "Нет героев",13,MUTED)

func _enemy_hp(id: String,delta: int) -> void:
	if not master:
		return
	var e: Dictionary = state["entities"].get(id,{})
	if e.is_empty() or e["kind"] != "creature" or e["team"] != "enemy" or e["player"]:
		return
	var next_hp := clampi(int(e["hp"])+delta,0,int(e["max_hp"]))
	if offline:
		World.update(state,id,{"hp":next_hp})
		_refresh()
	else:
		NetworkManager.update_world_entity(id,{"hp":next_hp})

func _flip_creature() -> void:
	if not master:
		return
	var e: Dictionary = state["entities"].get(selected_id,{})
	if e.is_empty() or e["kind"] not in ["creature","object"]:
		return
	_change({"facing":-int(e.get("facing",1))})

func _refresh_properties() -> void:
	if props == null:
		return
	var e: Dictionary = state["entities"].get(selected_id,{})
	if flip_button != null:
		flip_button.disabled = e.is_empty() or e.get("kind","") not in ["creature","object"]
	props.visible = not e.is_empty() and master
	props.get_parent().visible = props.visible
	if e.is_empty():
		selected_id = ""
		return
	editing = true
	if is_instance_valid(chest_button):
		chest_button.visible = e.get("asset","") in Chest.ASSETS
	if is_instance_valid(npc_button):
		npc_button.visible = e.get("kind")=="creature" and not e.get("player",false)
	property_title.text = str(e["name"])
	edit_name.text = str(e["name"])
	edit_hidden.set_pressed_no_signal(bool(e["hidden"]))
	edit_hidden.disabled = bool(e["player"])
	edit_team.select(World.TEAMS.find(e["team"]))
	edit_team.disabled = bool(e["player"])
	var creature: bool = e["kind"] == "creature"
	edit_team.visible = creature
	for field in [edit_hp,edit_max,edit_ac]:
		field.get_parent().visible = creature
	edit_hp.set_value_no_signal(float(e["hp"]))
	edit_max.set_value_no_signal(float(e["max_hp"]))
	edit_ac.set_value_no_signal(float(e["ac"]))
	var coverage := World.base_footprint(e)
	edit_cells_x.set_value_no_signal(float(coverage.x))
	edit_cells_y.set_value_no_signal(float(coverage.y))
	edit_scale.set_value_no_signal(float(e["scale"]))
	edit_rotation.get_parent().visible = not creature
	edit_rotation.set_value_no_signal(float(e["rotation"]))
	editing = false

func _select(id: String) -> void:
	selected_id = id
	board.chosen = id
	board.placement = ""
	if is_instance_valid(player_hud):
		if id!="hero_%d"%local_peer_id() and board.player_move_mode:
			board.set_player_move_mode(false)
		player_hud.refresh_selection(id)
	_refresh_properties()
	_refresh_attack()

func _sync_tool_buttons() -> void:
	if fog_dark_button != null:
		fog_dark_button.set_pressed_no_signal(board.fog_mode == 1)
		fog_light_button.set_pressed_no_signal(board.fog_mode == 2)
		hero_move_button.set_pressed_no_signal(board.hero_only)

func _selection_mode() -> void:
	board.spawn_slot = 0
	if is_instance_valid(spawn_button):
		spawn_button.set_pressed_no_signal(false)
	_set_camera_mode(false)
	board.set_fog_mode(0)
	board.hero_only = false
	board.placement = ""
	_sync_tool_buttons()
	status.text = "Выберите фигурку или объект. Перетаскивайте для перемещения."

func _toggle_spawn() -> void:
	var enable: bool = board.spawn_slot==0
	_selection_mode()
	if enable:
		board.spawn_slot = spawn_select.get_selected_id()
		spawn_button.set_pressed_no_signal(true)
		status.text = "Нажмите свободную клетку: старт игрока %d."%board.spawn_slot

func _place_spawn(slot: int,cell: Vector2i) -> void:
	if not preparation_mode:
		return
	if World.spawn_point(state,slot,cell):
		_refresh()
		status.text = "Старт %d установлен."%slot
	else:
		status.text = "Клетка занята, выберите свободное место."

func _remove_spawn() -> void:
	if preparation_mode:
		World.spawn_point(state,spawn_select.get_selected_id(),Vector2i(-1,-1))
		_refresh()

func _grab_hero(id: String) -> void:
	_selection_mode()
	board.hero_only = true
	_select(id)
	_sync_tool_buttons()
	status.text = "Зажмите ЛКМ на выбранном герое и перенесите его на свободную клетку."

func _hero_mode() -> void:
	var enabled: bool = not board.hero_only
	_selection_mode()
	board.hero_only = enabled
	_select("")
	_sync_tool_buttons()
	if enabled:
		status.text = "Перенос героев: зажмите ЛКМ на герое и отпустите на свободной клетке."

func _toggle_fog(mode: int) -> void:
	var next: int = 0 if board.fog_mode == mode else mode
	_selection_mode()
	_select("")
	board.set_fog_mode(next)
	_sync_tool_buttons()
	if next != 0:
		status.text = ("Туман" if next == 1 else "Открытие") + ": зажмите ЛКМ и выделите клетки. Повторное нажатие выключает режим."

func _fog_area(a: Vector2i,b: Vector2i,dark: bool) -> void:
	if not master or Combat.active(state):
		return
	var ok := World.fog_area(state,a,b,dark) if offline else NetworkManager.set_world_fog(a,b,dark)
	if ok and offline:
		_refresh()
	status.text = ("Туман наложен. Обзор героев: 3 клетки." if dark else "Зона открыта.") if ok else "Не удалось изменить туман."

func _set_camera_mode(enabled: bool) -> void:
	board.set_camera_mode(enabled)
	_sync_tool_buttons()
	if camera_mode_button != null:
		camera_mode_button.set_pressed_no_signal(enabled)
	if enabled:
		status.text = "Камера: перетаскивайте карту ЛКМ, СКМ или ПКМ; WASD — движение."
	else:
		status.text = "ЛКМ — выбор • тянуть — ход • СКМ/ПКМ — камера • WASD • колесо — масштаб"

func _choose_asset(asset: String) -> void:
	_selection_mode()
	board.placement = asset
	var extent := World.default_footprint(asset)
	status.text = "Разместить: %s • %d×%d клеток" % [World.CATALOG[asset]["name"],extent.x,extent.y]

func _place(asset: String,cell: Vector2i) -> void:
	if not master:
		return
	var kind: String = World.CATALOG.get(asset,{}).get("kind","")
	var keep_brush: bool = (kind == "object" and brush_toggle != null and brush_toggle.button_pressed) or (kind == "creature" and creature_brush != null and creature_brush.button_pressed)
	var id := World.spawn(state,asset,cell) if offline else NetworkManager.spawn_world_entity(asset,cell)
	if not id.is_empty():
		if offline: _refresh()
		_select(id)
		if keep_brush:
			board.placement = asset
			status.text = "Кисть: %s • ПКМ — отмена" % World.CATALOG[asset]["name"]
		else:
			status.text = "Существо размещено" if kind == "creature" else "Объект размещён"
	else:
		status.text = "Недостаточно свободных клеток, граница карты или лимит объектов."

func _move(id: String,cell: Vector2i) -> void:
	var ok: bool
	if offline:
		ok = World.move(state,id,cell,local_peer_id())
		if ok: _refresh()
	else:
		ok = NetworkManager.move_world_entity(id,cell) == OK
	if not ok:
		status.text = "Перемещение невозможно."

func _change(changes: Dictionary) -> void:
	if not master or editing or selected_id.is_empty() or not state["entities"].has(selected_id):
		return
	if changes.has("footprint_x") or changes.has("footprint_y"):
		var coverage := World.base_footprint(state["entities"][selected_id])
		coverage.x = int(changes.get("footprint_x",coverage.x))
		coverage.y = int(changes.get("footprint_y",coverage.y))
		changes = {"footprint":coverage}
	var ok := World.update(state,selected_id,changes) if offline else NetworkManager.update_world_entity(selected_id,changes)
	if offline:
		_refresh()
	elif not ok:
		_refresh_properties()
	if not ok:
		status.text = "Изменение невозможно: область занята или выходит за край карты."

func _duplicate() -> void:
	if not master:
		return
	var id := World.duplicate_entity(state,selected_id) if offline else NetworkManager.duplicate_world_entity(selected_id)
	if id.is_empty():
		status.text = "Нет свободного места для копии."
	else:
		if offline: _refresh()
		_select(id)

func _delete() -> void:
	if not master:
		return
	var ok := World.remove(state,selected_id) if offline else NetworkManager.delete_world_entity(selected_id)
	if ok:
		_selection_mode()
		_select("")
		if offline: _refresh()
	else:
		status.text = "Героя игрока нельзя удалить."

func _open_map_size() -> void:
	if not master:
		return
	if size_dialog == null:
		size_dialog = ConfirmationDialog.new()
		size_dialog.title = "Размер игровой карты"
		size_dialog.ok_button_text = "Применить"
		size_dialog.cancel_button_text = "Отмена"
		add_child(size_dialog)
		var content := VBoxContainer.new()
		content.custom_minimum_size.x = 320
		content.add_theme_constant_override("separation",8)
		size_dialog.add_child(content)
		_label(content,"Размер в клетках",16)
		size_preset = OptionButton.new()
		for value in ["Свой размер","24 × 16 — малая","40 × 30 — обычная","60 × 40 — большая","80 × 60 — огромная","100 × 100 — максимальная"]:
			size_preset.add_item(value)
		content.add_child(size_preset)
		var width_row := _row(content)
		var width_label := _label(width_row,"Ширина")
		width_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_width = SpinBox.new()
		size_width.min_value = World.MIN_MAP
		size_width.max_value = World.MAX_MAP
		size_width.step = 1
		width_row.add_child(size_width)
		var height_row := _row(content)
		var height_label := _label(height_row,"Длина")
		height_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_height = SpinBox.new()
		size_height.min_value = World.MIN_MAP
		size_height.max_value = World.MAX_MAP
		size_height.step = 1
		height_row.add_child(size_height)
		var note := _label(content,"Уменьшение не удаляет объекты: сначала освободите клетки за границами.",13,MUTED)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		size_preset.item_selected.connect(_map_preset)
		size_width.value_changed.connect(func(_value: float): size_preset.select(0))
		size_height.value_changed.connect(func(_value: float): size_preset.select(0))
		size_dialog.confirmed.connect(_apply_map_size)
	var dims := World.dimensions(state)
	size_width.set_value_no_signal(dims.x)
	size_height.set_value_no_signal(dims.y)
	size_preset.select(0)
	size_dialog.popup_centered(Vector2i(370,270))

func _map_preset(index: int) -> void:
	var presets := [Vector2i.ZERO,Vector2i(24,16),Vector2i(40,30),Vector2i(60,40),Vector2i(80,60),Vector2i(100,100)]
	if index > 0 and index < presets.size():
		var selected: Vector2i = presets[index]
		size_width.set_value_no_signal(selected.x)
		size_height.set_value_no_signal(selected.y)

func _apply_map_size() -> void:
	if not master:
		return
	var width := int(size_width.value)
	var height := int(size_height.value)
	var ok := World.resize_map(state,width,height) if offline else NetworkManager.resize_world_map(width,height)
	if ok:
		if offline:
			_refresh()
		board.reset_camera()
		status.text = "Размер карты: %d×%d клеток." % [width,height]
	else:
		status.text = "Нельзя уменьшить карту: часть объектов или героев находится за новыми границами."

func _save_map() -> void:
	var error := World.save_map(state,World.PREPARED_MAP_FILE if preparation_mode else World.MAP_FILE) if offline else NetworkManager.save_world_map()
	status.text = ("Подготовленная карта сохранена." if preparation_mode else "Карта сохранена локально.") if error == OK else ("Не удалось сохранить: проверьте свободные точки старта." if preparation_mode else "Не удалось сохранить карту.")

func _confirm_load() -> void:
	if load_dialog == null:
		load_dialog = ConfirmationDialog.new()
		load_dialog.title = "Загрузить карту?"
		load_dialog.dialog_text = "Текущие объекты будут заменены последним локальным сохранением. Герои останутся."
		add_child(load_dialog)
		load_dialog.confirmed.connect(_load_map)
	load_dialog.popup_centered()

func _load_map() -> void:
	var ok := World.load_map(state,World.PREPARED_MAP_FILE if preparation_mode else World.MAP_FILE) if offline else NetworkManager.load_world_map()
	if ok:
		_select("")
		if offline: _refresh()
	status.text = "Карта загружена." if ok else "Не удалось загрузить карту."

func _send_chat() -> void:
	if chat.text.strip_edges().is_empty():
		return
	if offline:
		World.append_log(state,("Мастер" if master else str(profile_for(local_peer_id()).get("name","Авантюрист")))+": "+chat.text)
		_refresh()
	else:
		if NetworkManager.send_world_chat(chat.text) != OK:
			status.text = "Сообщение не отправлено."
			return
	chat.clear()

func _confirm_leave() -> void:
	if not is_instance_valid(leave_dialog):
		leave_dialog = ConfirmationDialog.new()
		leave_dialog.title = "Покинуть приключение?"
		leave_dialog.dialog_text = "Несохранённые изменения будут потеряны. Для полного сохранения используйте кнопку «Кампания»." if master and not preparation_mode else "Несохранённые изменения карты будут потеряны." if master else "Вы отключитесь от комнаты."
		add_child(leave_dialog)
		leave_dialog.confirmed.connect(_leave)
	leave_dialog.popup_centered()

func _leave() -> void:
	if not offline:
		NetworkManager.disconnect_game()
	get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")

func _connection_lost() -> void:
	NetworkManager.disconnect_message = "Мастер завершил приключение или потерял соединение."
	get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")

func _refresh_battle() -> void:
	if not is_instance_valid(combat_screen): return
	combat_screen.refresh(state,local_peer_id())
	map_layout.visible = not combat_screen.visible
	if combat_screen.visible and is_instance_valid(player_hud):
		player_hud.close_popups()
	if is_instance_valid(battle_inventory):
		if not Combat.active(state):
			battle_inventory.hide()
			battle_inventory.queue_free()
		elif is_instance_valid(battle_inventory_panel):
			_refresh_battle_inventory()
	if not Combat.active(state) and state.has("combat"):
		status.text = str(state["combat"].get("message","Бой завершён."))

func _refresh_attack() -> void:
	if fight_button == null: return
	var e: Dictionary = state.get("entities",{}).get(selected_id,{})
	var own: Dictionary = state.get("entities",{}).get(Combat.hero_id(local_peer_id()),{})
	fight_button.disabled = not Combat.valid_fighter(e) or e.get("player",false) or not Combat.valid_fighter(own) or not Combat.nearby(own,e) or e.get("hidden",false) or World.obscured(state,e.get("cell",Vector2i(-1,-1)),local_peer_id()) or World.obscured(state,own.get("cell",Vector2i(-1,-1)),local_peer_id())
	fight_button.tooltip_text = "Выберите противника в радиусе 6 клеток."

func _combat_command(op: String,a: String = "",b: String = "") -> void:
	if offline:
		if Combat.command(state,local_peer_id(),op,a,b):
			_refresh()
		else:
			status.text = "Действие недоступно."
	else:
		if NetworkManager.combat_command(op,a,b)!=OK:
			status.text = "Действие недоступно."

func _attack_selected() -> void:
	if fight_button != null and not fight_button.disabled:
		_combat_command("start",selected_id)

func _open_fight_dialog() -> void:
	if not master or Combat.active(state): return
	var dialog := ConfirmationDialog.new()
	dialog.title = "Начать бой"
	dialog.ok_button_text = "Начать сражение"
	var column := VBoxContainer.new()
	column.custom_minimum_size = Vector2(340,0)
	dialog.add_child(column)
	_label(column,"Кто начинает атаку?",15)
	var enemy := OptionButton.new()
	column.add_child(enemy)
	_label(column,"Кого атакует?",15)
	var hero := OptionButton.new()
	column.add_child(hero)
	for id in state["entities"]:
		var e: Dictionary = state["entities"][id]
		if not Combat.valid_fighter(e): continue
		var picker := hero if e["player"] else enemy
		picker.add_item(str(e["name"]))
		picker.set_item_metadata(picker.item_count-1,id)
		if id == selected_id: picker.select(picker.item_count-1)
	_label(column,"Герои в радиусе 6 клеток от цели вступят в бой. Остальные наблюдают.",13,MUTED)
	add_child(dialog)
	dialog.get_ok_button().disabled = enemy.item_count==0 or hero.item_count==0
	dialog.confirmed.connect(func():
		if enemy.selected>=0 and hero.selected>=0:
			_combat_command("start",str(enemy.get_item_metadata(enemy.selected)),str(hero.get_item_metadata(hero.selected)))
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func _confirm_rest() -> void:
	if preparation_mode or Combat.active(state): return
	if is_instance_valid(rest_window):
		rest_window.hide()
		rest_window.queue_free()
	rest_window=RestWindow.new()
	add_child(rest_window)
	rest_window.setup(self)
	rest_window.present()

func rest_action(op: String,args: Dictionary) -> Dictionary:
	if preparation_mode: return {"ok":false,"message":"Отдых доступен в приключении."}
	if not offline: return NetworkManager.rest_command(op,args)
	var result: Dictionary
	if preview_rest_demo and not master and op in ["advance","resume"]:
		var a:=args.duplicate()
		a["id"]=Combat.hero_id(local_peer_id())
		result=Rest.command(state,1,op,a)
	else:
		result=Rest.command(state,local_peer_id(),op,args)
		if preview_rest_demo and not master and op=="request" and result.get("ok",false):
			result=Rest.command(state,1,"approve",{"id":Combat.hero_id(local_peer_id())})
	if result.get("ok",false): _refresh()
	return result

func prepare_spells(prepared: Array,cantrips: Array) -> bool:
	if master or Combat.active(state): return false
	if offline:
		var ok := Combat.prepare_magic(state,local_peer_id(),prepared,cantrips)
		if ok: _refresh()
		return ok
	return NetworkManager.prepare_spells(prepared,cantrips)==OK


func _open_xp_award(id: String) -> void:
	if not master or preparation_mode: return
	if Combat.active(state):
		status.text="Начислите опыт после завершения боя."
		return
	var hero: Dictionary=state["entities"].get(id,{})
	if not hero.get("player",false): return
	var dialog:=ConfirmationDialog.new()
	dialog.title="Награда за приключение"
	dialog.ok_button_text="Начислить опыт"
	add_child(dialog)
	var col:=_column(dialog,340)
	_label(col,"Герой: "+str(hero["name"]),19)
	_label(col,"Количество опыта на каждого получателя",13,MUTED)
	var amount:=SpinBox.new()
	amount.min_value=1
	amount.max_value=1000000
	amount.value=100
	amount.step=1
	col.add_child(amount)
	var everyone:=CheckBox.new()
	everyone.text="Начислить каждому герою отряда"
	col.add_child(everyone)
	dialog.confirmed.connect(func():
		var target: String="all" if everyone.button_pressed else id
		var ok:=World.award_xp(state,target,int(amount.value)) if offline else NetworkManager.award_experience(target,int(amount.value))
		if ok and offline: _refresh()
		status.text="Опыт начислен." if ok else "Не удалось начислить опыт."
		dialog.queue_free()
	)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func level_up(op: String,args: Dictionary) -> bool:
	if master or Combat.active(state): return false
	if offline:
		var ok:=World.level_up(state,local_peer_id(),op,args)
		if ok: _refresh()
		return ok
	return NetworkManager.request_level_up(op,args)==OK

func inventory_action(op: String,args: Dictionary) -> Dictionary:
	if master: return {"ok":false,"message":"Действие доступно персонажу."}
	if Combat.active(state) and is_instance_valid(combat_screen) and combat_screen._busy(): return {"ok":false,"message":"Дождитесь окончания анимации."}
	if not offline:
		var ok:=NetworkManager.request_inventory(op,args)==OK
		return {"ok":ok,"pending":ok,"message":"Ожидание сервера…" if ok else "Не удалось отправить запрос."}
	var result: Dictionary
	if Combat.active(state):
		var ok:=op=="use" and Combat.command(state,local_peer_id(),"card","potion:"+str(args.get("key","")),Combat.hero_id(local_peer_id()))
		result={"ok":ok,"message":"Зелье применено." if ok else "Сейчас применение недоступно."}
	else:
		result=World.inventory_command(state,local_peer_id(),op,args)
	if result.get("ok",false): _refresh()
	return result

func _open_battle_inventory() -> void:
	if master or not Combat.active(state): return
	var id:=Combat.hero_id(local_peer_id())
	var e: Dictionary=state.get("entities",{}).get(id,{})
	if e.is_empty(): return
	if is_instance_valid(battle_inventory):
		battle_inventory.hide()
		battle_inventory.queue_free()
	battle_inventory=AcceptDialog.new()
	battle_inventory.title="Рюкзак • "+str(e["name"])
	battle_inventory.ok_button_text="Закрыть"
	battle_inventory.theme=preload("res://ui/components/inventory_skin.gd").popup_theme(theme)
	add_child(battle_inventory)
	battle_inventory.confirmed.connect(battle_inventory.queue_free)
	battle_inventory.canceled.connect(battle_inventory.queue_free)
	battle_inventory.close_requested.connect(battle_inventory.queue_free)
	battle_inventory_panel=InventoryPanel.new()
	battle_inventory.add_child(battle_inventory_panel)
	battle_inventory_panel.setup(e,board.image_for(str(e["asset"])),inventory_action,not offline)
	_refresh_battle_inventory()
	battle_inventory.popup_centered(Vector2i(800,450))

func _refresh_battle_inventory() -> void:
	var id:=Combat.hero_id(local_peer_id())
	var e: Dictionary=state.get("entities",{}).get(id,{})
	var f: Dictionary=state.get("combat",{}).get("fighters",{}).get(id,{})
	var use_ok: bool=Combat.current(state)==id and f.get("status","")=="active" and not f.get("bonus",true) and not f.get("effects",{}).has("chill")
	battle_inventory_panel.refresh(e,false,use_ok)


func _open_campaign() -> void:
	if not master or preparation_mode or Combat.active(state): return
	if is_instance_valid(campaign_window):
		campaign_window.hide()
		campaign_window.queue_free()
	campaign_window=CampaignWindow.new()
	add_child(campaign_window)
	campaign_window.setup(self)
	CampaignUI.present(campaign_window,Vector2i(610,530))

func campaign_title() -> String:
	return preview_campaign_name if offline else NetworkManager.campaign_name

func campaign_current_id() -> String:
	return preview_campaign_id if offline else NetworkManager.campaign_id

func _preview_roster() -> Dictionary:
	var roster: Dictionary={}
	for peer in demo_players: roster[int(peer)]=str(peer).pad_zeros(32)
	return roster

func campaign_save(title_value: String,id: String) -> Dictionary:
	if not master or preparation_mode: return Campaign.failure("Сохранение доступно только мастеру в приключении.")
	var result:=Campaign.save(state,_preview_roster(),title_value,id,true) if offline else NetworkManager.save_campaign(title_value,id)
	if result.get("ok",false):
		if offline:
			preview_campaign_id=result["id"]
			preview_campaign_name=result["name"]
		status.text=result["message"]
	return result

func campaign_load_preview(id: String) -> Dictionary:
	if not offline or not master or preparation_mode or Combat.active(state): return Campaign.failure("Загрузка доступна только в предпросмотре мастера.")
	var result:=Campaign.restore(id,_preview_roster(),true)
	if result.get("ok",false):
		state=result["world"]
		preview_campaign_id=result["id"]
		preview_campaign_name=result["name"]
		_select("")
		board.reset_camera()
		_refresh()
	return result


func _settings_title(parent: Control) -> Button:
	var title:=Button.new()
	title.text="DND-Game"
	title.flat=true
	title.add_theme_font_size_override("font_size",21)
	title.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	title.tooltip_text="Настройки · Esc"
	parent.add_child(title)
	title.pressed.connect(_open_settings)
	return title

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or event.keycode!=KEY_ESCAPE: return
	if not offline and NetworkManager.reconnecting: return
	if is_instance_valid(settings_overlay):
		settings_overlay._on_back()
	else: _open_settings()
	get_viewport().set_input_as_handled()

func _open_settings() -> void:
	if not offline and NetworkManager.reconnecting: return
	if is_instance_valid(settings_overlay): return
	if not ResourceLoader.exists("res://ui/settings/settings.gd"):
		status.text="Файл настроек отсутствует. Установите обновление целиком."
		return
	board.release_focus()
	settings_layer=CanvasLayer.new()
	settings_layer.layer=30
	add_child(settings_layer)
	var script: Script=load("res://ui/settings/settings.gd")
	settings_overlay=script.new()
	settings_overlay.adventure_table=self
	settings_overlay.adventure_closed.connect(_close_settings)
	settings_layer.add_child(settings_overlay)
	settings_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	settings_overlay.mouse_filter=Control.MOUSE_FILTER_STOP

func _close_settings() -> void:
	if is_instance_valid(settings_overlay):
		if settings_overlay.awaiting_confirmation: settings_overlay.restore_settings()
		settings_overlay.hide()
	if is_instance_valid(settings_layer): settings_layer.queue_free()
	settings_overlay=null
	settings_layer=null

func _show_reconnect(message: String,can_retry: bool) -> void:
	if offline or master: return
	if not is_instance_valid(reconnect_window):
		_close_settings()
		# Retire stale windows whose IDs belong to the previous peer.
		if is_instance_valid(player_hud): player_hud.close_popups()
		for child in find_children("*","Window",true,false):
			if child!=get_window() and child.visible:
				child.hide()
				if not child is PopupMenu: child.queue_free()
		board.release_focus()
		reconnect_window=AcceptDialog.new()
		reconnect_window.title="Связь с приключением"
		reconnect_window.theme=CampaignUI.popup_theme(theme)
		reconnect_window.exclusive=true
		reconnect_window.unresizable=true
		reconnect_window.get_ok_button().hide()
		add_child(reconnect_window)
		var content:=CampaignUI.column(reconnect_window,12)
		content.custom_minimum_size.x=420
		var headline:=CampaignUI.label(content,"ВОССТАНОВЛЕНИЕ СВЯЗИ",20)
		headline.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		reconnect_message=CampaignUI.label(content,"",15)
		reconnect_message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		var desc:=CampaignUI.label(content,"Ваш персонаж остаётся у мастера. Игра не ставится на паузу.",13,CampaignUI.MUTED)
		desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		var row:=CampaignUI.row(content)
		reconnect_retry=_button(row,"Повторить",NetworkManager.retry_reconnect)
		_button(row,"Выйти в меню",NetworkManager.cancel_reconnect)
		reconnect_window.close_requested.connect(NetworkManager.cancel_reconnect)
		reconnect_window.canceled.connect(NetworkManager.cancel_reconnect)
		CampaignUI.present(reconnect_window,Vector2i(510,250))
	reconnect_message.text=message
	reconnect_retry.disabled=not can_retry

func _on_reconnected() -> void:
	if offline or master: return
	if is_instance_valid(reconnect_window):
		reconnect_window.hide()
		reconnect_window.queue_free()
	reconnect_window=null
	state=NetworkManager.world_state
	board.local_id=local_peer_id()
	board.set_player_move_mode(false)
	if is_instance_valid(combat_screen): combat_screen.reset_after_reconnect(state)
	_select(Combat.hero_id(local_peer_id()))
	_refresh()
	status.text="Связь восстановлена. Вы вернулись в приключение."
