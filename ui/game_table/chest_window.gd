extends AcceptDialog
## Shared ancient-gold chest dialog. Server decides all outcomes and quantities.
const World = preload("res://core/session/world_model.gd")
const Chest = preload("res://core/session/chest_data.gd")
const D20 = preload("res://ui/character_sheet/d20_stage.gd")
const GOLD := Color("#e5c181")
const MUTED := Color("#b9a17c")
const GREEN := Color("#99c6a0")
const RED := Color("#de927e")

const GoldUI = preload("res://ui/components/inventory_skin.gd")
const Slot = preload("res://ui/components/inventory_slot.gd")

var table: Control
var target := ""
var heading: Label
var state_label: Label
var message: Label
var artwork: TextureRect
var items_grid: GridContainer
var items_scroll: ScrollContainer
var open_button: Button
var pick_button: Button
var master_controls: VBoxContainer
var locked: CheckBox
var dc: SpinBox
var kind: OptionButton
var item_name: LineEdit
var qty: SpinBox
var die: Control
var pending := false
var request_token := 0
var playing := false
var view_key := ""
var started := false
var item_buttons: Array[Button] = []
var slot_ids: Dictionary = {}
var selected_item := ""
var visible_items: Dictionary = {}
var contents_row: HBoxContainer
var slots_label: Label
var detail_name: Label
var detail_type: Label
var detail_qty: Label
var detail_action: Button
var detail_icon: Button
var content_header: Label

func setup(owner: Control,id: String) -> void:
	table = owner
	target = id
	title = "Сундук"
	ok_button_text = "Закрыть"
	min_size = Vector2i(730,0)
	theme = GoldUI.popup_theme(table.theme)
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	close_requested.connect(queue_free)
	var col: VBoxContainer = table._column(self,700)
	col.add_theme_constant_override("separation",6)
	var banner: PanelContainer = table._panel(col)
	banner.add_theme_stylebox_override("panel",table._style(Color("#292218"),Color("#b69a62"),8))
	var top: HBoxContainer = table._row(banner)
	artwork = TextureRect.new()
	artwork.custom_minimum_size = Vector2(98,70)
	artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(artwork)
	var identity: VBoxContainer = table._column(top)
	heading = table._label(identity,"СУНДУК",24)
	state_label = table._label(identity,"",15,MUTED)
	slots_label = table._label(identity,"",13,MUTED)
	var divider := HSeparator.new()
	col.add_child(divider)
	if table.master:
		master_controls = table._column(col)
		var lock_row: HBoxContainer = table._row(master_controls)
		locked = CheckBox.new()
		locked.text = "Заперт"
		lock_row.add_child(locked)
		table._label(lock_row,"Сложность D20",14)
		dc = SpinBox.new()
		dc.min_value = 1
		dc.max_value = 30
		dc.value = 12
		lock_row.add_child(dc)
		table._button(lock_row,"Применить замок",_configure)
		var add_row: HBoxContainer = table._row(master_controls)
		kind = OptionButton.new()
		for k in Chest.KINDS:
			kind.add_item(Chest.KINDS[k])
			kind.set_item_metadata(kind.item_count-1,k)
		add_row.add_child(kind)
		item_name = LineEdit.new()
		item_name.placeholder_text = "Название предмета"
		item_name.max_length = 60
		item_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_row.add_child(item_name)
		qty = SpinBox.new()
		qty.min_value = 1
		qty.max_value = 999999
		qty.value = 1
		add_row.add_child(qty)
		table._button(add_row,"Добавить",_add)
		kind.item_selected.connect(_kind_changed)
		_kind_changed(0)
	else:
		var actions: HBoxContainer = table._row(col)
		open_button = table._button(actions,"Открыть сундук",_request.bind("open",""))
		pick_button = table._button(actions,"Взломать замок • D20",_request.bind("pick",""))
		open_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		pick_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		die = D20.new()
		col.add_child(die)
		die.hide()
	content_header = table._label(col,"СОДЕРЖИМОЕ",15,GOLD)
	contents_row = GoldUI.row(col,10)
	var grid_panel := GoldUI.panel(contents_row,Color("#171610"),GoldUI.EDGE,8)
	var grid_col := GoldUI.column(grid_panel)
	items_scroll = ScrollContainer.new()
	items_scroll.custom_minimum_size = Vector2(0,315)
	items_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	grid_col.add_child(items_scroll)
	items_grid = GridContainer.new()
	items_grid.columns = 6
	items_grid.add_theme_constant_override("h_separation",5)
	items_grid.add_theme_constant_override("v_separation",5)
	items_scroll.add_child(items_grid)
	var details := GoldUI.panel(contents_row,Color("#211d16"),GoldUI.EDGE,10)
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.custom_minimum_size.x = 225
	var dcol := GoldUI.column(details,9)
	GoldUI.label(dcol,"ПРЕДМЕТ",13,GoldUI.MUTED)
	detail_name = GoldUI.label(dcol,"",20)
	detail_name.custom_minimum_size.x = 195
	detail_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_type = GoldUI.label(dcol,"",14,GoldUI.MUTED)
	detail_type.custom_minimum_size.x = 195
	detail_type.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_qty = GoldUI.label(dcol,"",16)
	detail_qty.custom_minimum_size.x = 195
	detail_qty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	dcol.add_child(spacer)
	detail_action = table._button(dcol,"Убрать" if table.master else "Забрать",_act_selected)
	detail_action.custom_minimum_size.y = 40
	message = table._label(col,"",14,MUTED)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size = Vector2(675,27)
	started = true
	refresh(table.state)

