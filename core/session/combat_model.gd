extends RefCounted
## Server-authoritative encounter. No client-supplied damage, dice or action flags.
const DamageDice = preload("res://core/session/dice_rules.gd")
const Magic = preload("res://core/characters/spellcasting.gd")
const Rest = preload("res://core/session/rest_model.gd")
const Items = preload("res://core/characters/inventory_actions.gd")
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
	Magic.ensure(e)
	var initiative := randi_range(1,20)+int(e.get("dex_mod",0))
	c["fighters"][id] = {"side":side,"status":status,"initiative":initiative,"action":false,"bonus":false,"guard":false,"spent":{},"effects":{}}
	if status == "active":
		if e.get("player",false): Rest.before_combat(world,e)
		c["order"].append(id)

static func start(world: Dictionary,actor: int,enemy: String,hero: String = "") -> bool:
	if active(world):
		return false
	if actor != 1:
		hero = hero_id(actor)
	var entities: Dictionary = world["entities"]
	var h: Dictionary = entities.get(hero,{})
	var e: Dictionary = entities.get(enemy,{})
	if not valid_fighter(h) or not h.get("player",false) or h.get("offline",false) or not valid_fighter(e) or e.get("player",false):
		return false
	if actor != 1 and (int(h.get("owner",0)) != actor or e.get("hidden",false) or World.obscured(world,e["cell"],actor) or World.obscured(world,h["cell"],actor) or not nearby(h,e)):
		return false
	var c := {"active":true,"id":Crypto.new().generate_random_bytes(12).hex_encode(),"rev":0,"round":1,"index":0,"order":[],"fighters":{},"initiator":hero if actor != 1 else enemy,"anchor":enemy,"message":""}
	for id in entities:
		var candidate: Dictionary = entities[id]
		if candidate.get("player",false) and valid_fighter(candidate):
			var status := "active" if (id == hero or nearby(h,candidate)) and not candidate.get("offline",false) else "observer"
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
	_tick_effects(world,current(world),false)
	for i in range(c["order"].size()):
		c["index"] += 1
		if c["index"] >= c["order"].size():
			c["index"] = 0
			c["round"] += 1
		var id := current(world)
		_tick_effects(world,id,true)
		if _is_active(c,id) and not world["entities"].get(id,{}).get("offline",false):
			var f: Dictionary = c["fighters"][id]
			f["action"] = false
			f["bonus"] = false
			f["guard"] = false
			_log(world,"Ход: "+str(world["entities"][id]["name"]))
			return
		_tick_effects(world,id,false)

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
				result = [_card("staff","Удар посохом","action","attack",4,3)]
				result.append_array(Magic.available(e))
			"cleric":
				result = [_card("mace","Удар булавой","action","attack",6,4),_card("light","Священный свет","action","attack",6,5),_card("heal","Исцеляющее слово","bonus","heal",6,0,true)]
			"rogue":
				result = [_card("dagger","Удар кинжалом","action","attack",6,5),_card("offhand","Удар второй рукой","bonus","attack",3,5)]
			"ranger":
				result = [_card("bow","Выстрел из лука","action","attack",7,5),_card("mark","Быстрый выстрел","bonus","attack",3,4,true)]
			"paladin":
				result = [_card("sword","Удар мечом","action","attack",8,5),_card("heal","Исцеление","action","heal",7,0,true)]
			_:
				result = [_card("sword","Удар мечом","action","attack",8,5),_card("second_wind","Второе дыхание","bonus","self_heal",5)]
		if cls=="warrior":
			if Rest.wind_left(e)<=0: result=result.filter(func(card):return card["id"]!="second_wind")
			else:
				for card in result:
					if card["id"]=="second_wind": card["name"]="Второе дыхание · %d"%Rest.wind_left(e)
		if int(e.get("level",1))>=2:
			if cls=="paladin" and not Rest.resources(e)["smite_spent"]: result.append(_card("smite","Священный удар","action","attack",12,5))
			match cls:
				"warrior": result.append(_card("level_guard","Боевой манёвр","bonus","guard",2,0,true))
				"rogue": result.append(_card("level_guard","Хитрый манёвр","bonus","guard",2,0,true))
				"cleric":
					if Rest.channel_left(e)>0: result.append(_card("divine_spark","Божественная искра · %d"%Rest.channel_left(e),"action","heal",1))
				"ranger": result.append(_card("aimed","Прицельный выстрел","action","attack",1,0,true))
				"paladin": result.append(_card("level_guard","Защитная стойка","bonus","guard",2,0,true))
		# Arena adaptations: one distinct card per selected path.
		var path:=str(e.get("advance",{}).get("subclass",""))
		if int(e.get("level",1))>=3 and not path.is_empty():
			if path in ["Чемпион","Воплощение","Убийца","Домен света","Охотник","Клятва мести"]:
				result.append(_card("path_strike","Удар специализации","action","attack",1,0,true))
			else:
				result.append(_card("path_guard","Защита специализации","bonus","guard",2,0,true))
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
	if not e.get("player",false):
		result.append(_card("defend","Оборона","action","guard",2))
	elif Items.has_shield(e.get("inventory",{})):
		result.append(_card("defend","Прикрыться щитом","action","guard",2))
	else:
		result=result.filter(func(card): return card["kind"]!="guard")
	if e.get("player",false):
		var bag:=Items.backpack(e.get("inventory",{}),e.get("loot",{}))
		for key in bag:
			var item: Dictionary=bag[key]
			var effect:=Items.potion(item)
			if effect.is_empty(): continue
			var card:=_card("potion:"+key,str(item["name"])+" ×"+str(item["qty"]),"bonus","self_heal",1)
			card["potion_key"]=key
			card["damage_dice"]=DamageDice.spec(effect[0],effect[1],effect[2])
			card["formula"]=DamageDice.formula(effect[0],effect[1],effect[2])
			card["description"]=Items.description(item)
			result.append(card)
	for card in result:
		if not card.has("spell") and not card.has("potion_key") and card["kind"]!="guard": _assign_dice(card,e)
	return result

