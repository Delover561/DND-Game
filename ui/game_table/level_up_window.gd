extends AcceptDialog
const UI = preload("res://ui/components/inventory_skin.gd")
const Advance = preload("res://core/characters/level_advancement.gd")
const Progress = preload("res://core/characters/character_progress.gd")
const Magic = preload("res://core/characters/spellcasting.gd")
const Dice = preload("res://ui/character_sheet/polyhedral_stage.gd")
const Hero = preload("res://core/network/lobby_character.gd")
var submit: Callable
var hero: Dictionary={}
var dice: Control
var summary: Label
var message: Label
var roll_button: Button
var average_button: Button
var finish_button: Button
var path: OptionButton
var spins: Dictionary={}
var spells: Dictionary={}
var options: Dictionary={}
var waiting:=false
var shown_roll:=0

func setup(e: Dictionary,callback: Callable,base: Theme) -> void:
	hero=e.duplicate(true)
	submit=callback
	title="Повышение уровня"
	theme=UI.popup_theme(base)
	ok_button_text="Закрыть"
	var root:=UI.column(self,7)
	var header:=UI.column(UI.panel(root,Color("#30271b"),UI.LIGHT),4)
	UI.label(header,str(e["name"])+"  •  "+str(Hero.CLASSES.get(e["class"],"Герой")),17,UI.MUTED)
	var level:=int(e["level"])+1
	var title_label:=UI.label(header,"УРОВЕНЬ  %d  →  %d"%[level-1,level],27)
	title_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	UI.label(header,"%d XP  /  %d   •   Бонус мастерства +%d"%[int(e["xp"]),Progress.threshold(level),2+floori(float(level-1)/4.0)],14)
	var sc:=ScrollContainer.new()
	sc.custom_minimum_size=Vector2(560,330)
	sc.size_flags_vertical=Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(sc)
	var body:=UI.column(sc,8)
	var vitality:=UI.column(UI.panel(body),5)
	var sides:=int(Advance.DICE[e["class"]])
	UI.label(vitality,"Кость здоровья   D%d"%sides,18)
	dice=Dice.new()
	vitality.add_child(dice)
	dice.custom_minimum_size=Vector2(200,145)
	dice.finished.connect(func(): _update_controls())
	summary=UI.label(vitality,"",16)
	var buttons:=UI.row(vitality)
	roll_button=_button(buttons,"Бросить D%d"%sides,func(): _send("roll",{}))
	average_button=_button(buttons,"Взять среднее (%d)"%(floori(sides/2.0)+1),func(): _send("average",{}))
	if level==2:
		var feature:=UI.column(UI.panel(body))
		UI.label(feature,"Новая возможность",17)
		_wrap(feature,Advance.FEATURES[e["class"]]+(" — адаптация для карточного боя." if e["class"]!="mage" else "."),14)
	if Advance.path_needed(e):
		var section:=UI.column(UI.panel(body))
		UI.label(section,"Специализация",18)
		_wrap(section,"Выбор постоянный. В текущей версии специализация открывает особую карту, а не полный набор правил подкласса.",13)
		path=OptionButton.new()
		path.add_item("Выберите подкласс")
		for item in Advance.PATHS[e["class"]]: path.add_item(item)
		var effect:=UI.label(section,"",14,UI.LIGHT)
		path.item_selected.connect(func(i):
			effect.text="" if i==0 else ("Карта специализации: усиленная атака 2d8 + модификатор." if path.get_item_text(i) in ["Чемпион","Воплощение","Убийца","Домен света","Охотник","Клятва мести"] else "Карта специализации: дополнительная защитная стойка (+2 КД).")
			_update_controls()
		)
		section.add_child(path)
	var points:=Advance.attr_limit(e)
	if points>0:
		var section:=UI.column(UI.panel(body))
		UI.label(section,"Улучшение характеристик  •  %d очка"%points,17)
		_wrap(section,"+2 к одной или +1 к двум. Максимум 20.",13)
		for key in Advance.ATTRS:
			var row:=UI.row(section)
			var score:=int(e.get("attributes",{}).get(key,10))
			var label:=UI.label(row,"%s  ·  %d"%[Advance.ATTRS[key],score],14)
			label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			var spin:=SpinBox.new()
			spin.min_value=0; spin.max_value=mini(points,maxi(0,20-score)); spin.step=1
			row.add_child(spin)
			spins[key]=spin
			spin.value_changed.connect(func(_v): _update_controls())
	options=Advance.spell_options(e)
	if int(options["pn"])+int(options["cn"])>0:
		var section:=UI.column(UI.panel(body))
		UI.label(section,"Расширение гримуара",18)
		_wrap(section,"Ранее выбранные заклинания остаются. Добавьте новые: %d закл. и %d заговоров."%[options["pn"],options["cn"]],14)
		for kind in ["c","p"]:
			if int(options[kind+"n"])==0: continue
			UI.label(section,"Заговоры" if kind=="c" else "Заклинания",15)
			for id in options[kind]:
				var cb:=CheckBox.new()
				cb.text=str(Magic.SPELLS[id]["name"])
				cb.tooltip_text=str(Magic.SPELLS[id]["description"])
				section.add_child(cb)
				spells[id]=cb
				cb.toggled.connect(func(_v): _update_controls())
	message=_wrap(root,"",13)
	finish_button=_button(root,"Подтвердить повышение",_confirm_level)
	finish_button.custom_minimum_size.y=42
	confirmed.connect(queue_free)
	canceled.connect(queue_free)
	refresh(e)

