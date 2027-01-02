extends RefCounted
## Wizard spell resources are part of the server's session hero, never of the encounter.
const SLOTS := [[2],[3],[4,2],[4,3],[4,3,2],[4,3,3],[4,3,3,1],[4,3,3,2],[4,3,3,3,1],[4,3,3,3,2],[4,3,3,3,2,1],[4,3,3,3,2,1],[4,3,3,3,2,1,1],[4,3,3,3,2,1,1],[4,3,3,3,2,1,1,1],[4,3,3,3,2,1,1,1],[4,3,3,3,2,1,1,1,1],[4,3,3,3,3,1,1,1,1],[4,3,3,3,3,2,1,1,1],[4,3,3,3,3,2,2,1,1]]
const PREPARED := [4,5,6,7,9,10,11,12,14,15,16,16,17,18,19,21,22,23,24,25]
# Compact original Russian summaries. Arena-targeted subset, not the complete spellbook.
const SPELLS := {
	"fire":{"name":"Огненный снаряд","level":0,"kind":"attack","dice":10,"count":1,"description":"Огонь: атака заклинанием, урон растёт с уровнем."},
	"frost":{"name":"Луч холода","level":0,"kind":"attack","dice":8,"count":1,"description":"Холод: атака заклинанием. Скорость цели −10 фт. до вашего следующего хода."},
	"chill":{"name":"Леденящее касание","level":0,"kind":"attack","dice":10,"count":1,"description":"Некротический урон; цель не может лечиться до конца вашего следующего хода."},
	"shock":{"name":"Электрошок","level":0,"kind":"attack","dice":8,"count":1,"description":"Электрический урон; цель не совершает провоцированные атаки до своего следующего хода."},
	"acid":{"name":"Брызги кислоты","level":0,"kind":"save","dice":6,"count":1,"save":"dexterity","description":"Кислотный урон, спасбросок ЛОВ. Пока одна цель арены."},
	"missiles":{"name":"Магические стрелы","level":1,"kind":"force","dice":4,"count":3,"description":"3 стрелы по 1d4+1, автоматически попадают в выбранную цель."},
	"sickness":{"name":"Луч болезни","level":1,"kind":"attack","dice":8,"count":2,"description":"2d8 яда. При попадании цель отравлена до конца вашего следующего хода."},
	"false_life":{"name":"Ложная жизнь","level":1,"kind":"temp_hp","dice":4,"count":2,"description":"2d4+4 временных ХП. Не складываются с другими временными ХП."},
	"orb":{"name":"Хроматическая сфера","level":1,"kind":"attack","dice":8,"count":3,"description":"3d8 стихийного урона. В этой версии — одна цель."},
	"burning":{"name":"Огненные ладони","level":1,"kind":"save","dice":6,"count":3,"save":"dexterity","description":"3d6 огня, спасбросок ЛОВ — половина. Пока одна цель арены."},
	"thunder":{"name":"Громовая волна","level":1,"kind":"save","dice":8,"count":2,"save":"constitution","description":"2d8 грома, спасбросок ТЕЛ — половина. Пока без отталкивания, одна цель."},
	"scorch":{"name":"Палящий луч","level":2,"kind":"rays","dice":6,"count":2,"description":"3 луча по 2d6, отдельная атака каждого, в одну цель."},
	"blind":{"name":"Слепота","level":2,"kind":"blind","dice":0,"count":0,"save":"constitution","description":"Спасбросок ТЕЛ. При провале — слепота, повторный спасбросок в конце хода цели."},
	"fireball":{"name":"Огненный шар","level":3,"kind":"save","dice":6,"count":8,"save":"dexterity","description":"8d6 огня, спасбросок ЛОВ — половина. Пока одна цель арены."}
}
const CONDITIONS := {
	"guard":{"name":"Оборона","icon":"◇","color":"#dfc183","description":"В текущей боевой системе +2 КД до начала следующего хода."},
	"poison":{"name":"Отравление","icon":"☠","color":"#9ac66f","description":"Помеха на броски атак и проверки характеристик."},
	"blind":{"name":"Слепота","icon":"◉","color":"#b9a2d8","description":"Атаки с помехой; атаки по существу с преимуществом. Проверки, требующие зрения, провалены."},
	"frost":{"name":"Охлаждение","icon":"❄","color":"#92e2ee","description":"Скорость −10 футов до начала следующего хода заклинателя."},
	"chill":{"name":"Запрет исцеления","icon":"✚","color":"#e59099","description":"Нельзя восстанавливать ХП до конца следующего хода заклинателя."},
	"shock":{"name":"Электрошок","icon":"ϟ","color":"#edd58c","description":"Нет провоцированных атак до начала следующего хода цели."}
}
static func is_wizard(e: Dictionary) -> bool:
	return e.get("player",false) and e.get("class")=="mage"

