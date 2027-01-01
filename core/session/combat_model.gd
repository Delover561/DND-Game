extends RefCounted
## Server-authoritative encounter. No client-supplied damage, dice or action flags.
const World = preload("res://core/session/world_model.gd")
const RADIUS := 6
const MAX_ENEMIES := 24

static func active(world: Dictionary) -> bool:
	return bool(world.get("combat",{}).get("active",false))

static func current(world: Dictionary) -> String:
	var c: Dictionary = world.get("combat",{})
	var order: Array = c.get("order",[])
	var index := int(c.get("index",0))
	return str(order[index]) if active(world) and index >= 0 and index < order.size() else ""

static func hero_id(actor: int) -> String:
	return "hero_%d" % actor

static func valid_fighter(e: Dictionary) -> bool:
	return e.get("kind") == "creature" and int(e.get("hp",0)) > 0

static func nearby(a: Dictionary,b: Dictionary) -> bool:
	# Grid radius: shortest Chebyshev distance between occupied cells.
	var ra := World.occupied_rect(a)
	var rb := World.occupied_rect(b)
	var dx := maxi(0,maxi(ra.position.x-rb.end.x+1,rb.position.x-ra.end.x+1))
	var dy := maxi(0,maxi(ra.position.y-rb.end.y+1,rb.position.y-ra.end.y+1))
	return maxi(dx,dy) <= RADIUS

static func _add(world: Dictionary,c: Dictionary,id: String,side: String,status: String) -> void:
	var e: Dictionary = world["entities"][id]
	var initiative := randi_range(1,20)+int(e.get("dex_mod",0))
	c["fighters"][id] = {"side":side,"status":status,"initiative":initiative,"action":false,"bonus":false,"guard":false,"spent":{}}
	if status == "active":
		c["order"].append(id)

static func start(world: Dictionary,actor: int,enemy: String,hero: String = "") -> bool:
	if active(world):
		return false
	if actor != 1:
		hero = hero_id(actor)
	var entities: Dictionary = world["entities"]
	var h: Dictionary = entities.get(hero,{})
	var e: Dictionary = entities.get(enemy,{})
	if not valid_fighter(h) or not h.get("player",false) or not valid_fighter(e) or e.get("player",false):
		return false
	if actor != 1 and (int(h.get("owner",0)) != actor or e.get("hidden",false) or World.obscured(world,e["cell"],actor) or World.obscured(world,h["cell"],actor) or not nearby(h,e)):
		return false
	var c := {"active":true,"id":Crypto.new().generate_random_bytes(12).hex_encode(),"rev":0,"round":1,"index":0,"order":[],"fighters":{},"initiator":hero if actor != 1 else enemy,"anchor":enemy,"message":""}
	for id in entities:
		var candidate: Dictionary = entities[id]
		if candidate.get("player",false) and valid_fighter(candidate):
			var status := "active" if id == hero or nearby(h,candidate) else "observer"
			_add(world,c,id,"party",status)
	e["hidden"] = false
	_add(world,c,enemy,"enemy","active")
	c["order"].sort_custom(func(a,b):
		var ia: int = c["fighters"][a]["initiative"]
		var ib: int = c["fighters"][b]["initiative"]
		return str(a) < str(b) if ia == ib else ia > ib)
	world["combat"] = c
	_log(world,"Начался бой! Инициатива определена.")
	return true

static func _log(world: Dictionary,message: String) -> void:
	world["combat"]["message"] = message
	world["combat"]["rev"] += 1
	World.append_log(world,message)

static func _is_active(c: Dictionary,id: String) -> bool:
	return c["fighters"].get(id,{}).get("status") == "active"

static func _finish(world: Dictionary,message: String) -> void:
	_log(world,message)
	world["combat"]["active"] = false

static func _check_end(world: Dictionary) -> bool:
	var c: Dictionary = world["combat"]
	var party := false
	var enemies := false
	for f in c["fighters"].values():
		if f["status"] == "active":
			if f["side"] == "party": party = true
			else: enemies = true
	if not party or not enemies:
		_finish(world,"Бой завершён: " + ("победа отряда!" if party else "отряд больше не сражается."))
		return true
	return false

static func _advance(world: Dictionary) -> void:
	if _check_end(world):
		return
	var c: Dictionary = world["combat"]
	for i in range(c["order"].size()):
		c["index"] += 1
		if c["index"] >= c["order"].size():
			c["index"] = 0
			c["round"] += 1
		var id := current(world)
		if _is_active(c,id):
			var f: Dictionary = c["fighters"][id]
			f["action"] = false
			f["bonus"] = false
			f["guard"] = false
			_log(world,"Ход: "+str(world["entities"][id]["name"]))
			return

