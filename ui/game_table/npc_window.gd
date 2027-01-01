extends AcceptDialog
const NPC = preload("res://core/session/npc_dialogue.gd")
const World = preload("res://core/session/world_model.gd")
const GoldUI = preload("res://ui/components/inventory_skin.gd")
var table: Control
var target := ""
var draft: Dictionary
var enabled_box: CheckBox
var node_select: OptionButton
var line_edit: TextEdit
var options: Array[LineEdit] = []
var destinations: Array[SpinBox] = []
var quest_name: LineEdit
var quest_description: TextEdit
var editing_node := 0
var live_players: OptionButton
var live_line: Label
var live_reply: LineEdit
var speech: Label
var answers: VBoxContainer
var say: LineEdit
var note: Label
var pending := false
var attempt := 0
var finished := false

func setup(owner: Control,id: String) -> void:
	table = owner
	target = id
	title = "Диалог NPC" if table.master else "Разговор"
	ok_button_text = "Закрыть"
	theme = GoldUI.popup_theme(table.theme)
	min_size = Vector2i(700,0)
	confirmed.connect(_close)
	canceled.connect(_close)
	close_requested.connect(_close)
	var col := GoldUI.column(self,5)
	col.custom_minimum_size.x = 670
	var e: Dictionary = table.state["entities"][id]
	var banner := GoldUI.panel(col,Color("#292218"),GoldUI.LIGHT,8)
	var row := GoldUI.row(banner,8)
	var art := TextureRect.new()
	art.texture = table.board.image_for(str(e["asset"]))
	art.custom_minimum_size = Vector2(70,70)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(art)
	var identity := GoldUI.column(row)
	GoldUI.label(identity,str(e["name"]),23)
	GoldUI.label(identity,"Редактор диалога" if table.master else "Разговор с персонажем",13,GoldUI.MUTED)
	if table.master:
		draft = NPC.clean(e.get("dialogue",{}))
		enabled_box = CheckBox.new()
		enabled_box.text = "Разрешить разговор"
		enabled_box.button_pressed = draft["enabled"]
		col.add_child(enabled_box)
		var head := GoldUI.row(col)
		GoldUI.label(head,"Узел диалога (1 — начало)",14)
		node_select = OptionButton.new()
		for i in range(1,NPC.MAX_NODES+1):
			node_select.add_item("Узел %d"%i,i)
		head.add_child(node_select)
		node_select.item_selected.connect(_change_node)
		line_edit = TextEdit.new()
		line_edit.placeholder_text = "Реплика NPC"
		line_edit.custom_minimum_size.y = 72
		line_edit.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
		col.add_child(line_edit)
		GoldUI.label(col,"Ответы игрока • переход: 0 — конец, 1–8 — другой узел",13,GoldUI.MUTED)
		for i in range(NPC.MAX_OPTIONS):
			var option_row := GoldUI.row(col)
			var answer := LineEdit.new()
			answer.placeholder_text = "Вариант %d"%(i+1)
			answer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			answer.max_length = 140
			option_row.add_child(answer)
			options.append(answer)
			var dest := SpinBox.new()
			dest.min_value = 0
			dest.max_value = NPC.MAX_NODES
			option_row.add_child(dest)
			destinations.append(dest)
		var quest_row := GoldUI.row(col)
		quest_name = LineEdit.new()
		quest_name.placeholder_text = "Название задания (необязательно)"
		quest_name.max_length = 96
		quest_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quest_row.add_child(quest_name)
		quest_description = TextEdit.new()
		quest_description.placeholder_text = "Описание задания"
		quest_description.custom_minimum_size.y = 50
		quest_description.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		quest_row.add_child(quest_description)
		table._button(col,"Сохранить диалог",_save)
		_load_node()
		if not table.preparation_mode:
			col.add_child(HSeparator.new())
			var live := GoldUI.row(col)
			GoldUI.label(live,"Активный разговор",13)
			live_players = OptionButton.new()
			live_players.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			live_players.item_selected.connect(func(_i: int): _draw_live())
			live.add_child(live_players)
			live_line = GoldUI.label(col,"",13,GoldUI.MUTED)
			live_line.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			var reply_row := GoldUI.row(col)
			live_reply = LineEdit.new()
			live_reply.placeholder_text = "Ответ от имени NPC"
			live_reply.max_length = 480
			live_reply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			reply_row.add_child(live_reply)
			table._button(reply_row,"Ответить",_reply)
	else:
		var conversation := GoldUI.panel(col,Color("#211c16"),GoldUI.EDGE,12)
		var scroll := ScrollContainer.new()
		scroll.custom_minimum_size = Vector2(640,170)
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		conversation.add_child(scroll)
		speech = GoldUI.label(scroll,"Ожидание...",17)
		speech.custom_minimum_size.x = 620
		speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		speech.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		answers = GoldUI.column(col,6)
		var say_row := GoldUI.row(col)
		say = LineEdit.new()
		say.placeholder_text = "Своя реплика мастеру..."
		say.max_length = 240
		say.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		say_row.add_child(say)
		table._button(say_row,"Сказать",_say)
	note = GoldUI.label(col,"",13,GoldUI.MUTED)
	note.custom_minimum_size.x = 650
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if table.master:
		refresh(table.state)

