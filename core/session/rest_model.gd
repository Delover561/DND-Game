extends RefCounted
## Server-owned adventure clock and per-hero rest. No real-time waiting.
const Progress=preload("res://core/characters/character_progress.gd")
const Magic=preload("res://core/characters/spellcasting.gd")
const Dice=preload("res://core/session/dice_rules.gd")
const SIDES:={"warrior":10,"mage":6,"rogue":8,"cleric":8,"ranger":10,"paladin":10}
const SHORT:=60
const LONG:=480
const WAIT:=960

static func clock(world: Dictionary) -> int:
	return int(world.get("clock",480))

static func clock_text(world: Dictionary) -> String:
	var minutes:=clock(world)
	return "День %d · %02d:%02d"%[floori(minutes/1440.0)+1,floori(posmod(minutes,1440)/60.0),posmod(minutes,60)]

static func wind_max(e: Dictionary) -> int:
	var level:=int(e.get("level",1))
	return 4 if level>=10 else (3 if level>=4 else 2)

static func resources(e: Dictionary) -> Dictionary:
	return Progress.recovery(e,int(e.get("level",1)))

static func remaining_dice(e: Dictionary) -> int:
	return maxi(0,int(e.get("level",1))-int(resources(e)["dice_spent"]))

static func wind_left(e: Dictionary) -> int:
	return maxi(0,wind_max(e)-int(resources(e)["wind_spent"]))

static func spend_wind(e: Dictionary) -> bool:
	if wind_left(e)<=0: return false
	var res:=resources(e)
	res["wind_spent"]+=1
	e["recovery"]=res
	return true

static func channel_max(e: Dictionary) -> int:
	var level:=int(e.get("level",1))
	return 0 if level<2 else (4 if level>=18 else (3 if level>=6 else 2))

static func channel_left(e: Dictionary) -> int:
	return maxi(0,channel_max(e)-int(resources(e)["channel_spent"]))

static func spend_channel(e: Dictionary) -> bool:
	if channel_left(e)<=0: return false
	var res:=resources(e)
	res["channel_spent"]+=1
	e["recovery"]=res
	return true

static func spend_smite(e: Dictionary) -> bool:
	var res:=resources(e)
	if res["smite_spent"]: return false
	res["smite_spent"]=true
	e["recovery"]=res
	return true

static func restore_resources(e: Dictionary,profile: Dictionary) -> void:
	e["recovery"]=Progress.recovery(profile,int(e.get("level",1)))
	if Magic.is_wizard(e):
		var stored: Array=e["recovery"]["slots"]
		var slots: Array=Magic.SLOTS[Magic.level(e)-1]
		if stored.size()==slots.size():
			Magic.ensure(e)
			for i in range(slots.size()):
				e["magic"]["slots"][i]=clampi(int(stored[i]),0,int(slots[i]))

static func saved_resources(e: Dictionary) -> Dictionary:
	var r:=resources(e)
	if Magic.is_wizard(e): r["slots"]=Magic.state(e)["slots"].duplicate()
	return r

static func phase(e: Dictionary) -> String:
	return str(e.get("rest",{}).get("phase","idle"))

static func active(e: Dictionary) -> bool:
	return phase(e)=="resting"

static func _log(world: Dictionary,message: String) -> void:
	if not world.has("journal"): world["journal"]=[]
	world["journal"].append(message.left(300))
	while world["journal"].size()>40: world["journal"].pop_front()

static func _ok(message: String) -> Dictionary: return {"ok":true,"message":message}
static func _no(message: String="Действие недоступно.") -> Dictionary: return {"ok":false,"message":message}

static func _fresh(kind: String,mode: String) -> Dictionary:
	return {"kind":kind,"phase":mode,"elapsed":0,"target":SHORT if kind=="short" else LONG,"watch":false,"watch_minutes":0,"segment":0,"heal_ready":false,"result":"","roll_id":0}

static func _can_start(world: Dictionary,e: Dictionary,kind: String) -> bool:
	return kind in ["short","long"] and int(e.get("hp",0))>0 and phase(e) in ["idle","requested","complete"] and (kind!="long" or clock(world)>=int(e.get("long_ready_at",0)))