# Weapon profiles for the existing prototype cards. Generic creatures use a
# balanced dice equivalent of their previous fixed damage, not official statblocks.
static func _assign_dice(card: Dictionary,e: Dictionary) -> void:
	var id: String=card["id"]
	var cls: String=e.get("class","warrior")
	var lvl:=clampi(int(e.get("level",1)),1,20)
	var stat: String="strength"
	var count:=1
	var sides:=8
	var bonus:=0
	var weapon:=true
	match id:
		"divine_spark": sides=8; count=1+int(lvl>=7)+int(lvl>=13)+int(lvl>=18); stat="wisdom"; weapon=false; bonus=floori((float(e.get("attributes",{}).get(stat,10))-10.0)/2.0)
		"aimed": sides=8; count=2; stat="dexterity"
		"path_strike": sides=8; count=2; stat={"mage":"intelligence","rogue":"dexterity","ranger":"dexterity","cleric":"wisdom","paladin":"strength","warrior":"strength"}.get(cls,"strength")
		"staff": sides=6
		"mace": sides=6
		"dagger": sides=4; stat="dexterity"
		"offhand": sides=4; stat="dexterity"
		"bow": sides=8; stat="dexterity"
		"mark": sides=6; stat="dexterity"
		"sword": sides=8
		"smite": count=3; sides=8
		"light": sides=8; stat="wisdom"; weapon=false; count=1+int(lvl>=5)+int(lvl>=11)+int(lvl>=17)
		"heal": sides=4 if cls=="cleric" else 8; count=2 if cls=="cleric" else 1; stat="wisdom" if cls=="cleric" else "charisma"; weapon=false
		"second_wind": sides=10; bonus=lvl; weapon=false
		"strike":
			weapon=false
			match str(e.get("asset","")):
				"goblin","skeleton": sides=6; bonus=2
				"wolf": count=2; sides=4; bonus=2
				"orc": sides=12; bonus=3
				"boss_dragon": count=6; sides=8
				_:
					count=clampi(roundi(float(card["amount"])/4.5),1,6)
					sides=8
	var mod:=floori((float(e.get("attributes",{}).get(stat,10))-10.0)/2.0)
	if weapon: bonus=mini(0,mod) if id=="offhand" else mod
	if id=="heal": bonus=mod
	if e.get("player",false) and card["kind"]=="attack":
		card["hit"]=mod+2+floori(float(lvl-1)/4.0)
	card["damage_dice"]=DamageDice.spec(count,sides,bonus)
	card["formula"]=DamageDice.formula(count,sides,bonus)