func _wrap(parent: Node,value: String,size_value: int) -> Label:
	var l:=UI.label(parent,value,size_value,UI.MUTED)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	return l

func _button(parent: Node,title_value: String,cb: Callable) -> Button:
	var b:=Button.new()
	b.text=title_value
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(b)
	b.pressed.connect(cb)
	return b

func refresh(e: Dictionary) -> void:
	if e.is_empty(): return
	if int(e.get("level",1))!=int(hero.get("level",1)):
		hide()
		queue_free()
		return
	hero=e.duplicate(true)
	var value:=int(e.get("advance",{}).get("roll",0))
	if value>0 and value!=shown_roll:
		shown_roll=value
		dice.begin(int(Advance.DICE[e["class"]]),[value])
		waiting=false
	_update_controls()

func response(ok: bool,detail: String) -> void:
	waiting=false
	_update_controls()
	if not ok: message.text=detail

func _choices() -> Dictionary:
	var a: Dictionary={}
	for key in spins:
		var n:=int(spins[key].value)
		if n>0: a[key]=n
	var p: Array=[]
	var c: Array=[]
	for id in spells:
		if spells[id].button_pressed:
			if int(Magic.SPELLS[id]["level"])==0: c.append(id)
			else: p.append(id)
	return {"level":int(hero["level"])+1,"path":path.get_item_text(path.selected) if path!=null and path.selected>0 else "","attrs":a,"p":p,"c":c}

func _update_controls() -> void:
	if not is_instance_valid(finish_button): return
	var roll:=int(hero.get("advance",{}).get("roll",0))
	var rolling: bool=dice.rolling
	var con:=Progress.modifier(int(hero.get("attributes",{}).get("constitution",10)))
	summary.text="Выберите способ получения здоровья." if roll==0 else ("Кость судьбы вращается…" if rolling else "%d %+d  =  +%d к максимуму ХП"%[roll,con,maxi(1,roll+con)])
	roll_button.disabled=waiting or roll>0
	average_button.disabled=waiting or roll>0
	var choice:=_choices()
	if roll>0 and not rolling:
		var old_con:=int(hero.get("attributes",{}).get("constitution",10))
		var retro: int=(Progress.modifier(old_con+int(choice["attrs"].get("constitution",0)))-con)*(int(hero["level"])+1)
		if retro>0: summary.text+="  ·  +%d ХП от ТЕЛ"%retro
	var used:=0
	for n in choice["attrs"].values(): used+=int(n)
	for id in spells:
		var cb: CheckBox=spells[id]
		var kind: String="c" if int(Magic.SPELLS[id]["level"])==0 else "p"
		cb.disabled=waiting or (not cb.button_pressed and choice[kind].size()>=int(options[kind+"n"]))
	for key in spins:
		var spin: SpinBox=spins[key]
		var base_score:=int(hero.get("attributes",{}).get(key,10))
		spin.set_block_signals(true)
		spin.max_value=mini(maxi(0,20-base_score),maxi(0,Advance.attr_limit(hero)-used+int(spin.value)))
		spin.set_block_signals(false)
	var valid: bool=used==Advance.attr_limit(hero) and (path==null or path.selected>0) and choice["p"].size()==int(options["pn"]) and choice["c"].size()==int(options["cn"])
	finish_button.disabled=waiting or rolling or roll==0 or not valid
	if waiting: message.text="Ожидание подтверждения сервера…"
	elif not valid: message.text="Завершите выбор улучшений перед подтверждением."
	else: message.text="Решение сохраняется после подтверждения."

func _send(op: String,args: Dictionary) -> void:
	if waiting: return
	waiting=true
	_update_controls()
	if not submit.call(op,args):
		waiting=false
		_update_controls()
		message.text="Действие недоступно."

func _confirm_level() -> void:
	_send("confirm",_choices())