static func _start(world: Dictionary,e: Dictionary,kind: String) -> bool:
	if not _can_start(world,e,kind): return false
	e["rest"]=_fresh(kind,"resting")
	_log(world,"%s начинает %s отдых."%[e["name"],"короткий" if kind=="short" else "длительный"])
	return true

static func _short_benefits(e: Dictionary) -> void:
	var r:=resources(e)
	r["wind_spent"]=maxi(0,int(r["wind_spent"])-1)
	r["channel_spent"]=maxi(0,int(r["channel_spent"])-1)
	e["recovery"]=r
	e["rest"]["heal_ready"]=true

static func _complete(world: Dictionary,e: Dictionary,when: int) -> void:
	var rest: Dictionary=e["rest"]
	rest["phase"]="complete"
	rest["watch"]=false
	if rest["kind"]=="short":
		_short_benefits(e)
		rest["result"]="Короткий отдых завершён. Можно потратить кости здоровья."
	else:
		e["hp"]=e["max_hp"]
		e["temp_hp"]=0
		e["recovery"]=Progress.recovery({},int(e.get("level",1)))
		Magic.rest(e)
		e["long_ready_at"]=when+WAIT
		rest["heal_ready"]=false
		rest["result"]="Длительный отдых завершён. ХП и ресурсы восстановлены."
	_log(world,"%s: %s"%[e["name"],rest["result"]])

static func interrupt(world: Dictionary,e: Dictionary,reason: String) -> void:
	if not active(e): return
	var rest: Dictionary=e["rest"]
	if rest["kind"]=="short":
		rest["phase"]="idle"
		rest["heal_ready"]=false
		rest["result"]="Короткий отдых прерван без восстановления."
	else:
		rest["phase"]="interrupted"
		rest["target"]+=60
		rest["watch"]=false
		if int(rest["segment"])>=60: _short_benefits(e)
		rest["result"]="Длительный отдых прерван. При продолжении потребуется ещё 1 час."
	_log(world,"%s: %s (%s)"%[e["name"],rest["result"],reason])

static func before_combat(world: Dictionary,e: Dictionary) -> void:
	if active(e): interrupt(world,e,"инициатива")
	elif phase(e)=="complete":
		e["rest"]["heal_ready"]=false

static func leave_recovery(e: Dictionary) -> void:
	if e.has("rest"): e["rest"]["heal_ready"]=false

static func _advance(world: Dictionary,minutes: int) -> Dictionary:
	if minutes<1 or minutes>1440: return _no("Допустимо от 1 минуты до суток.")
	var start:=clock(world)
	world["clock"]=start+minutes
	for e in world.get("entities",{}).values():
		if not e.get("player",false) or not active(e): continue
		if int(e.get("hp",0))<=0:
			interrupt(world,e,"герой без сознания")
			continue
		var rest: Dictionary=e["rest"]
		var elapsed:=mini(minutes,int(rest["target"])-int(rest["elapsed"]))
		if rest["watch"] and rest["kind"]=="long":
			rest["watch_minutes"]+=mini(elapsed,maxi(0,120-int(rest["watch_minutes"])))
			if int(rest["watch_minutes"])>=120: rest["watch"]=false
		rest["elapsed"]+=elapsed
		rest["segment"]+=elapsed
		if rest["elapsed"]>=rest["target"]: _complete(world,e,start+elapsed)
	return _ok("Время: "+clock_text(world))

static func _spend_die(world: Dictionary,e: Dictionary) -> Dictionary:
	if not e.get("rest",{}).get("heal_ready",false) or int(e["hp"])<=0 or int(e["hp"])>=int(e["max_hp"]) or remaining_dice(e)<=0:
		return _no("Нет доступной кости или здоровье уже полное.")
	var sides:=int(SIDES.get(e.get("class",""),8))
	var con:=Progress.modifier(int(e.get("attributes",{}).get("constitution",10)))
	var rolled:=Dice.roll(1,sides,con)
	var heal:=mini(maxi(1,int(rolled["total"])),int(e["max_hp"])-int(e["hp"]))
	var res:=resources(e)
	res["dice_spent"]+=1
	e["recovery"]=res
	e["hp"]+=heal
	var rest: Dictionary=e["rest"]
	rest["roll_id"]=int(rest["roll_id"])+1
	rest["roll"]={"sides":sides,"face":rolled["values"][0],"con":con,"heal":heal}
	rest["result"]="D%d: %d %+d · +%d ХП"%[sides,rolled["values"][0],con,heal]
	_log(world,"%s: %s"%[e["name"],rest["result"]])
	return _ok(rest["result"])