func present() -> void:
	GoldUI.present(self,Vector2i(730,648 if table.master else 610))

func _kind_changed(_index: int) -> void:
	var k := str(kind.get_selected_metadata())
	item_name.editable = k!="gold"
	item_name.text = {"gold":"Золотые монеты","potion":"Зелье лечения","weapon":"Длинный меч","armor":"Кожаный доспех","scroll":"Свиток заклинания","misc":""}.get(k,"")
	qty.max_value = 999999 if k=="gold" else 999
	qty.value = 1

func _configure() -> void:
	_edit("configure",{"locked":locked.button_pressed,"dc":int(dc.value)})

func _add() -> void:
	_edit("add",{"kind":str(kind.get_selected_metadata()),"name":item_name.text,"qty":int(qty.value)})

func _edit(op: String,args: Dictionary) -> void:
	var result: Dictionary = table.chest_edit(target,op,args)
	message.text = str(result.get("message",""))
	message.add_theme_color_override("font_color",GREEN if result.get("ok",false) else RED)
	refresh(table.state)

func _request(op: String,id: String) -> void:
	if pending or playing:
		return
	pending = true
	request_token = table.next_chest_token()
	var token := request_token
	message.text = "Ожидаем решение сервера..."
	message.add_theme_color_override("font_color",MUTED)
	refresh(table.state)
	if not table.chest_action(target,op,id,token):
		receive({"ok":false,"message":"Действие недоступно."})
	else:
		get_tree().create_timer(5.0).timeout.connect(func():
			if is_instance_valid(self) and pending and not playing and request_token==token:
				receive({"ok":false,"message":"Сервер не ответил. Попробуйте снова."}))

func receive(result: Dictionary) -> void:
	if not started or not pending:
		return
	pending = false
	if result.has("face"):
		playing = true
		contents_row.hide()
		content_header.hide()
		die.show()
		message.text = "Проверка ловкости • СЛ %d"%int(result["dc"])
		var finish := func(_face: int):
			playing = false
			die.hide()
			_show_result(result)
			refresh(table.state)
		die.finished.connect(finish,CONNECT_ONE_SHOT)
		if die.begin(int(result["face"])):
			return
		die.finished.disconnect(finish)
		finish.call(int(result["face"]))
	else:
		_show_result(result)
		refresh(table.state)

func _show_result(result: Dictionary) -> void:
	var passed: bool = bool(result.get("passed",result.get("ok",false)))
	if result.has("face"):
		message.text = "D20: %d %+d = %d / СЛ %d  •  %s"%[result["face"],result["mod"],int(result["face"])+int(result["mod"]),result["dc"],result["message"]]
	else:
		message.text = str(result.get("message",""))
	message.add_theme_color_override("font_color",GREEN if passed else RED)

