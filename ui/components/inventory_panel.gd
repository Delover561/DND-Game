extends VBoxContainer
## Reusable Ancient Gold interactive equipment and backpack grid.
const UI = preload("res://ui/components/inventory_skin.gd")
const Slot = preload("res://ui/components/inventory_slot.gd")
const Model = preload("res://core/characters/inventory_actions.gd")
const Inventory = preload("res://core/characters/character_inventory.gd")
const ICONS := {"head":"head","armor":"armor","main_hand":"weapon","off_hand":"shield","feet":"feet","amulet":"amulet"}
var hero: Dictionary={}
var submit: Callable
var gear_slots: Dictionary={}
var bag_slots: Dictionary={}
var bag_data: Dictionary={}
var order: Dictionary={}
var grid: GridContainer
var equipment_left: VBoxContainer
var equipment_right: VBoxContainer
var figure: TextureRect
var count_label: Label
var gold_label: Label
var status: Label
var mode_label: Label
var detail: AcceptDialog
var detail_status: Label
var detail_key: String=""
var detail_button: Button
var detail_hp: Label
var editable:=true
var usable:=true
var pending:=false
var signature:=""
var online:=false

func setup(e: Dictionary,art: Texture2D,callback: Callable,remote: bool=false) -> void:
	submit=callback
	online=remote
	add_theme_constant_override("separation",7)
	var sections:=UI.row(self,10)
	var gear:=UI.panel(sections,Color("#1c1a14"),UI.EDGE,9)
	var gc:=UI.column(gear,6)
	UI.label(gc,"ЭКИПИРОВКА",14)
	var mannequin:=UI.row(gc,4)
	equipment_left=UI.column(mannequin,6)
	var frame:=UI.panel(mannequin,Color("#181811"),Color("#453b2a"),3)
	figure=TextureRect.new()
	figure.texture=art
	figure.custom_minimum_size=Vector2(105,220)
	figure.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	figure.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	figure.size_flags_vertical=Control.SIZE_EXPAND_FILL
	frame.add_child(figure)
	equipment_right=UI.column(mannequin,6)
	mode_label=UI.label(gc,"",12,UI.MUTED)
	mode_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	mode_label.custom_minimum_size.x=238
	var bag:=UI.panel(sections,Color("#1b1913"),UI.EDGE,9)
	bag.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var bc:=UI.column(bag,7)
	var head:=UI.row(bc)
	UI.label(head,"РЮКЗАК",14)
	count_label=UI.label(head,"",12,UI.MUTED)
	count_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	count_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	var scroll:=ScrollContainer.new()
	scroll.custom_minimum_size=Vector2(380,252)
	scroll.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	bc.add_child(scroll)
	grid=GridContainer.new()
	grid.columns=6
	grid.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	scroll.add_child(grid)
	gold_label=UI.label(bc,"",15)
	var footer:=UI.column(UI.panel(self,Color("#241f17"),UI.EDGE,8),3)
	UI.label(footer,"ЛКМ — сведения и применение   •   Перетащите предмет в другую ячейку",13,UI.GOLD)
	status=UI.label(footer,"",13,UI.MUTED)
	status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if online: NetworkManager.inventory_result.connect(response)
	refresh(e,true,true)

