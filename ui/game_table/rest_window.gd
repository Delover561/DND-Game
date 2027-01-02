extends AcceptDialog
const UI = preload("res://ui/components/inventory_skin.gd")
const Rest = preload("res://core/session/rest_model.gd")
const Magic = preload("res://core/characters/spellcasting.gd")
const Progress = preload("res://core/characters/character_progress.gd")
const Dice = preload("res://ui/character_sheet/polyhedral_stage.gd")
var table: Control
var root: VBoxContainer
var body: VBoxContainer
var title_label: Label
var message: Label
var die: Control
var roll_button: Button
var pending:=false
var signature:=""
var shown_roll:=""
var arcane_spins: Dictionary={}

func setup(owner: Control) -> void:
	table=owner
	title="Отдых отряда" if table.master else "Отдых авантюриста"
	theme=UI.popup_theme(table.theme)
	ok_button_text="Закрыть"
	root=UI.column(self,7)
	root.custom_minimum_size.x=700 if table.master else 570
	var banner:=UI.column(UI.panel(root,Color("#30271b"),UI.LIGHT,9),3)
	title_label=UI.label(banner,"",23)
	title_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var sc:=ScrollContainer.new()
	sc.custom_minimum_size=Vector2(0,320)
	sc.size_flags_vertical=Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(sc)
	body=UI.column(sc,7)
	if not table.master:
		die=Dice.new()
		root.add_child(die)
		die.custom_minimum_size=Vector2(220,120)
		die.hide()
		die.finished.connect(func():
			signature=""
			refresh(table.state)
		)
	message=_wrap(root,"",13)
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	close_requested.connect(queue_free)
	if not table.offline and not table.master: NetworkManager.rest_result.connect(_response)
	refresh(table.state)

func present() -> void:
	UI.present(self,Vector2i(740 if table.master else 620,545))

func _wrap(parent: Node,value: String,sz: int=14) -> Label:
	var label:=UI.label(parent,value,sz,UI.MUTED)
	label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return label

func _button(parent: Node,title_value: String,cb: Callable,disabled_value: bool=false) -> Button:
	var b:=Button.new()
	b.text=title_value
	b.disabled=disabled_value or pending
	b.custom_minimum_size.y=31
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)
	return b

func refresh(state: Dictionary) -> void:
	if state.get("combat",{}).get("active",false):
		hide()
		queue_free()
		return
	title_label.text=Rest.clock_text(state)
	var entities: Dictionary=state.get("entities",{})
	var hero: Dictionary=entities.get("hero_%d"%table.local_peer_id(),{})
	var key:=str(state.get("clock",480))
	if table.master:
		for e in entities.values():
			if e.get("player",false): key+=str(e.get("name"))+str(e.get("hp"))+str(e.get("rest",{}))+str(e.get("long_ready_at",0))
	else: key+=str(hero.get("rest",{}))+str(hero.get("hp"))+str(Rest.saved_resources(hero))+str(hero.get("level"))+str(hero.get("long_ready_at",0))
	if key==signature: return
	signature=key
	UI.clear(body)
	roll_button=null
	if table.master: _master(state)
	elif not hero.is_empty(): _player(state,hero)

func _time_controls(parent: Node) -> void:
	var row:=UI.row(parent,5)
	for minutes in [10,60,120,480]:
		_button(row,"+%d ч."%(minutes/60) if minutes>=60 else "+10 мин.",_dispatch.bind("advance",{"minutes":minutes}))

func _master(state: Dictionary) -> void:
	var time:=UI.column(UI.panel(body),5)
	UI.label(time,"ИГРОВОЕ ВРЕМЯ",15)
	_time_controls(time)
	var group:=UI.row(time)
	_button(group,"Короткий отдых всем",_dispatch.bind("start_all",{"kind":"short"}))
	_button(group,"Длительный отдых всем",_dispatch.bind("start_all",{"kind":"long"}))
	for id in state.get("entities",{}):
		var e: Dictionary=state["entities"][id]
		if not e.get("player",false): continue
		var r: Dictionary=e.get("rest",{})
		var phase:=Rest.phase(e)
		var card:=UI.column(UI.panel(body,Color("#241f17"),UI.EDGE,7),4)
		var header:=UI.row(card)
		var name:=UI.label(header,str(e["name"]),18)
		name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		UI.label(header,"%d/%d ХП"%[e["hp"],e["max_hp"]],14)
		_wrap(card,_phase_text(e,state),14)
		if phase=="resting" or phase=="interrupted": _progress(card,r)
		var buttons:=UI.row(card)
		match phase:
			"requested":
				_button(buttons,"Разрешить",_dispatch.bind("approve",{"id":id}))
				_button(buttons,"Отклонить",_dispatch.bind("cancel",{"id":id}))
			"resting":
				if r.get("kind")=="long": _button(buttons,"Сон" if r.get("watch",false) else "Дежурство",_dispatch.bind("watch",{"id":id,"value":not r.get("watch",false)}),not r.get("watch",false) and int(r.get("watch_minutes",0))>=120)
				_button(buttons,"Прервать",_dispatch.bind("cancel",{"id":id}))
			"interrupted":
				_button(buttons,"Продолжить",_dispatch.bind("resume",{"id":id}))
				_button(buttons,"Отменить",_dispatch.bind("abandon",{"id":id}))
			_:
				_button(buttons,"Короткий",_dispatch.bind("start",{"id":id,"kind":"short"}),int(e["hp"])<=0)
				_button(buttons,"Длительный",_dispatch.bind("start",{"id":id,"kind":"long"}),int(e["hp"])<=0 or Rest.clock(state)<int(e.get("long_ready_at",0)))

