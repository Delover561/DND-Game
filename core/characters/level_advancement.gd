extends RefCounted
## Server-authoritative advancement for the six single classes.
const Progress = preload("res://core/characters/character_progress.gd")
const Magic = preload("res://core/characters/spellcasting.gd")
const DICE := {"warrior":10,"mage":6,"rogue":8,"cleric":8,"ranger":10,"paladin":10}
const ATTRS := {"strength":"Сила","dexterity":"Ловкость","constitution":"Телосложение","intelligence":"Интеллект","wisdom":"Мудрость","charisma":"Харизма"}
const PATHS := {"warrior":["Чемпион","Мастер боевых манёвров"],"mage":["Воплощение","Ограждение"],"rogue":["Вор","Убийца"],"cleric":["Домен жизни","Домен света"],"ranger":["Охотник","Повелитель зверей"],"paladin":["Клятва преданности","Клятва мести"]}
const FEATURES := {"warrior":"Боевой манёвр","mage":"Расширение гримуара и ячеек","rogue":"Хитрый манёвр","cleric":"Божественная искра","ranger":"Прицельный выстрел","paladin":"Защитная стойка"}

static func eligible(e: Dictionary) -> bool:
	return not e.is_empty() and int(e.get("level",1))<Progress.level_for(int(e.get("xp",0)))

static func asi(cls: String,n: int) -> bool:
	return n in [4,8,12,16] or (cls=="warrior" and n in [6,14]) or (cls=="rogue" and n==10)

static func path_needed(e: Dictionary) -> bool:
	return int(e.get("level",1))+1>=3 and str(e.get("advance",{}).get("subclass","")).is_empty()

static func attr_limit(e: Dictionary) -> int:
	if not asi(str(e.get("class","")),int(e.get("level",1))+1): return 0
	var room:=0
	for key in ATTRS: room+=maxi(0,20-int(e.get("attributes",{}).get(key,10)))
	return mini(2,room)

static func spell_options(e: Dictionary) -> Dictionary:
	var next:=e.duplicate(true)
	next["level"]=int(e.get("level",1))+1
	var m:=Magic.state(e)
	var p: Array=[]
	var c: Array=[]
	if Magic.is_wizard(e) and m.get("sealed",false):
		for id in Magic.book(next):
			if not m["prepared"].has(id): p.append(id)
		for id in Magic.SPELLS:
			if Magic.SPELLS[id]["level"]==0 and not m["cantrips"].has(id): c.append(id)
		return {"p":p,"c":c,"pn":mini(p.size(),maxi(0,Magic.PREPARED[int(next["level"])-1]-m["prepared"].size())),"cn":mini(c.size(),maxi(0,Magic.cantrip_limit(next)-m["cantrips"].size()))}
	return {"p":p,"c":c,"pn":0,"cn":0}

static func _selection(raw: Variant,options: Array,count: int) -> bool:
	if not raw is Array or raw.size()!=count: return false
	var seen: Array=[]
	for id in raw:
		if not id is String or not options.has(id) or seen.has(id): return false
		seen.append(id)
	return true

static func apply(e: Dictionary,op: String,args: Dictionary) -> bool:
	if not eligible(e): return false
	var cls:=str(e.get("class",""))
	if not DICE.has(cls): return false
	var level:=int(e.get("level",1))
	var a: Dictionary=e.get("advance",Progress.advance({},level))
	var sides:=int(DICE[cls])
	if op in ["roll","average"]:
		if int(a.get("roll",0))!=0: return false
		a["roll"]=randi_range(1,sides) if op=="roll" else floori(sides/2.0)+1
		e["advance"]=a
		return true
	if op!="confirm" or typeof(args.get("level"))!=TYPE_INT or int(args.get("level",0))!=level+1: return false
	var roll:=int(a.get("roll",0))
	if roll<1 or roll>sides: return false
	var path: Variant=args.get("path","")
	if not path is String: return false
	if path_needed(e):
		if not PATHS[cls].has(path): return false
	elif not path.is_empty(): return false
	var changes: Variant=args.get("attrs",{})
	if not changes is Dictionary or changes.size()>6: return false
	var total:=0
	var attrs: Dictionary=e.get("attributes",{}).duplicate(true)
	for key in changes:
		if not ATTRS.has(key) or typeof(changes[key])!=TYPE_INT or int(changes[key])<1 or int(changes[key])>2 or int(attrs.get(key,10))+int(changes[key])>20: return false
		total+=int(changes[key])
	if total!=attr_limit(e): return false
	var choices:=spell_options(e)
	if not _selection(args.get("p",[]),choices["p"],choices["pn"]) or not _selection(args.get("c",[]),choices["c"],choices["cn"]): return false
	var con:=Progress.modifier(int(attrs.get("constitution",10)))
	for key in changes:
		attrs[key]=int(attrs.get(key,10))+int(changes[key])
		a["bonuses"][key]=int(a["bonuses"].get(key,0))+int(changes[key])
	var hp_gain:=maxi(1,roll+con)+(Progress.modifier(int(attrs.get("constitution",10)))-con)*(level+1)
	a["hp_bonus"]+=hp_gain
	a["level"]=level+1
	a["roll"]=0
	if not path.is_empty(): a["subclass"]=path
	e["advance"]=a
	e["attributes"]=attrs
	e["dex_mod"]=Progress.modifier(int(attrs.get("dexterity",10)))
	e["int_mod"]=Progress.modifier(int(attrs.get("intelligence",10)))
	e["max_hp"]+=hp_gain
	if int(e["hp"])>0: e["hp"]+=hp_gain
	e["level"]=level+1
	if Magic.is_wizard(e):
		var old:=Magic.state(e)
		var slots: Array=Magic.SLOTS[level].duplicate()
		for i in range(mini(Magic.SLOTS[level-1].size(),old["slots"].size())):
			slots[i]=maxi(0,int(slots[i])-maxi(0,int(Magic.SLOTS[level-1][i])-int(old["slots"][i])))
		if old.get("sealed",false):
			old["prepared"].append_array(args.get("p",[]))
			old["cantrips"].append_array(args.get("c",[]))
			old["slots"]=slots
			e["magic"]=old
		else:
			e["magic"]=Magic.fresh(e)
			e["magic"]["slots"]=slots
	return true