static func controls(world: Dictionary,actor: int,id: String) -> bool:
	var f: Dictionary = world.get("combat",{}).get("fighters",{}).get(id,{})
	var e: Dictionary = world["entities"].get(id,{})
	return not f.is_empty() and (f["side"] == "enemy" if actor == 1 else f["side"] == "party" and int(e.get("owner",0)) == actor)

static func _card(id: String,title: String,slot: String,kind: String,amount: int,hit: int = 0,once: bool = false) -> Dictionary:
	return {"id":id,"name":title,"slot":slot,"kind":kind,"amount":amount,"hit":hit,"once":once}

static func cards(e: Dictionary) -> Array:
	var asset := str(e.get("asset",""))
	var cls := str(e.get("class",asset))
	var result: Array = []
	if e.get("player",false):
		match cls:
			"mage":
				result = [_card("staff","Удар посохом","action","attack",4,3),_card("fire","Огненный снаряд","action","attack",6,5),_card("missiles","Магические стрелы","action","force",9,0,true)]
			"cleric":
				result = [_card("mace","Удар булавой","action","attack",6,4),_card("light","Священный свет","action","attack",6,5),_card("heal","Исцеляющее слово","bonus","heal",6,0,true)]
			"rogue":
				result = [_card("dagger","Удар кинжалом","action","attack",6,5),_card("offhand","Удар второй рукой","bonus","attack",3,5)]
			"ranger":
				result = [_card("bow","Выстрел из лука","action","attack",7,5),_card("mark","Быстрый выстрел","bonus","attack",3,4,true)]
			"paladin":
				result = [_card("sword","Удар мечом","action","attack",8,5),_card("smite","Священный удар","action","attack",12,5,true),_card("heal","Исцеление","action","heal",7,0,true)]
			_:
				result = [_card("sword","Удар мечом","action","attack",8,5),_card("second_wind","Второе дыхание","bonus","self_heal",5,0,true)]
	else:
		var dmg := clampi(roundi(float(e.get("max_hp",10))*0.16)+3,4,24)
		var title := "Удар"
		match asset:
			"goblin": title = "Разрез"; dmg = 5
			"wolf": title = "Укус"; dmg = 7
			"orc": title = "Удар топором"; dmg = 9
			"skeleton": title = "Удар клинком"; dmg = 6
			"boss_dragon": title = "Дыхание дракона"; dmg = 24
		result = [_card("strike",title,"action","attack",dmg,clampi(3+dmg/5,3,10)),_card("evade","Проворный манёвр","bonus","guard",2,0,true)]
	result.append(_card("defend","Оборона","action","guard",2))
	return result

# Current rules already give some spells one use per encounter. Mana is a
# faithful point representation of those limited spell uses, not another cost.
# Free cantrips and non-magical once-per-fight abilities consume no mana.
static func magic_cost(card: Dictionary) -> int:
	if not card.get("once",false): return 0
	return int({"missiles":3,"heal":2,"smite":3}.get(card.get("id",""),0))

static func mana(e: Dictionary,fighter: Dictionary) -> Vector2i:
	var total := 0
	var used := 0
	var spent: Dictionary = fighter.get("spent",{})
	for card in cards(e):
		var cost := magic_cost(card)
		total += cost
		if spent.has(card["id"]): used += cost
	return Vector2i(maxi(0,total-used),total)

static func use_card(world: Dictionary,actor: int,card_id: String,target: String) -> bool:
	var id := current(world)
	if id.is_empty() or not controls(world,actor,id):
		return false
	var c: Dictionary = world["combat"]
	var f: Dictionary = c["fighters"][id]
	var e: Dictionary = world["entities"][id]
	var card: Dictionary = {}
	for candidate in cards(e):
		if candidate["id"] == card_id:
			card = candidate
			break
	if card.is_empty() or f[card["slot"]] or (card["once"] and f["spent"].has(card_id)):
		return false
	var kind: String = card["kind"]
	if kind in ["guard","self_heal"]:
		target = id
	var t: Dictionary = world["entities"].get(target,{})
	var tf: Dictionary = c["fighters"].get(target,{})
	if not _is_active(c,target) or t.is_empty():
		return false
	if (kind in ["attack","force"] and f["side"] == tf["side"]) or (kind in ["heal","self_heal"] and f["side"] != tf["side"]):
		return false
	f[card["slot"]] = true
	if card["once"]: f["spent"][card_id] = true
	var message := "%s — %s: " % [e["name"],card["name"]]
	var successful := true
	var hp_before := int(t["hp"])
	var roll := 0
	var bonus := int(card["hit"])
	var target_ac := int(t["ac"])+(2 if tf["guard"] else 0)
	if kind == "guard":
		f["guard"] = true
		message += "+2 к КД до следующего хода."
	elif kind in ["heal","self_heal"]:
		var heal := mini(int(card["amount"]),int(t["max_hp"])-int(t["hp"]))
		t["hp"] += heal
		message += "%s +%d ХП." % [t["name"],heal]
	else:
		# Only attacks requiring an attack check have a D20. Force is automatic.
		if kind == "attack": roll = randi_range(1,20)
		var hit := kind == "force" or roll == 20 or (roll != 1 and roll+bonus >= target_ac)
		if roll>0: message += "D20 %d %+d = %d / КД %d. " % [roll,bonus,roll+bonus,target_ac]
		successful = hit
		if hit:
			t["hp"] = maxi(0,int(t["hp"])-int(card["amount"]))
			message += "%s −%d ХП." % [t["name"],card["amount"]]
			if t["hp"] == 0:
				tf["status"] = "defeated"
				message += " Повержен."
		else:
			message += "Промах по %s." % t["name"]
	_log(world,message)
	c["last_action"] = {"rev":c["rev"],"actor":id,"target":target,"kind":kind,"card":card_id,"card_name":card["name"],"hit":successful,
		"roll":roll,"bonus":bonus,"total":roll+bonus if roll>0 else 0,"target_ac":target_ac,"hp_before":hp_before,"hp_after":int(t["hp"]),"message":message}
	_check_end(world)
	return true