func _phase_text(e: Dictionary,state: Dictionary) -> String:
	var r: Dictionary=e.get("rest",{})
	var kind: String="Короткий отдых" if r.get("kind","")=="short" else "Длительный отдых"
	match Rest.phase(e):
		"requested": return "Запрошен: "+kind
		"resting": return kind+(" · Дежурство" if r.get("watch",false) else (" · Сон" if r["kind"]=="long" else " · Ожидание"))
		"interrupted": return "Прерван · "+kind
		"complete": return str(r.get("result","Отдых завершён"))
	var remaining:=maxi(0,int(e.get("long_ready_at",0))-Rest.clock(state))
	return "Длительный отдых через %d ч. %d мин."%[floori(remaining/60.0),remaining%60] if remaining>0 else "Отдых доступен"

func _progress(parent: Node,r: Dictionary) -> void:
	var bar:=ProgressBar.new()
	bar.max_value=maxi(1,int(r.get("target",60)))
	bar.value=int(r.get("elapsed",0))
	bar.show_percentage=false
	bar.custom_minimum_size.y=9
	bar.add_theme_stylebox_override("background",UI.box(Color("#191811"),UI.EDGE,0))
	bar.add_theme_stylebox_override("fill",UI.box(Color("#a8874e"),UI.GOLD,0))
	parent.add_child(bar)
	var label: String="%d / %d мин."%[int(r.get("elapsed",0)),int(r.get("target",60))]
	if r.get("kind")=="long": label+="  •  Дежурство: %d / 120 мин."%int(r.get("watch_minutes",0))
	_wrap(parent,label,12)