static func level(e: Dictionary) -> int:
	return clampi(int(e.get("level",1)),1,20)

static func cantrip_limit(e: Dictionary) -> int:
	return 5 if level(e)>=10 else (4 if level(e)>=4 else 3)

static func book(e: Dictionary) -> Array:
	var result: Array = []
	for id in SPELLS:
		var tier: int = SPELLS[id]["level"]
		if tier>0 and tier<=SLOTS[level(e)-1].size(): result.append(id)
	return result

static func fresh(e: Dictionary) -> Dictionary:
	return {"slots":SLOTS[level(e)-1].duplicate(),"prepared":book(e).slice(0,PREPARED[level(e)-1]),"cantrips":["fire","frost","chill","shock","acid"].slice(0,cantrip_limit(e)),"editable":true,"initial":true,"sealed":false}

static func state(e: Dictionary) -> Dictionary:
	return e.get("magic",fresh(e))

static func ensure(e: Dictionary) -> void:
	if is_wizard(e) and not e.has("magic"): e["magic"]=fresh(e)

static func prepare(e: Dictionary,prepared: Array,cantrips: Array) -> bool:
	if not is_wizard(e): return false
	ensure(e)
	var m: Dictionary=e["magic"]
	if m.get("sealed",false) or prepared.size()>PREPARED[level(e)-1] or cantrips.size()>cantrip_limit(e): return false
	if prepared.size()!=mini(PREPARED[level(e)-1],book(e).size()) or cantrips.size()!=cantrip_limit(e): return false
	var seen: Array = []
	for id in prepared+cantrips:
		if not id is String or seen.has(id) or not SPELLS.has(id): return false
		if id in prepared and not book(e).has(id): return false
		if id in cantrips and SPELLS[id]["level"]!=0: return false
		seen.append(id)
	m["prepared"]=prepared.duplicate()
	m["cantrips"]=cantrips.duplicate()
	m["sealed"]=true
	m["editable"]=false
	m["initial"]=false
	return true

static func rest(e: Dictionary) -> void:
	if not is_wizard(e): return
	ensure(e)
	e["magic"]["slots"]=SLOTS[level(e)-1].duplicate()
	e["magic"]["editable"]=not e["magic"].get("sealed",false)
	e["temp_hp"]=0

static func available(e: Dictionary) -> Array:
	var m := state(e)
	var result: Array = []
	if not m.get("sealed",false): return result
	for id in m["cantrips"]+m["prepared"]:
		if not SPELLS.has(id): continue
		var d: Dictionary=SPELLS[id]
		var tier: int=d["level"]
		var slots: Array=m["slots"]
		if tier==0:
			result.append(card(e,id,0))
		else:
			for i in range(tier-1,slots.size()):
				if int(slots[i])>0:
					result.append(card(e,id,i+1))
					break
	return result

