extends Control
const NetBadge = preload("res://ui/components/network_badge.gd")
const FighterCard = preload("res://ui/combat/fighter_status_card.gd")
const Hand = preload("res://ui/combat/action_hand.gd")
const Arena = preload("res://ui/combat/battle_arena.gd")
const Magic = preload("res://core/characters/spellcasting.gd")
const Combat = preload("res://core/session/combat_model.gd")
const World = preload("res://core/session/world_model.gd")
const GOLD := Color("#e5c181")
const MUTED := Color("#b9a17c")
const DARK := Color("#171711")
const PANEL := Color("#261f17")
const RED := Color("#d58170")
const GREEN := Color("#9fc68a")
var table: Control
var snapshot: Dictionary = {}
var actor := 1
var target := ""
var root: VBoxContainer
var battle_id := ""
var previous_revision := -1
var animation_revision := -1
var arena: Control
var backdrop: TextureRect
var previous_hp: Dictionary = {}
var hp_delta := 0
var outro_active := false
var outro_id := ""
var master_open := false
var master_tab := "enemies"
var master_drawer: PanelContainer
var hand: Control
var reinforcement_search := ""
var reinforcement_list: VBoxContainer
var initiative_ids: Array[String] = []
var status_cards: Dictionary = {}
var roster_scroll: Dictionary = {}
var mana_color := Color("#88b8df")

func setup(owner_table: Control) -> void:
	table = owner_table
	theme = table.theme
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop = TextureRect.new()
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var path := "res://assets/world/combat/forest_arena.png"
	backdrop.texture = load(path) if ResourceLoader.exists(path) else table.board.background
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Low-opacity tint lets the arena art remain the focus.
	backdrop.modulate = Color(0.91,0.90,0.86)