func _player(state: Dictionary,e: Dictionary) -> void:
	var phase:=Rest.phase(e)
	var r: Dictionary=e.get("rest",{})
	var section:=UI.column(UI.panel(body,Color("#292219"),UI.LIGHT,8),5)
	UI.label(section,str(e["name"])+"  •  Уровень %d"%int(e.get("level",1)),19)
	UI.label(section,"ХП  %d / %d"%[e["hp"],e["max_hp"]],16,Color("#e2ac96"))
	var row:=UI.row(section)
	UI.label(row,"Кости здоровья",14)
	for i in range(int(e.get("level",1))):
		# Compact glyphs scale to high levels; individual slots remain legible.
		var l:=UI.label(row,"◆" if i<Rest.remaining_dice(e) else "◇",13,UI.GOLD if i<Rest.remaining_dice(e) else UI.MUTED)
		l.tooltip_text="D%d"%int(Rest.SIDES.get(e.get("class",""),8))
	_wrap(section,"%d / %d  ·  D%d  ·  ТЕЛ %+d"%[Rest.remaining_dice(e),e.get("level",1),Rest.SIDES.get(e.get("class",""),8),Progress.modifier(int(e.get("attributes",{}).get("constitution",10)))],13)
	_wrap(section,_phase_text(e,state),15)
	if phase in ["idle","complete"]:
		var choices:=UI.row(body,8)
		for kind in ["short","long"]:
			var card:=UI.column(UI.panel(choices,Color("#282218"),UI.EDGE,8),6)
			card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var heading:=UI.label(card,"КОРОТКИЙ ОТДЫХ" if kind=="short" else "ДЛИТЕЛЬНЫЙ ОТДЫХ",16)
			heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			_wrap(card,"1 игровой час. Восстановление ХП за кости здоровья." if kind=="short" else "8 игровых часов. Снова доступны ХП, кости и ресурсы.",14)
			_button(card,"Запросить отдых",_dispatch.bind("request",{"kind":kind}),int(e["hp"])<=0 or (kind=="long" and Rest.clock(state)<int(e.get("long_ready_at",0))))
	if phase=="requested":
		_button(body,"Отменить запрос",_dispatch.bind("cancel",{}))
	if phase in ["resting","interrupted"]:
		var block:=UI.column(UI.panel(body),5)
		_progress(block,r)
		if phase=="resting":
			if r.get("kind")=="long": _button(block,"Закончить дежурство" if r.get("watch",false) else "Встать на дежурство",_dispatch.bind("watch",{"value":not r.get("watch",false)}),not r.get("watch",false) and int(r.get("watch_minutes",0))>=120)
			_button(block,"Прервать отдых",_dispatch.bind("cancel",{}))
		else:
			_wrap(block,"Мастер может продолжить отдых. Каждый перерыв добавляет час.",14)
			_button(block,"Отказаться от продолжения",_dispatch.bind("abandon",{}))
	if r.get("heal_ready",false):
		var healing:=UI.column(UI.panel(body,Color("#242b20"),Color("#7e9460"),8),5)
		UI.label(healing,"ВОССТАНОВЛЕНИЕ ЗДОРОВЬЯ",16,Color("#b2cc91"))
		roll_button=_button(healing,"Бросить D%d"%Rest.SIDES.get(e.get("class",""),8),_dispatch.bind("die",{}),Rest.remaining_dice(e)<=0 or int(e["hp"])>=int(e["max_hp"]) or die.rolling)
		if Magic.is_wizard(e) and not Rest.resources(e)["arcane_used"]:
			_arcane_panel(healing,e)
		if phase=="complete": _button(healing,"Закончить восстановление",_dispatch.bind("abandon",{}))
	if e.get("class","")=="warrior": _wrap(body,"Второе дыхание: %d / %d"%[Rest.wind_left(e),Rest.wind_max(e)])
	if e.get("class","")=="cleric" and Rest.channel_max(e)>0: _wrap(body,"Божественный канал: %d / %d"%[Rest.channel_left(e),Rest.channel_max(e)])
	if e.get("class","")=="paladin" and int(e.get("level",1))>=2: _wrap(body,"Священный удар: "+("потрачен" if Rest.resources(e)["smite_spent"] else "доступен"))
	if Magic.is_wizard(e): _wrap(body,"Ячейки: "+Magic.slot_text(e))
	if table.offline and table.preview_rest_demo:
		var preview:=UI.column(UI.panel(body),4)
		_wrap(preview,"Предпросмотр • здесь ты также управляешь временем мастера.",12)
		_time_controls(preview)
		if phase=="interrupted": _button(preview,"Продолжить (мастер)",_dispatch.bind("resume",{}))
	var roll: Dictionary=r.get("roll",{})
	if not roll.is_empty():
		var roll_key:=str(r.get("roll_id",0))+str(roll)+str(e.get("hp"))
		if shown_roll!=roll_key:
			shown_roll=roll_key
			die.show()
			die.begin(int(roll["sides"]),[roll["face"]])
			if is_instance_valid(roll_button): roll_button.disabled=true
		_wrap(body,str(r.get("result","")),14)
	else:
		shown_roll=""
		die.hide()

func _arcane_panel(parent: Node,e: Dictionary) -> void:
	var level:=Magic.level(e)
	var cap:=ceili(level/2.0)
	var row:=UI.row(parent)
	var available:=0
	arcane_spins.clear()
	for i in range(mini(5,Magic.state(e)["slots"].size())):
		var missing:=int(Magic.SLOTS[level-1][i])-int(Magic.state(e)["slots"][i])
		if missing<=0 or i+1>cap: continue
		available+=missing
		var col:=UI.column(row,3)
		UI.label(col,"Круг %d"%(i+1),12)
		var spin:=SpinBox.new()
		spin.min_value=0
		spin.max_value=mini(missing,floori(float(cap)/(i+1)))
		spin.step=1
		col.add_child(spin)
		arcane_spins[i+1]=spin
	if available>0:
		_wrap(parent,"Магическое восстановление: суммарно до %d кругов, один раз до длительного отдыха."%cap,13)
		_button(parent,"Восстановить выбранные ячейки",_request_arcane)

func _request_arcane() -> void:
	var selected: Array=[]
	for tier in arcane_spins:
		for i in range(int(arcane_spins[tier].value)): selected.append(tier)
	_dispatch("arcane",{"slots":selected})

func _dispatch(op: String,args: Dictionary) -> void:
	if pending: return
	var result: Dictionary=table.rest_action(op,args)
	pending=result.get("pending",false)
	_response(bool(result.get("ok",false)),str(result.get("message","Действие недоступно.")),pending)

func _response(ok: bool,detail: String,waiting: bool=false) -> void:
	pending=waiting
	message.text=detail
	message.add_theme_color_override("font_color",UI.MUTED if ok else Color("#dc947e"))
	if not waiting:
		signature=""
		refresh(table.state)