func refresh(e: Dictionary,can_edit: bool=true,can_use: bool=true) -> void:
	hero=e.duplicate(true)
	editable=can_edit
	usable=can_use
	var inv: Dictionary=hero.get("inventory",Inventory.empty())
	var loot: Dictionary=hero.get("loot",{})
	if is_instance_valid(detail) and detail.visible:
		var selected_item:=Model.item_for(hero,detail_key)
		if selected_item.is_empty():
			detail.hide()
			detail.queue_free()
		elif is_instance_valid(detail_button):
			var is_potion:=not Model.potion(selected_item).is_empty()
			detail_button.disabled=pending or (not usable or int(hero.get("hp",0))<=0 or int(hero.get("hp",0))>=int(hero.get("max_hp",0)) if is_potion else not editable)
			if is_instance_valid(detail_hp): detail_hp.text="Здоровье: %d / %d"%[hero.get("hp",0),hero.get("max_hp",0)]
	var key:=str(inv)+str(loot)+str(editable)
	if key==signature: return
	signature=key
	bag_data=Model.backpack(inv,loot)
	order=Model.layout(inv,loot)
	gear_slots.clear()
	UI.clear(equipment_left)
	UI.clear(equipment_right)
	for slot in ["head","main_hand","feet"]: _equipment(equipment_left,slot)
	for slot in ["amulet","armor","off_hand"]: _equipment(equipment_right,slot)
	mode_label.text="Щит надет  •  +2 КБ" if Model.has_shield(inv) else "Щит не надет"
	if not editable: mode_label.text+="\nСмена снаряжения только вне боя."
	var session_gold:=0
	for item in loot.values():
		if item.get("kind")=="gold": session_gold+=int(item["qty"])
	gold_label.text="Золото: %d"%int(inv.get("gold",0))+("  +  %d за сессию"%session_gold if session_gold>0 else "")
	count_label.text="%d наборов"%bag_data.size()
	UI.clear(grid)
	bag_slots.clear()
	var highest: int=-1
	var reverse: Dictionary={}
	for id in order:
		var cell:=int(order[id])
		reverse[cell]=id
		highest=maxi(highest,cell)
	var cells:=mini(Model.CELLS,maxi(24,ceili(float(highest+2)/6.0)*6))
	for i in range(cells):
		var id:=str(reverse.get(i,""))
		var item:=_display(bag_data.get(id,{}))
		var slot:=Slot.new()
		grid.add_child(slot)
		slot.setup(item,"",58)
		if not id.is_empty():
			bag_slots[id]=slot
			slot.pressed.connect(_open_item.bind(id))
		if editable: slot.drag_setup(_payload(id),{"bag":i},_accept_drop,_drop)

func _display(raw: Dictionary) -> Dictionary:
	if raw.is_empty(): return {}
	var item:=raw.duplicate(true)
	var kind:=UI.kind_for(str(item.get("name","")),str(item.get("slot","")))
	if kind!="misc" or not item.has("kind"): item["kind"]=kind
	return item

func _equipment(parent: VBoxContainer,key: String) -> void:
	var col:=UI.column(parent,2)
	var title:=UI.label(col,Inventory.SLOT_NAMES[Inventory.SLOTS.find(key)],11,UI.MUTED)
	title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var slot:=Slot.new()
	col.add_child(slot)
	var id: String="equip:"+key
	var item:=_display(Model.item_for(hero,id))
	slot.setup(item,ICONS[key],58)
	gear_slots[key]=slot
	if not item.is_empty(): slot.pressed.connect(_open_item.bind(id))
	else: slot.tooltip_text=title.text+": свободно"
	if editable: slot.drag_setup(_payload(id) if not item.is_empty() else {},{"equip":key},_accept_drop,_drop)

func _payload(key: String) -> Dictionary:
	return {} if key.is_empty() else {"inventory_panel":get_instance_id(),"key":key}

func _accept_drop(data: Variant,target: Dictionary) -> bool:
	if pending or not editable or not data is Dictionary or data.get("inventory_panel")!=get_instance_id(): return false
	var key:=str(data.get("key",""))
	var item:=Model.item_for(hero,key)
	if item.is_empty(): return false
	if target.has("equip"):
		return not key.begins_with("equip:") and item.get("slot")==target["equip"]
	if target.has("bag"):
		if not key.begins_with("equip:"): return bag_data.has(key)
		var inv: Dictionary=hero["inventory"]
		var same: String="local:"+str(inv["equipped"].get(key.substr(6),""))
		for other in order:
			if int(order[other])==int(target["bag"]) and other!=same: return false
		return true
	return false