func _close() -> void:
	if not table.master and not finished:
		finished = true
		table.npc_action(target,"end","")
	hide()
	queue_free()

func present() -> void:
	GoldUI.present(self,Vector2i(700,640 if table.master else 535))
	if not table.master:
		_request("start","")

func _store_node() -> void:
	var list: Array = []
	for i in range(options.size()):
		if not options[i].text.strip_edges().is_empty():
			list.append({"text":options[i].text,"next":int(destinations[i].value)})
	draft["nodes"][editing_node] = {"text":line_edit.text,"options":list,"quest":quest_name.text,"description":quest_description.text}

func _load_node() -> void:
	var node: Dictionary = draft["nodes"][editing_node]
	line_edit.text = node["text"]
	quest_name.text = node["quest"]
	quest_description.text = node["description"]
	for i in range(options.size()):
		options[i].text = str(node["options"][i]["text"]) if i<node["options"].size() else ""
		destinations[i].value = int(node["options"][i]["next"]) if i<node["options"].size() else 0

func _change_node(index: int) -> void:
	_store_node()
	editing_node = index
	_load_node()

func _save() -> void:
	_store_node()
	draft["enabled"] = enabled_box.button_pressed
	note.text = "Диалог сохранён." if table.edit_npc(target,draft) else "Проверьте реплику первого узла и все переходы: целевой узел должен содержать текст."

func _draw_live() -> void:
	if live_players.item_count==0:
		live_line.text = "Нет активных разговоров."
		return
	var actor := int(live_players.get_selected_metadata())
	var current: Dictionary = table.state.get("npc_sessions",{}).get(actor,{})
	live_line.text = "Игрок: "+str(current.get("player_line","начал разговор"))

func _reply() -> void:
	if live_players.item_count>0:
		note.text = "Реплика отправлена." if table.reply_npc(int(live_players.get_selected_metadata()),target,live_reply.text) else "Разговор недоступен."
		live_reply.clear()

func refresh(state: Dictionary) -> void:
	if not state["entities"].has(target) or state.get("combat",{}).get("active",false) or (not table.master and not World.can_interact(state,table.local_peer_id(),target)):
		hide()
		queue_free()
		return
	if is_instance_valid(live_players):
		var old := int(live_players.get_selected_metadata()) if live_players.item_count>0 else 0
		live_players.clear()
		for actor in state.get("npc_sessions",{}):
			if state["npc_sessions"][actor].get("target")==target and World.can_interact(state,int(actor),target):
				var hero: Dictionary = state["entities"].get("hero_%d"%int(actor),{})
				live_players.add_item(str(hero.get("name","Игрок")))
				live_players.set_item_metadata(live_players.item_count-1,actor)
				if int(actor)==old:
					live_players.select(live_players.item_count-1)
		_draw_live()

func _request(op: String,value: String) -> void:
	if pending or finished:
		return
	pending = true
	attempt += 1
	var marker := attempt
	note.text = "Ожидаем ответ..."
	if not table.npc_action(target,op,value):
		receive({"ok":false,"message":"Разговор недоступен."})
	else:
		get_tree().create_timer(5.0).timeout.connect(func():
			if pending and attempt==marker:
				receive({"ok":false,"message":"Нет ответа от сервера."}))

func _say() -> void:
	if not say.text.strip_edges().is_empty():
		_request("say",say.text)
		say.clear()

func receive(result: Dictionary) -> void:
	pending = false
	if not result.get("ok",false):
		note.text = str(result.get("message","Разговор недоступен."))
		return
	GoldUI.clear(answers)
	if result.get("ended",false):
		speech.text = str(result.get("message","Разговор завершён."))
		finished = true
		say.editable = false
		note.text = ""
		return
	speech.text = str(result.get("text",""))
	if not str(result.get("reply","")).is_empty():
		speech.text += "\n\n"+str(result["reply"])
	for i in range(result.get("options",[]).size()):
		var button: Button = table._button(answers,str(result["options"][i]),_request.bind("choose",str(i)))
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.tooltip_text = str(result["options"][i])
		button.custom_minimum_size.y = 36
	note.text = ("Вы: "+str(result["player_line"])) if not str(result.get("player_line","")).is_empty() else ""