static func end_turn(world: Dictionary,actor: int) -> bool:
	if not active(world) or not controls(world,actor,current(world)):
		return false
	_advance(world)
	return true

static func withdraw(world: Dictionary,actor: int,neutral: bool) -> bool:
	if not active(world) or actor <= 1:
		return false
	var c: Dictionary = world["combat"]
	var id := hero_id(actor)
	if not _is_active(c,id) or (neutral and c["initiator"] == id):
		return false
	var was_turn := current(world) == id
	c["fighters"][id]["status"] = "neutral" if neutral else "fled"
	_log(world,"%s %s." % [world["entities"][id]["name"],"не участвует в бою" if neutral else "покинул бой"])
	if not _check_end(world) and was_turn:
		_advance(world)
	return true

static func admit(world: Dictionary,id: String) -> bool:
	if not active(world):
		return false
	var c: Dictionary = world["combat"]
	var f: Dictionary = c["fighters"].get(id,{})
	if f.get("side") != "party" or f.get("status") not in ["observer","neutral"]:
		return false
	f["status"] = "active"
	if not c["order"].has(id): c["order"].append(id)
	_log(world,"%s вступает в бой." % world["entities"][id]["name"])
	return true

static func reinforce(world: Dictionary,id: String,asset: String = "") -> bool:
	if not active(world):
		return false
	var c: Dictionary = world["combat"]
	var enemies := 0
	for f in c["fighters"].values():
		if f["side"] == "enemy": enemies += 1
	if enemies >= MAX_ENEMIES:
		return false
	if not asset.is_empty():
		if World.CATALOG.get(asset,{}).get("kind") != "creature" or World.CATALOG[asset].get("team") != "enemy":
			return false
		var anchor: Vector2i = world["entities"][c["anchor"]]["cell"]
		var cell := World.nearest_free(world,anchor,World.default_footprint(asset))
		if not World.valid_cell(cell,world): return false
		id = World.spawn(world,asset,cell)
	var e: Dictionary = world["entities"].get(id,{})
	if not valid_fighter(e) or e.get("player",false) or c["fighters"].has(id):
		return false
	e["hidden"] = false
	_add(world,c,id,"enemy","active")
	_log(world,"Подкрепление: "+str(e["name"]))
	return true

static func disconnected(world: Dictionary,actor: int) -> void:
	if not active(world): return
	var id := hero_id(actor)
	var c: Dictionary = world["combat"]
	if c["fighters"].get(id,{}).get("status") not in ["active","observer","neutral"]: return
	var was_turn := current(world) == id
	c["fighters"][id]["status"] = "fled"
	_log(world,"Авантюрист отключился и вышел из боя.")
	if not _check_end(world) and was_turn: _advance(world)

static func command(world: Dictionary,actor: int,op: String,a: String = "",b: String = "") -> bool:
	if op == "start": return start(world,actor,a,b)
	if not active(world): return false
	match op:
		"card": return use_card(world,actor,a,b)
		"next": return end_turn(world,actor)
		"neutral": return withdraw(world,actor,true)
		"flee": return withdraw(world,actor,false)
		"admit": return actor == 1 and admit(world,a)
		"reinforce": return actor == 1 and reinforce(world,a)
		"spawn": return actor == 1 and reinforce(world,"",a)
		"finish":
			if actor != 1: return false
			_finish(world,"Мастер завершил бой.")
			return true
	return false
