extends RefCounted
## XP unlocks levels; confirmed advancement is stored separately.
const MAX_LEVEL := 20
const MAX_XP := 9999999
const XP_TABLE := [0,300,900,2700,6500,14000,23000,34000,48000,64000,85000,100000,120000,140000,165000,195000,225000,265000,305000,355000]

static func threshold(level: int) -> int:
	return XP_TABLE[clampi(level,1,MAX_LEVEL)-1]

static func level_for(xp: int) -> int:
	var result := 1
	for level in range(2, MAX_LEVEL + 1):
		if xp < threshold(level):
			break
		result = level
	return result

static func initial(max_hp: int) -> Dictionary:
	return {"hp": maxi(1, max_hp), "xp": 0, "advance":advance({},1),"recovery":recovery({},1)}

static func valid(data: Variant, max_hp: int) -> bool:
	if not data is Dictionary:
		return false
	var hp: Variant = data.get("hp")
	var xp: Variant = data.get("xp")
	return typeof(hp) == TYPE_INT and typeof(xp) == TYPE_INT and hp >= 0 and hp <= max_hp + int(advance(data,level_for(int(xp)))["hp_bonus"]) and xp >= 0 and xp <= MAX_XP

static func adapted(data: Dictionary, max_hp: int) -> Dictionary:
	if data.is_empty():
		return initial(max_hp)
	var xp:=clampi(int(data.get("xp",0)),0,MAX_XP)
	var a:=advance(data,level_for(xp))
	return {"hp": clampi(int(data.get("hp",max_hp)), 0, max_hp+int(a["hp_bonus"])), "xp":xp,"advance":a,"recovery":recovery(data,int(a["level"]))}

static func changed_hp(data: Dictionary, max_hp: int, delta: int) -> Dictionary:
	var next := adapted(data, max_hp)
	next["hp"] = clampi(int(next["hp"]) + delta, 0, max_hp+int(next["advance"]["hp_bonus"]))
	return next

static func changed_xp(data: Dictionary, max_hp: int, xp: int) -> Dictionary:
	var next := adapted(data, max_hp)
	next["xp"] = clampi(xp, threshold(int(next["advance"]["level"])), MAX_XP)
	return next

static func modifier(score: int) -> int:
	return floori((float(score) - 10.0) / 2.0)


static func advance(data: Dictionary,legacy_level: int) -> Dictionary:
	var raw: Variant=data.get("advance",{})
	if not raw is Dictionary: raw={}
	var b: Dictionary={}
	var bonuses: Variant=raw.get("bonuses",{})
	if bonuses is Dictionary:
		for key in ["strength","dexterity","constitution","intelligence","wisdom","charisma"]:
			b[key]=_bounded_int(bonuses.get(key,0),0,0,12)
	var level:=_bounded_int(raw.get("level",legacy_level),legacy_level,1,clampi(legacy_level,1,20))
	return {"level":level,"hp_bonus":_bounded_int(raw.get("hp_bonus",0),0,0,500),"bonuses":b,"subclass":str(raw.get("subclass","")).left(64) if raw.get("subclass","") is String else "","roll":_bounded_int(raw.get("roll",0),0,0,10)}

static func actual(data: Dictionary) -> int:
	return int(advance(data,level_for(int(data.get("xp",0))))["level"])

static func attributes(base: Dictionary,data: Dictionary) -> Dictionary:
	var result:=base.duplicate(true)
	var a:=advance(data,level_for(int(data.get("xp",0))))
	for key in a["bonuses"]:
		if result.has(key): result[key]=mini(30,int(result[key])+int(a["bonuses"][key]))
	return result


static func _bounded_int(value: Variant,fallback: int,low: int,high: int) -> int:
	return clampi(int(value) if typeof(value)==TYPE_INT else fallback,low,high)

static func recovery(data: Dictionary,level: int) -> Dictionary:
	var raw: Variant=data.get("recovery",{})
	if not raw is Dictionary: raw={}
	var slots: Array=[]
	var stored: Variant=raw.get("slots",[])
	if stored is Array and stored.size()<=9:
		for n in stored:
			if not n is int: 
				slots.clear()
				break
			slots.append(clampi(n,0,4))
	return {"dice_spent":_bounded_int(raw.get("dice_spent",0),0,0,clampi(level,1,20)),"wind_spent":_bounded_int(raw.get("wind_spent",0),0,0,4),"arcane_used":raw.get("arcane_used",false)==true,"channel_spent":_bounded_int(raw.get("channel_spent",0),0,0,4),"smite_spent":raw.get("smite_spent",false)==true,"slots":slots}