static func _roll_card(card: Dictionary,critical: bool=false) -> Dictionary:
	var d: Dictionary=card["damage_dice"]
	return DamageDice.roll(d["count"],d["sides"],d["bonus"],critical)

# Current rules already give some spells one use per encounter. Mana is a
# faithful point representation of those limited spell uses, not another cost.
# Free cantrips and non-magical once-per-fight abilities consume no mana.
static func magic_cost(card: Dictionary) -> int:
	if not card.get("once",false): return 0
	return int({"missiles":3,"heal":2,"smite":3}.get(card.get("id",""),0))

static func mana(e: Dictionary,fighter: Dictionary) -> Vector2i:
	if Magic.is_wizard(e):
		return Vector2i(Magic.state(e)["slots"].reduce(func(a,b): return a+b,0),Magic.SLOTS[Magic.level(e)-1].reduce(func(a,b): return a+b,0))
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
	if kind in ["guard","self_heal","temp_hp"]:
		target = id
	var t: Dictionary = world["entities"].get(target,{})
	var tf: Dictionary = c["fighters"].get(target,{})
	if not _is_active(c,target) or t.is_empty():
		return false
	if (kind in ["attack","force","save","rays","blind"] and f["side"] == tf["side"]) or (kind in ["heal","self_heal"] and f["side"] != tf["side"]):
		return false
	if card.has("spell"):
		return _cast(world,id,target,card)
	if card.has("potion_key"):
		if int(e["hp"])>=int(e["max_hp"]) or f.get("effects",{}).has("chill"): return false
		if not Items.consume(e,str(card["potion_key"])): return false
	if card_id=="second_wind" and not Rest.spend_wind(e): return false
	if card_id=="divine_spark" and not Rest.spend_channel(e): return false
	f[card["slot"]] = true
	if card["once"]: f["spent"][card_id] = true
	var message := "%s — %s: " % [e["name"],card["name"]]
	var successful := true
	var hp_before := int(t["hp"])
	var roll := 0
	var bonus := int(card["hit"])
	var target_ac := int(t["ac"])+(2 if tf["guard"] else 0)
	var damage_rolls: Array=[]
	var rolled_amount:=0
	if kind == "guard":
		f["guard"] = true
		message += "+2 к КД до следующего хода."
	elif kind in ["heal","self_heal"]:
		var rolled:=_roll_card(card)
		damage_rolls.append(rolled)
		rolled_amount=maxi(0,int(rolled["total"]))
		var heal := 0 if tf.get("effects",{}).has("chill") else mini(rolled_amount,int(t["max_hp"])-int(t["hp"]))
		message += DamageDice.describe(damage_rolls)+". "
		t["hp"] += heal
		message += "%s +%d ХП." % [t["name"],heal]
	else:
		# Only attacks requiring an attack check have a D20. Force is automatic.
		if kind == "attack": roll = _attack_roll(f,tf)
		var hit := kind == "force" or roll == 20 or (roll != 1 and roll+bonus >= target_ac)
		if roll>0: message += "D20 %d %+d = %d / КД %d. " % [roll,bonus,roll+bonus,target_ac]
		successful = hit
		if hit:
			if card_id=="smite": Rest.spend_smite(e)
			var rolled:=_roll_card(card,roll==20)
			damage_rolls.append(rolled)
			rolled_amount=maxi(0,int(rolled["total"]))
			_damage(t,rolled_amount)
			message += DamageDice.describe(damage_rolls)+". Урон: %d."%rolled_amount
			if t["hp"] == 0:
				tf["status"] = "defeated"
				message += " Повержен."
		else:
			message += "Промах по %s." % t["name"]
	_log(world,message)
	c["last_action"] = {"rev":c["rev"],"actor":id,"target":target,"kind":kind,"card":card_id,"card_name":card["name"],"hit":successful,
		"roll":roll,"bonus":bonus,"total":roll+bonus if roll>0 else 0,"target_ac":target_ac,"hp_before":hp_before,"hp_after":int(t["hp"]),"damage_rolls":damage_rolls,"rolled_amount":rolled_amount,"message":message}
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
	if f.get("side") != "party" or f.get("status") not in ["observer","neutral"] or world["entities"].get(id,{}).get("offline",false):
		return false
	f["status"] = "active"
	var e: Dictionary=world["entities"][id]
	Rest.before_combat(world,e)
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
	var id:=hero_id(actor)
	var hero: Dictionary=world.get("entities",{}).get(id,{})
	if hero.is_empty(): return
	hero["offline"]=true
	if not active(world): return
	var c: Dictionary=world["combat"]
	if not c["fighters"].has(id): return
	_log(world,"%s потерял соединение. Его ходы пропускаются."%hero["name"])
	if current(world)==id: _advance(world)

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