func _style(color: Color,border: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(5)
	s.set_content_margin_all(7)
	return s

func _label(parent: Control,value: String,sz: int = 14,color: Color = GOLD) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",color)
	l.custom_minimum_size.y = sz+6
	parent.add_child(l)
	return l

func _button(parent: Control,value: String,callback: Callable,disabled: bool = false) -> Button:
	var b := Button.new()
	b.text = value
	b.disabled = disabled
	b.custom_minimum_size.y = 31
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	parent.add_child(b)
	b.pressed.connect(callback)
	return b

func _row(parent: Control) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation",8)
	parent.add_child(r)
	return r

func _column(parent: Control) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation",5)
	parent.add_child(v)
	return v

func _panel(parent: Control,color: Color = PANEL,border: Color = Color("#937749")) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel",_style(color,border))
	parent.add_child(p)
	return p

func _scroll(parent: Control,horizontal: bool = false) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if horizontal else ScrollContainer.SCROLL_MODE_DISABLED
	s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if horizontal else ScrollContainer.SCROLL_MODE_AUTO
	parent.add_child(s)
	return s

func _visual_event() -> Dictionary:
	var event: Dictionary=snapshot.get("combat",{}).get("last_action",{})
	if int(event.get("rev",-1))>animation_revision: return event
	if is_instance_valid(arena) and arena.is_playing() and str(arena.snapshot.get("combat",{}).get("id",""))==battle_id: return arena.action
	return {}

func _busy() -> bool:
	return not _visual_event().is_empty()

func _before_impact() -> bool:
	var event := _visual_event()
	if event.is_empty(): return false
	return int(event.get("rev",-1))>animation_revision or (is_instance_valid(arena) and arena.action_time<Arena.IMPACT)

func _display_hp(id: String,e: Dictionary) -> int:
	var event := _visual_event()
	if _before_impact() and id==str(event.get("target","")):
		return int(event.get("hp_before",e["hp"]))
	return int(e["hp"])

func _display_active(id: String,f: Dictionary) -> bool:
	var event := _visual_event()
	if _before_impact() and str(event.get("target",""))==id and f.get("status")=="defeated": return int(event.get("hp_before",0))>0
	return f.get("status")=="active"

func _visual_message(c: Dictionary) -> String:
	var event := _visual_event()
	if event.is_empty(): return str(c.get("message",""))
	if _before_impact():
		var name := str(snapshot["entities"].get(event.get("actor",""),{}).get("name",""))
		return name+" · "+str(event.get("card_name","Действие"))
	return str(event.get("message",c.get("message","")))

func _send(op: String,a: String = "",b: String = "") -> void:
	if _busy(): return
	table._combat_command(op,a,b)

func refresh(world: Dictionary,local_actor: int) -> void:
	snapshot = world
	actor = local_actor
	var c: Dictionary = world.get("combat",{})
	var running:=Combat.active(world)
	var last: Dictionary=c.get("last_action",{})
	var final_hit: bool=not running and visible and not outro_active and battle_id==str(c.get("id","")) and int(last.get("rev",-1))>animation_revision and int(c.get("rev",-1))==int(last.get("rev",-1))+1
	if not running and not final_hit and not outro_active:
		hide()
		return
	if outro_active and not running: return
	if running:
		outro_active=false
		outro_id=""
	show()
	if final_hit:
		outro_active=true
		outro_id=battle_id
	if battle_id != c["id"]:
		target = ""
		battle_id = c["id"]
		previous_revision = -1
		animation_revision = -1
		previous_hp.clear()
		master_open = false
		master_tab = "enemies"
		reinforcement_search = ""
		roster_scroll.clear()
	if c["fighters"].get(target,{}).get("status") != "active":
		target = ""
	if previous_revision == c["rev"] and is_instance_valid(root):
		return
	previous_revision = c["rev"]
	var event: Dictionary = c.get("last_action",{})
	var victim: String = str(event.get("target",""))
	var now_hp := int(world["entities"].get(victim,{}).get("hp",0))
	hp_delta = int(event.get("hp_after",now_hp))-int(event.get("hp_before",previous_hp.get(victim,now_hp)))
	for id in c["fighters"]:
		previous_hp[id] = int(world["entities"].get(id,{}).get("hp",0))
	_rebuild()
	_animate_action()
	# The arena signals completion after dice + the complete attack sequence.
	# No fixed timer that could cut off a longer final roll.
	if final_hit and (not is_instance_valid(arena) or not arena.is_playing()): _finish_outro(outro_id)

func _finish_outro(ending: String) -> void:
	if not outro_active or outro_id!=ending or Combat.active(snapshot): return
	outro_active=false
	outro_id=""
	hide()
	if is_instance_valid(table): table.map_layout.show()

func _choose(id: String) -> void:
	if outro_active: return
	target = "" if target == id else id
	_rebuild()

func _status(f: Dictionary) -> String:
	return {"active":"В бою","neutral":"Нейтрален","observer":"Наблюдатель","fled":"Сбежал","defeated":"Повержен"}.get(f["status"],"")

func _toggle_master() -> void:
	master_open = not master_open
	_rebuild()

func _master_tab(tab: String) -> void:
	master_tab = tab
	_rebuild_master()

func _finish_battle() -> void:
	var confirm := ConfirmationDialog.new()
	confirm.dialog_text = "Завершить бой для всех участников?"
	add_child(confirm)
	confirm.confirmed.connect(func(): _send("finish"); confirm.queue_free())
	confirm.canceled.connect(confirm.queue_free)
	confirm.popup_centered()

func _rebuild_master() -> void:
	if is_instance_valid(master_drawer):
		remove_child(master_drawer)
		master_drawer.queue_free()
	master_drawer = null
	if actor != 1 or not master_open or outro_active or _busy(): return
	master_drawer = _panel(self,Color("#201c16"),Color("#c6a567"))
	master_drawer.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	master_drawer.offset_left=-342
	master_drawer.offset_right=-12
	master_drawer.offset_top=100
	master_drawer.offset_bottom=mini(560,int(size.y)-115)
	master_drawer.z_index=10
	var c: Dictionary = snapshot["combat"]
	var v := _column(master_drawer)
	var heading := _row(v)
	var caption := _label(heading,"ПУЛЬТ МАСТЕРА",18)
	caption.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	_button(heading,"×",_toggle_master)
	var tabs := _row(v)
	for entry in [["enemies","Враги"],["reserve","Резерв"],["observers","Зрители"]]:
		var button := _button(tabs,entry[1],_master_tab.bind(entry[0]))
		button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if master_tab==entry[0]:
			button.add_theme_stylebox_override("normal",_style(Color("#4b3923"),GOLD))
	if master_tab=="reserve":
		var search := LineEdit.new()
		search.placeholder_text="Поиск существа..."
		search.text=reinforcement_search
		v.add_child(search)
		var scroll := _scroll(v)
		reinforcement_list=_column(scroll)
		search.text_changed.connect(func(value: String): reinforcement_search=value; _rebuild_reserve())
		_rebuild_reserve()
	else:
		var scroll := _scroll(v)
		var list := _column(scroll)
		if master_tab=="enemies":
			for id in c["fighters"]:
				var f: Dictionary = c["fighters"][id]
				if f["side"]!="enemy": continue
				var e: Dictionary = snapshot["entities"][id]
				var panel := _panel(list,Color("#30271d") if id==Combat.current(snapshot) else Color("#251f18"),GOLD if id==target else Color("#68543b"))
				var row := _row(panel)
				var portrait := TextureRect.new()
				portrait.texture=table.board.image_for(str(e["asset"]))
				portrait.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
				portrait.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				portrait.custom_minimum_size=Vector2(47,50)
				row.add_child(portrait)
				var info := _column(row)
				var name_label := _label(info,str(e["name"]),14)
				name_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
				_label(info,"ХП %d/%d · КД %d" % [e["hp"],e["max_hp"],e["ac"]],12,MUTED)
				var hp := ProgressBar.new()
				hp.max_value=maxi(1,int(e["max_hp"]))
				hp.value=int(e["hp"])
				hp.show_percentage=false
				hp.custom_minimum_size.y=7
				hp.add_theme_stylebox_override("fill",_style(RED,RED))
				info.add_child(hp)
				_button(row,"Цель" if id!=target else "✓",_choose.bind(str(id)),f["status"]!="active")
		else:
			var count := 0
			for id in c["fighters"]:
				var f: Dictionary=c["fighters"][id]
				if f["status"] not in ["observer","neutral"]: continue
				count+=1
				var row := _row(_panel(list,Color("#2b251c"),Color("#68543b")))
				var info := _column(row)
				_label(info,str(snapshot["entities"][id]["name"]),14)
				_label(info,_status(f),12,MUTED)
				_button(row,"Допустить",_send.bind("admit",str(id)))
			if count==0: _label(list,"Нет ожидающих участников",14,MUTED)
	_button(v,"Завершить сражение",_finish_battle)

func _rebuild_reserve() -> void:
	if not is_instance_valid(reinforcement_list): return
	for child in reinforcement_list.get_children():
		reinforcement_list.remove_child(child)
		child.queue_free()
	var query := reinforcement_search.strip_edges().to_lower()
	var c: Dictionary = snapshot["combat"]
	var entries: Array = []
	for id in snapshot["entities"]:
		var e: Dictionary=snapshot["entities"][id]
		if Combat.valid_fighter(e) and not e["player"] and not c["fighters"].has(id):
			entries.append({"name":str(e["name"]),"asset":e["asset"],"op":"reinforce","id":id,"category":"На карте","hp":e["hp"]})
	for asset in World.CATALOG:
		var e: Dictionary=World.CATALOG[asset]
		if e.get("kind")=="creature" and e.get("team")=="enemy":
			entries.append({"name":str(e["name"]),"asset":asset,"op":"spawn","id":asset,"category":"Новый","hp":e["hp"]})
	var count := 0
	for entry in entries:
		if not query.is_empty() and not str(entry["name"]).to_lower().contains(query): continue
		count+=1
		var row := _row(_panel(reinforcement_list,Color("#2b251c"),Color("#68543b")))
		var art := TextureRect.new()
		art.texture=table.board.image_for(str(entry["asset"]))
		art.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size=Vector2(42,44)
		row.add_child(art)
		var info := _column(row)
		var title := _label(info,str(entry["name"]),14)
		title.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		_label(info,"%s · %d ХП" % [entry["category"],entry["hp"]],12,MUTED)
		_button(row,"+",_send.bind(str(entry["op"]),str(entry["id"])))
	if count==0: _label(reinforcement_list,"Ничего не найдено",13,MUTED)

func _build_card_hand(turn: String) -> void:
	if is_instance_valid(hand):
		remove_child(hand)
		hand.queue_free()
	hand = Hand.new()
	add_child(hand)
	hand.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hand.z_index=12
	hand.card_requested.connect(func(card_id: String,target_id: String): _send("card",card_id,target_id))
	if not Combat.controls(snapshot,actor,turn): return
	var f: Dictionary=snapshot["combat"]["fighters"][turn]
	var selected: Dictionary=snapshot["combat"]["fighters"].get(target,{})
	for card in Combat.cards(snapshot["entities"][turn]):
		var automatic: bool=card["kind"] in ["guard","self_heal","temp_hp"]
		var right_side: bool=not selected.is_empty() and (selected["side"]==f["side"] if card["kind"]=="heal" else selected["side"]!=f["side"])
		var used: bool=f[card["slot"]] or (card["once"] and f["spent"].has(card["id"]))
		var allowed: bool=not _busy() and not used and (automatic or (right_side and selected.get("status")=="active"))
		var reason := "ЛКМ · применить" if allowed else ("Действие выполняется" if _busy() else ("Использовано" if used else "Выберите цель"))
		if card.has("potion_key") and (int(snapshot["entities"][turn]["hp"])>=int(snapshot["entities"][turn]["max_hp"]) or f.get("effects",{}).has("chill")):
			allowed=false
			reason="Лечение недоступно или здоровье полное."
		var details: Dictionary=card.duplicate(true)
		details["mana_cost"]=Combat.magic_cost(card)
		hand.add_card(details,allowed,reason,turn if automatic else target)

func _status_card(parent: Control,id: String,turn: String) -> void:
	var f: Dictionary=snapshot["combat"]["fighters"][id]
	var e: Dictionary=snapshot["entities"][id]
	var p:=FighterCard.new()
	p.entity_id=id
	p.title=str(e["name"])
	p.level=int(e.get("level",0))
	p.hp=_display_hp(id,e)
	p.max_hp=int(e["max_hp"])
	p.mana=Combat.mana(e,f)
	p.wizard=Magic.is_wizard(e)
	p.effects=f.get("effects",{}).keys()
	if f.get("guard",false): p.effects.append("guard")
	p.temp_hp=int(e.get("temp_hp",0))
	p.ac=int(e["ac"])+(2 if f.get("guard",false) else 0)
	p.initiative=int(f["initiative"])
	p.is_current=id==turn
	p.is_target=id==target
	p.active=_display_active(id,f)
	p.team_color=GREEN if f["side"]=="party" else RED
	p.state_text="Нет связи" if e.get("offline",false) else ("СЕЙЧАС ХОДИТ" if p.is_current else ("ЦЕЛЬ" if p.is_target else ("В бою" if p.active else _status(f))))
	p.portrait=table.board.image_for(str(e["asset"]))
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	p.tooltip_text=str(e["name"])+"\nХП: %d/%d · КД: %d\n%s: %s\nИнициатива: %d" % [p.hp,p.max_hp,p.ac,"Ячейки" if p.wizard else "Мана","%d/%d" % [p.mana.x,p.mana.y] if p.mana.y>0 else "нет",p.initiative]
	if p.wizard: p.tooltip_text+="\nЯчейки: "+Magic.slot_text(e)
	for effect in p.effects:
		if Magic.CONDITIONS.has(effect): p.tooltip_text+="\n"+Magic.CONDITIONS[effect]["name"]+": "+Magic.CONDITIONS[effect]["description"]
	if p.temp_hp>0: p.tooltip_text+="\nВременные ХП: %d"%p.temp_hp
	parent.add_child(p)
	p.chosen.connect(_choose)
	status_cards[id]=p

func _side_roster(parent: Control,side: String,turn: String) -> void:
	var box := _column(parent)
	box.custom_minimum_size.x=190
	box.size_flags_horizontal=Control.SIZE_FILL
	box.size_flags_vertical=Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation",3)
	var header := _panel(box,Color(0.11,0.09,0.065,0.88),Color("#8b7147"))
	var c: Dictionary=snapshot["combat"]
	var number := 0
	for id in c["fighters"]:
		if c["fighters"][id]["side"]==side and _display_active(str(id),c["fighters"][id]): number+=1
	var title:=_label(header,("ОТРЯД" if side=="party" else "ПРОТИВНИКИ")+"  ·  %d" % number,13,GREEN if side=="party" else RED)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var scroll := _scroll(box)
	roster_scroll[side]=scroll
	var list := _column(scroll)
	list.add_theme_constant_override("separation",3)
	# Keep stable roster ordering; inactive observers remain visible but muted.
	for id in c["fighters"]:
		if c["fighters"][id]["side"]==side and snapshot["entities"].has(id):
			_status_card(list,str(id),turn)

func _initiative(parent: Control,turn: String) -> void:
	initiative_ids.clear()
	var c: Dictionary=snapshot["combat"]
	var row:=_row(parent)
	row.add_theme_constant_override("separation",6)
	var head := _label(_panel(row,Color("#241f17"),Color("#8b7147")),"ОЧЕРЕДЬ
ХОДОВ",11,GOLD)
	head.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var sequence:=_scroll(row,true)
	sequence.custom_minimum_size.y=48
	sequence.size_flags_vertical=Control.SIZE_FILL
	var line:=_row(sequence)
	line.add_theme_constant_override("separation",5)
	line.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line.alignment=BoxContainer.ALIGNMENT_CENTER
	var order: Array=c["order"]
	var index:=int(c["index"])
	for offset in range(order.size()):
		var i: int=(index+offset)%order.size()
		var id: String=str(order[i])
		var f: Dictionary=c["fighters"][id]
		if not _display_active(id,f): continue
		initiative_ids.append(id)
		var number:=initiative_ids.size()
		var current:=id==turn
		var text: String=("%02d  " % number)+str(snapshot["entities"][id]["name"]).left(18)+" · "+str(f["initiative"])
		if snapshot["entities"][id].get("offline",false): text+=" · нет связи"
		var chip:=_button(line,text,_choose.bind(id))
		chip.icon=table.board.image_for(str(snapshot["entities"][id]["asset"]))
		chip.add_theme_constant_override("icon_max_width",32)
		chip.add_theme_font_size_override("font_size",13)
		chip.custom_minimum_size.y=39
		var color:=GOLD if current else (GREEN if f["side"]=="party" else RED)
		var outline:=Color("#a7e1ff") if target==id else color
		chip.add_theme_stylebox_override("normal",_style(Color("#554126") if current else Color("#241f17"),outline))
		chip.add_theme_stylebox_override("hover",_style(Color("#493723"),outline))
		chip.tooltip_text=("Текущий ход" if current else ("Следующий раунд" if i<index else "Очередь: %d" % number))+" · Инициатива %d" % f["initiative"]+" · "+str(snapshot["entities"][id]["name"])

func _rebuild() -> void:
	var previous_action: Dictionary={}
	var previous_action_time:=2.0
	var previous_delta:=0
	if is_instance_valid(arena) and arena.is_playing() and str(arena.snapshot.get("combat",{}).get("id",""))==battle_id:
		previous_action=arena.action.duplicate(true)
		previous_action_time=arena.action_time
		previous_delta=arena.hp_delta
	var scroll_positions: Dictionary={}
	for side in roster_scroll:
		if is_instance_valid(roster_scroll[side]): scroll_positions[side]=roster_scroll[side].scroll_vertical
	if is_instance_valid(root):
		remove_child(root)
		root.queue_free()
	root = VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation",4)
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = 12
	root.offset_right = -12
	root.offset_top = 8
	root.offset_bottom = -8
	var c: Dictionary = snapshot["combat"]
	var turn := Combat.current(snapshot)
	if turn.is_empty() and _before_impact(): turn=str(_visual_event().get("actor",""))
	var title := _row(_panel(root,Color(0.10,0.09,0.06,0.94)))
	table._settings_title(title)
	_label(title,"БОЙ · Раунд %d" % c["round"],18)
	var current_label := _label(title,"Бой завершён" if outro_active and not _before_impact() else "Ход: "+str(snapshot["entities"].get(turn,{}).get("name","—")),17)
	current_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	current_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	current_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	if not table.offline:
		var ping:=NetBadge.new()
		title.add_child(ping)
		ping.setup(0,true)
	if actor == 1 and not outro_active:
		_button(title,"Скрыть управление" if master_open else "Управление мастера",_toggle_master,_busy())
	else:
		if actor!=1 and not outro_active: _button(title,"Рюкзак",table._open_battle_inventory,_busy())
		_label(title,"СРАЖЕНИЕ",13,MUTED)
	_initiative(root,turn)
	status_cards.clear()
	roster_scroll.clear()
	var field:=_row(root)
	field.size_flags_vertical=Control.SIZE_EXPAND_FILL
	field.add_theme_constant_override("separation",7)
	_side_roster(field,"party",turn)
	arena = Arena.new()
	arena.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	arena.size_flags_vertical=Control.SIZE_EXPAND_FILL
	arena.custom_minimum_size.y=210
	field.add_child(arena)
	arena.configure(table.board,snapshot,target)
	if not previous_action.is_empty():
		arena.play_action(previous_action,previous_delta)
		arena.action_time=previous_action_time
	arena.target_selected.connect(_choose)
	arena.action_impact.connect(_on_visual_impact.bind(arena),CONNECT_DEFERRED)
	arena.action_finished.connect(_on_visual_finished.bind(arena),CONNECT_DEFERRED)
	_side_roster(field,"enemy",turn)
	for side in scroll_positions:
		if roster_scroll.has(side): roster_scroll[side].set_deferred("scroll_vertical",int(scroll_positions[side]))
	# A compact message line and two small side docks, not a blocking tray.
	var note_panel := _panel(root,Color(0.10,0.09,0.06,0.77),Color("#675238"))
	note_panel.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	note_panel.custom_minimum_size.x=minf(620.0,size.x-28.0)
	var note := _label(note_panel,_visual_message(c),13,GOLD)
	note.tooltip_text=note.text
	note.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	note.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var footer := _row(root)
	footer.custom_minimum_size.y=95
	var own := Combat.hero_id(actor)
	var owns_turn := Combat.controls(snapshot,actor,turn)
	var f: Dictionary=c["fighters"].get(own,{})
	var left := _column(_panel(footer,Color(0.10,0.09,0.06,0.85)))
	left.get_parent().custom_minimum_size.x=168
	left.get_parent().size_flags_vertical=Control.SIZE_SHRINK_END
	if owns_turn:
		var turn_f: Dictionary=c["fighters"][turn]
		_label(left,"Действие: %s" % ["потрачено" if turn_f["action"] else "готово"],13, MUTED if turn_f["action"] else GOLD)
		_label(left,"Бонус: %s" % ["потрачен" if turn_f["bonus"] else "готов"],13,MUTED if turn_f["bonus"] else Color("#88c9dd"))
	else:
		_label(left,"Ожидание хода" if actor==1 or f.get("status")=="active" else "Наблюдатель",14,MUTED)
	var selection := _label(left,"Цель: "+str(snapshot["entities"].get(target,{}).get("name","—")),12,MUTED)
	selection.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	selection.tooltip_text=selection.text
	var empty := Control.new()
	empty.mouse_filter=Control.MOUSE_FILTER_IGNORE
	empty.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	footer.add_child(empty)
	var right := _column(_panel(footer,Color(0.10,0.09,0.06,0.85)))
	right.get_parent().custom_minimum_size.x=168
	right.get_parent().size_flags_vertical=Control.SIZE_SHRINK_END
	if owns_turn: _button(right,"Завершить ход",_send.bind("next"),_busy())
	if actor!=1:
		_button(right,"Нейтральный",_send.bind("neutral"),f.get("status")!="active" or c["initiator"]==own or _busy())
		_button(right,"Сбежать",_send.bind("flee"),f.get("status")!="active" or _busy())
	elif not owns_turn:
		right.get_parent().hide()
	_rebuild_master()
	_build_card_hand(turn)


func _animate_action() -> void:
	var event: Dictionary = snapshot["combat"].get("last_action",{})
	var rev := int(event.get("rev",-1))
	if rev <= animation_revision: return
	animation_revision = rev
	if event.get("kind") not in ["attack","force","heal","self_heal","guard"]: return
	if is_instance_valid(arena): arena.play_action(event,hp_delta)

func _on_visual_impact(source: Control) -> void:
	if not is_instance_valid(source) or source!=arena or not visible: return
	_rebuild()

func _on_visual_finished(source: Control) -> void:
	if not is_instance_valid(source) or source!=arena or not visible: return
	if outro_active:
		_finish_outro(outro_id)
	elif Combat.active(snapshot):
		_rebuild()


func reset_after_reconnect(world: Dictionary) -> void:
	if is_instance_valid(arena):
		arena.queue_free()
		arena=null
	var c: Dictionary=world.get("combat",{})
	battle_id=str(c.get("id",""))
	animation_revision=int(c.get("last_action",{}).get("rev",-1))
	previous_revision=-1
	previous_hp.clear()
	target=""
	outro_active=false
	outro_id=""
	master_open=false