static func card(e: Dictionary,id: String,tier: int) -> Dictionary:
	var d: Dictionary=SPELLS[id].duplicate()
	var base: int=d["level"]
	var mod := int(e.get("int_mod",0))+2+floori(float(level(e)-1)/4.0)
	var count: int=d["count"]
	if base==0: count=1+int(level(e)>=5)+int(level(e)>=11)+int(level(e)>=17)
	elif id!="blind" and id!="scorch" and id!="false_life": count+=tier-base
	d.merge({"id":id if tier==0 else "%s:%d"%[id,tier],"spell":id,"tier":tier,"slot":"action","once":false,"amount":count,"hit":mod,"dc":8+mod,"count":count},true)
	if id=="false_life": d["fixed"]=4+5*(tier-1)
	if id=="scorch": d["rays"]=3+tier-2
	if d["dice"]>0:
		var formula := "%dd%d"%[count,d["dice"]]
		if id=="missiles": formula="%d × (1d4+1)"%count
		if id=="scorch": formula="%d × 2d6"%d["rays"]
		if id=="false_life": formula="2d4+%d"%d["fixed"]
		d["formula"]=formula
	return d

static func spend(e: Dictionary,tier: int) -> void:
	ensure(e)
	e["magic"]["editable"]=false
	e["magic"]["initial"]=false
	if tier>0: e["magic"]["slots"][tier-1]-=1

static func roll(count: int,sides: int) -> int:
	var total := 0
	for i in range(count): total+=randi_range(1,sides)
	return total

static func slot_text(e: Dictionary) -> String:
	var m := state(e)
	var texts: Array[String]=[]
	for i in range(m["slots"].size()):
		texts.append("%d: %d/%d"%[i+1,m["slots"][i],SLOTS[level(e)-1][i]])
	return "  ·  ".join(texts)


# Host-local permanent record keyed by the validated character ID.
const CHOICE_DIR := "user://wizard_choices"
static func valid_character_id(id: String) -> bool:
	if id.length()!=32: return false
	for c in id:
		if not "0123456789abcdef".contains(c): return false
	return true

static func save_choice(e: Dictionary,id: String,extend: bool=false) -> Error:
	if not valid_character_id(id) or not state(e).get("sealed",false): return ERR_INVALID_DATA
	var err:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CHOICE_DIR))
	if err!=OK and err!=ERR_ALREADY_EXISTS: return err
	var path:=CHOICE_DIR.path_join(id+".cfg")
	if FileAccess.file_exists(path):
		if not extend: return ERR_ALREADY_EXISTS
		var previous:=ConfigFile.new()
		if previous.load(path)!=OK: return ERR_FILE_CORRUPT
		for field in ["prepared","cantrips"]:
			var prior: Variant=previous.get_value("magic",field,[])
			if not prior is Array: return ERR_FILE_CORRUPT
			for key in prior:
				if not state(e)[field].has(key): return ERR_INVALID_DATA
	var cfg:=ConfigFile.new()
	cfg.set_value("magic","prepared",state(e)["prepared"])
	cfg.set_value("magic","cantrips",state(e)["cantrips"])
	err=cfg.save(path+".tmp")
	if err!=OK: return err
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))

static func restore_choice(e: Dictionary,id: String) -> void:
	if not is_wizard(e) or not valid_character_id(id): return
	var path:=CHOICE_DIR.path_join(id+".cfg")
	if not FileAccess.file_exists(path): return
	var cfg:=ConfigFile.new()
	if cfg.load(path)!=OK: return
	var p: Variant=cfg.get_value("magic","prepared",[])
	var c: Variant=cfg.get_value("magic","cantrips",[])
	if not p is Array or not c is Array: return
	ensure(e)
	var m: Dictionary=e["magic"]
	# Keep the original specialization even if the hero has gained levels.
	m["prepared"]=p.filter(func(key):return key is String and book(e).has(key))
	m["cantrips"]=c.filter(func(key):return key is String and SPELLS.has(key) and SPELLS[key]["level"]==0)
	m["sealed"]=true
	m["editable"]=false
	m["initial"]=false