static func _attack_roll(f: Dictionary,tf: Dictionary) -> int:
	var roll := randi_range(1,20)
	var effects: Dictionary=f.get("effects",{})
	var disadvantage := effects.has("poison") or effects.has("blind")
	var advantage: bool=tf.get("effects",{}).has("blind")
	if advantage!=disadvantage:
		var second := randi_range(1,20)
		roll=maxi(roll,second) if advantage else mini(roll,second)
	return roll

static func _damage(t: Dictionary,amount: int) -> void:
	var absorbed := mini(amount,int(t.get("temp_hp",0)))
	t["temp_hp"]=int(t.get("temp_hp",0))-absorbed
	t["hp"]=maxi(0,int(t["hp"])-amount+absorbed)

static func _save(t: Dictionary,key: String,dc: int) -> bool:
	var mod := floori((float(t.get("attributes",{}).get(key,10))-10.0)/2.0)
	if key=="dexterity": mod=int(t.get("dex_mod",mod))
	return randi_range(1,20)+mod>=dc

static func _effect(tf: Dictionary,key: String,source: String,round_number: int,phase: String,dc: int=0) -> void:
	tf["effects"][key]={"source":source,"round":round_number,"phase":phase,"dc":dc}

static func _tick_effects(world: Dictionary,id: String,at_start: bool) -> void:
	var c: Dictionary=world["combat"]
	for target in c["fighters"]:
		var f: Dictionary=c["fighters"][target]
		var effects: Dictionary=f.get("effects",{})
		for key in effects.keys():
			var effect: Dictionary=effects[key]
			if key=="blind":
				if not at_start and target==id:
					effect["remaining"]=int(effect.get("remaining",10))-1
					if _save(world["entities"][target],"constitution",effect["dc"]) or effect["remaining"]<=0: effects.erase(key)
			elif effect["source"]==id and c["round"]>=effect["round"] and (effect["phase"]=="start")==at_start:
				effects.erase(key)