static func _arcane(e: Dictionary,args: Dictionary) -> Dictionary:
	if not Magic.is_wizard(e) or int(e.get("hp",0))<=0 or not e.get("rest",{}).get("heal_ready",false) or resources(e)["arcane_used"]: return _no("Магическое восстановление недоступно.")
	var selected: Variant=args.get("slots",[])
	if not selected is Array or selected.is_empty() or selected.size()>10: return _no()
	var level:=Magic.level(e)
	var cap:=ceili(level/2.0)
	var slots: Array=Magic.state(e)["slots"].duplicate()
	var total:=0
	for tier in selected:
		if not tier is int or tier<1 or tier>5 or tier>slots.size(): return _no()
		total+=int(tier)
		if total>cap or int(slots[tier-1])>=int(Magic.SLOTS[level-1][tier-1]): return _no("Превышен лимит восстановления.")
		slots[tier-1]+=1
	e["magic"]["slots"]=slots
	var res:=resources(e)
	res["arcane_used"]=true
	e["recovery"]=res
	return _ok("Магическая энергия восстановлена.")

static func command(world: Dictionary,actor: int,op: String,args: Dictionary) -> Dictionary:
	if world.get("combat",{}).get("active",false) or args.size()>3: return _no("Отдых недоступен во время боя.")
	if actor==1 and op=="advance":
		if not args.get("minutes") is int: return _no()
		return _advance(world,args["minutes"])
	var kind: Variant=args.get("kind","")
	if not kind is String: return _no()
	if actor==1 and op=="start_all":
		var n:=0
		for e in world.get("entities",{}).values():
			if e.get("player",false) and _start(world,e,kind): n+=1
		return _ok("Начали отдых: %d."%n) if n>0 else _no("Нет героев, которые могут начать отдых.")
	var target: Variant=args.get("id","")
	if not target is String or target.length()>80: return _no()
	var id: String=target if actor==1 else "hero_%d"%actor
	var hero: Dictionary=world.get("entities",{}).get(id,{})
	if not hero.get("player",false) or (actor!=1 and int(hero.get("owner",0))!=actor): return _no()
	var rest: Dictionary=hero.get("rest",{})
	match op:
		"request":
			if actor<=1 or not _can_start(world,hero,kind): return _no("Отдых недоступен. Проверьте здоровье и прошедшее время.")
			hero["rest"]=_fresh(kind,"requested")
			_log(world,"%s запрашивает отдых."%hero["name"])
			return _ok("Запрос передан мастеру.")
		"start","approve":
			if actor!=1: return _no()
			if op=="approve":
				if phase(hero)!="requested": return _no()
				kind=rest["kind"]
			return _ok("Отдых начат.") if _start(world,hero,kind) else _no("Герой пока не может начать этот отдых.")
		"cancel":
			if phase(hero)=="requested":
				hero["rest"]={}
				return _ok("Запрос отменён.")
			if active(hero):
				interrupt(world,hero,"решение участника")
				return _ok("Отдых прерван.")
			return _no()
		"abandon":
			if phase(hero) not in ["interrupted","complete"]: return _no()
			hero["rest"]={}
			return _ok("Отдых закрыт.")
		"resume":
			if actor!=1 or phase(hero)!="interrupted" or int(hero["hp"])<=0: return _no()
			rest["phase"]="resting"
			rest["segment"]=0
			rest["heal_ready"]=false
			return _ok("Отдых продолжен.")
		"watch":
			if not active(hero) or rest.get("kind")!="long" or not args.get("value") is bool: return _no()
			if args["value"] and int(rest["watch_minutes"])>=120: return _no("Лимит дежурства исчерпан.")
			rest["watch"]=args["value"]
			return _ok("Дежурство." if args["value"] else "Сон.")
		"die":
			if actor<=1: return _no("Кость выбирает игрок.")
			return _spend_die(world,hero)
		"arcane":
			if actor<=1: return _no()
			return _arcane(hero,args)
	return _no()