func _drop(data: Dictionary,target: Dictionary) -> void:
	var key:=str(data["key"])
	if target.has("equip"): _dispatch("equip",{"key":key,"slot":target["equip"]})
	elif key.begins_with("equip:"): _dispatch("unequip",{"key":key,"cell":target["bag"]})
	else: _dispatch("move",{"key":key,"cell":target["bag"]})

func _open_item(key: String) -> void:
	var item:=_display(Model.item_for(hero,key))
	if item.is_empty(): return
	detail_key=key
	detail_button=null
	detail_hp=null
	for id in bag_slots: bag_slots[id].set_pressed_no_signal(id==key)
	for id in gear_slots: gear_slots[id].set_pressed_no_signal("equip:"+str(id)==key)
	if is_instance_valid(detail):
		detail.hide()
		detail.queue_free()
	detail=AcceptDialog.new()
	detail.title="Сведения о предмете"
	detail.ok_button_text="Закрыть"
	detail.theme=UI.popup_theme(theme)
	add_child(detail)
	detail.confirmed.connect(detail.queue_free)
	detail.canceled.connect(detail.queue_free)
	detail.close_requested.connect(detail.queue_free)
	var col:=UI.column(detail,8)
	col.custom_minimum_size.x=350
	var head:=UI.row(UI.panel(col,Color("#30271b"),UI.LIGHT,9),10)
	var icon:=Slot.new()
	head.add_child(icon)
	icon.setup(item,"",66)
	icon.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var info:=UI.column(head,4)
	var title:=UI.label(info,str(item["name"]),19)
	title.custom_minimum_size.x=245
	title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	UI.label(info,"Количество: %d"%int(item.get("qty",1)),13,UI.MUTED)
	UI.label(info,str(item.get("source","")),12,UI.MUTED)
	var desc:=UI.label(col,Model.description(item),15,Color("#e2d1af"))
	desc.custom_minimum_size.x=350
	desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var effect:=Model.potion(item)
	if not effect.is_empty():
		UI.label(col,"ЛЕЧЕНИЕ   %dd%d + %d"%[effect[0],effect[1],effect[2]],19,Color("#a3cf9b"))
		detail_hp=UI.label(col,"Здоровье: %d / %d"%[hero.get("hp",0),hero.get("max_hp",0)],13,UI.MUTED)
		_button(col,"Применить зелье",func(): _dispatch("use",{"key":key}),not usable or int(hero.get("hp",0))<=0 or int(hero.get("hp",0))>=int(hero.get("max_hp",0)))
	elif key.begins_with("equip:"):
		_button(col,"Снять снаряжение",func(): _dispatch("unequip",{"key":key,"cell":-1}),not editable)
	elif str(item.get("slot",""))!="":
		_button(col,"Экипировать",func(): _dispatch("equip",{"key":key,"slot":item["slot"]}),not editable)
	detail_status=UI.label(col,"",13,UI.MUTED)
	detail_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	detail.popup_centered(Vector2i(394,0))

func _button(parent: Node,title: String,cb: Callable,locked: bool) -> void:
	var b:=Button.new()
	detail_button=b
	b.text=title
	b.custom_minimum_size.y=36
	b.disabled=locked or pending
	b.pressed.connect(cb)
	parent.add_child(b)

func _dispatch(op: String,args: Dictionary) -> void:
	if pending or (op=="use" and not usable) or (op!="use" and not editable): return
	var result: Variant=submit.call(op,args)
	if not result is Dictionary: result={"ok":false,"message":"Действие недоступно."}
	pending=bool(result.get("pending",false))
	response(bool(result.get("ok",false)),str(result.get("message","Действие недоступно.")),pending)

func response(ok: bool,message: String,waiting: bool=false) -> void:
	pending=waiting
	if not is_instance_valid(status): return
	status.text=message
	status.add_theme_color_override("font_color",UI.MUTED if ok else Color("#dc947e"))
	if is_instance_valid(detail) and detail.visible:
		if ok:
			detail.hide()
			detail.queue_free()
		elif is_instance_valid(detail_status): detail_status.text=message