static func _cast(world: Dictionary,id: String,target: String,card: Dictionary) -> bool:
	var c: Dictionary=world["combat"]
	var f: Dictionary=c["fighters"][id]
	var tf: Dictionary=c["fighters"][target]
	var e: Dictionary=world["entities"][id]
	var t: Dictionary=world["entities"][target]
	Magic.spend(e,int(card["tier"]))
	f["action"]=true
	var spell: String=card["spell"]
	var kind: String=card["kind"]
	var roll := 0
	var bonus: int=card["hit"]
	var ac := int(t["ac"])+(2 if tf["guard"] else 0)
	var before := int(t["hp"])
	var amount := 0
	var damage_rolls: Array=[]
	var hit := true
	var event_kind := "attack"
	var note := ""
	if kind=="temp_hp":
		var group:=DamageDice.roll(card["count"],card["dice"],card["fixed"])
		damage_rolls.append(group)
		amount=int(group["total"])
		t["temp_hp"]=maxi(amount,int(t.get("temp_hp",0)))
		note="Временные ХП: %d."%t["temp_hp"]
		event_kind="guard"
	elif kind=="force":
		var group:=DamageDice.roll(card["count"],card["dice"],card["count"])
		damage_rolls.append(group)
		amount=int(group["total"])
		event_kind="force"
	elif kind in ["save","blind"]:
		var saved := _save(t,card["save"],card["dc"])
		hit=not saved
		if kind=="blind":
			if hit: _effect(tf,"blind",id,c["round"],"end",card["dc"])
		else:
			var group:=DamageDice.roll(card["count"],card["dice"])
			damage_rolls.append(group)
			amount=int(group["total"])
			if saved: amount=0 if spell=="acid" else floori(amount/2.0)
		note="Спасбросок КС %d: %s. "%[card["dc"],"успех" if saved else "провал"]
		# Save for half is still a damaging spell animation.
		hit=hit or amount>0
	elif kind=="rays":
		var hits := 0
		for i in range(card["rays"]):
			var ray_roll := _attack_roll(f,tf)
			if ray_roll==20 or (ray_roll!=1 and ray_roll+bonus>=ac):
				hits+=1
				var group:=DamageDice.roll(card["count"],card["dice"],0,ray_roll==20)
				damage_rolls.append(group)
				amount+=int(group["total"])
		hit=hits>0
		note="Попаданий: %d/%d. "%[hits,card["rays"]]
	else:
		roll=_attack_roll(f,tf)
		hit=roll==20 or (roll!=1 and roll+bonus>=ac)
		note="D20 %d %+d = %d / КД %d. "%[roll,bonus,roll+bonus,ac]
		if hit:
			var group:=DamageDice.roll(card["count"],card["dice"],0,roll==20)
			damage_rolls.append(group)
			amount=int(group["total"])
			if spell=="sickness": _effect(tf,"poison",id,c["round"]+1,"end")
			if spell=="frost": _effect(tf,"frost",id,c["round"]+1,"start")
			if spell=="chill": _effect(tf,"chill",id,c["round"]+1,"end")
			if spell=="shock": _effect(tf,"shock",target,c["round"],"start")
	if not damage_rolls.is_empty(): note+=DamageDice.describe(damage_rolls)+". "
	if kind!="temp_hp":
		_damage(t,amount)
		if amount>0: note+="Урон: %d."%amount
		elif not hit: note+="Не попал / сопротивление."
		elif kind=="blind": note+="Цель ослеплена."
		if t["hp"]==0: tf["status"]="defeated"
	var message := "%s — %s: %s"%[e["name"],card["name"],note]
	_log(world,message)
	c["last_action"]={"rev":c["rev"],"actor":id,"target":target,"kind":event_kind,"card":spell,"spell":spell,"card_name":card["name"],"hit":hit,"roll":roll,"bonus":bonus,"total":roll+bonus if roll>0 else 0,"target_ac":ac,"hp_before":before,"hp_after":int(t["hp"]),"damage_rolls":damage_rolls,"rolled_amount":amount,"message":message}
	_check_end(world)
	return true

static func prepare_magic(world: Dictionary,actor: int,prepared: Array,cantrips: Array) -> bool:
	if actor<=1 or active(world): return false
	var e: Dictionary=world["entities"].get(hero_id(actor),{})
	return int(e.get("owner",0))==actor and Magic.prepare(e,prepared,cantrips)

static func long_rest(world: Dictionary,actor: int) -> bool:
	return actor==1 and bool(Rest.command(world,1,"start_all",{"kind":"long"}).get("ok",false))