func refresh(snapshot: Dictionary) -> void:
	if not started:
		return
	var e: Dictionary = snapshot.get("entities",{}).get(target,{})
	if e.is_empty() or not e.get("asset","") in Chest.ASSETS or snapshot.get("combat",{}).get("active",false) or (not table.master and not World.can_interact(snapshot,table.local_peer_id(),target)):
		hide()
		queue_free()
		return
	var raw: Dictionary = e.get("chest",Chest.empty())
	var data: Dictionary = raw if table.master or not table.offline else Chest.view(raw,table.local_peer_id(),true)
	heading.text = str(e["name"])
	artwork.texture = table.board.image_for(str(e["asset"]))
	var is_locked: bool = bool(data.get("locked",false))
	var is_open: bool = bool(data.get("opened",false))
	var blocked := pending or playing
	if table.master:
		if view_key.is_empty():
			locked.set_pressed_no_signal(is_locked)
			dc.set_value_no_signal(float(data.get("dc",12)))
		state_label.text = ("Заперт" if is_locked else ("Открыт" if is_open else "Не заперт"))+" • СЛ %d"%int(data.get("dc",12))
	else:
		state_label.text = "Проверка замка..." if blocked else ("Заперт • СЛ %d"%int(data.get("dc",12)) if is_locked else ("Открыт" if is_open else "Не заперт"))
		open_button.disabled = blocked or is_locked or is_open
		pick_button.disabled = blocked or not is_locked or not data.get("can_pick",true)
		pick_button.tooltip_text = "Бросок D20 + модификатор ловкости. Одна попытка до сброса мастером."
	contents_row.visible = not playing
	content_header.visible = not playing
	var show_items: bool = table.master or (is_open and not blocked)
	var items: Dictionary = data.get("items",{}) if show_items else {}
	var key := str([show_items,items,blocked,is_locked])
	if key==view_key:
		return
	view_key = key
	visible_items = items.duplicate(true)
	GoldUI.clear(items_grid)
	item_buttons.clear()
	slot_ids.clear()
	if not visible_items.has(selected_item):
		selected_item = ""
	slots_label.text = "%d / %d ячеек занято"%[items.size(),Chest.MAX_STACKS] if show_items else "Содержимое скрыто"
	content_header.text = "СОДЕРЖИМОЕ" if show_items else "ЗАКРЫТОЕ ХРАНИЛИЩЕ"
	var ids := items.keys()
	for i in range(Chest.MAX_STACKS):
		var slot := Slot.new()
		items_grid.add_child(slot)
		if i<ids.size():
			var id := str(ids[i])
			slot.setup(items[id],"",58)
			slot.disabled = blocked
			slot.pressed.connect(_select_item.bind(id))
			slot_ids[id] = slot
			item_buttons.append(slot)
		else:
			slot.setup({},"",58)
	_update_detail(show_items,blocked)

func _select_item(id: String) -> void:
	selected_item = id
	_update_detail(true,pending or playing)

func _update_detail(show_items: bool,blocked: bool) -> void:
	for id in slot_ids:
		slot_ids[id].set_pressed_no_signal(id==selected_item)
	var item: Dictionary = visible_items.get(selected_item,{})
	if item.is_empty():
		detail_name.text = "Выберите предмет" if show_items and not visible_items.is_empty() else ("Сундук пуст" if show_items else "Сундук закрыт")
		detail_type.text = "Нажмите на ячейку, чтобы посмотреть предмет." if show_items and not visible_items.is_empty() else ("Мастер может наполнить сундук." if table.master else ("В сундуке ничего нет." if show_items else "Откройте сундук, чтобы увидеть содержимое."))
		detail_qty.text = ""
		detail_action.disabled = true
		return
	detail_name.text = str(item["name"])
	detail_type.text = str(Chest.KINDS.get(item["kind"],"Предмет"))
	detail_qty.text = "Количество: %d"%int(item["qty"])
	detail_action.disabled = blocked

func _act_selected() -> void:
	if selected_item.is_empty() or not visible_items.has(selected_item):
		return
	if table.master:
		_edit("remove",{"item":selected_item})
	else:
		_request("take",selected_item)
