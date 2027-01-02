extends RefCounted
## Pure server/local model. Inventory includes equipped copies; layout stores only backpack stacks.
const Inventory = preload("res://core/characters/character_inventory.gd")
const Dice = preload("res://core/session/dice_rules.gd")
const CELLS := 168
const POTIONS := {
	"зелье лечения":[2,4,2],
	"зелье здоровья":[2,4,2],
	"зелье исцеления":[2,4,2],
	"лечебное зелье":[2,4,2],
	"potion of healing":[2,4,2],
	"большое зелье лечения":[4,4,4],
	"большое зелье исцеления":[4,4,4],
	"potion of greater healing":[4,4,4]
}

static func potion(item: Dictionary) -> Array:
	if str(item.get("slot",""))!="": return []
	return POTIONS.get(str(item.get("name","")).strip_edges().to_lower(),[])

static func shield_item(item: Dictionary) -> bool:
	var name:=str(item.get("name","")).to_lower()
	return str(item.get("slot",""))=="off_hand" and _shield_name(name)

static func _shield_name(name: String) -> bool:
	return (" "+name).contains(" щит") or (" "+name).contains(" shield")

static func has_shield(inv: Dictionary) -> bool:
	var id:=str(inv.get("equipped",{}).get("off_hand",""))
	return not id.is_empty() and shield_item(inv.get("items",{}).get(id,{}))

static func loot_slot(item: Dictionary) -> String:
	var name:=str(item.get("name","")).to_lower()
	if item.get("kind") in ["gold","potion","scroll"]: return ""
	if _shield_name(name): return "off_hand"
	if "шлем" in name or "капюшон" in name: return "head"
	if "сапог" in name or "ботин" in name: return "feet"
	if "амулет" in name or "ожерелье" in name: return "amulet"
	if item.get("kind")=="armor": return "armor"
	if item.get("kind")=="weapon": return "main_hand"
	return ""

static func armor_value(inv: Dictionary,attrs: Dictionary) -> int:
	var id:=str(inv.get("equipped",{}).get("armor",""))
	var name:=str(inv.get("items",{}).get(id,{}).get("name","")).to_lower()
	var dex:=floori((float(attrs.get("dexterity",10))-10.0)/2.0)
	var base:=10+dex
	if "кольчуг" in name: base=16
	elif "латы" in name or "латный" in name or "латная" in name or "plate armor" in name: base=18
	elif "кожан" in name: base=12+dex if "клёпан" in name or "клепан" in name else 11+dex
	elif "чешуй" in name: base=14+mini(dex,2)
	elif "нагрудник" in name: base=14+mini(dex,2)
	return base+(2 if has_shield(inv) else 0)

static func backpack(inv: Dictionary,loot: Dictionary={}) -> Dictionary:
	var result: Dictionary={}
	for id in inv.get("items",{}):
		var count:=Inventory.available(inv,id)
		if count<=0: continue
		var item: Dictionary=inv["items"][id].duplicate(true)
		item["qty"]=count
		item["source"]="Рюкзак"
		result["local:"+str(id)]=item
	for id in loot:
		var item: Dictionary=loot[id].duplicate(true)
		item["slot"]=loot_slot(item)
		item["source"]="Добыча текущей сессии"
		result["loot:"+str(id)]=item
	return result

static func layout(inv: Dictionary,loot: Dictionary={}) -> Dictionary:
	var bag:=backpack(inv,loot)
	var result: Dictionary={}
	var used: Dictionary={}
	var old: Variant=inv.get("layout",{})
	if old is Dictionary:
		for key in old:
			var cell: Variant=old[key]
			if bag.has(key) and cell is int and cell>=0 and cell<CELLS and not used.has(cell):
				result[key]=cell
				used[cell]=true
	var next:=0
	for key in bag:
		if result.has(key): continue
		while used.has(next): next+=1
		if next>=CELLS: break
		result[key]=next
		used[next]=true
	return result

static func persistent(inv: Dictionary) -> Dictionary:
	var result:=inv.duplicate(true)
	result["layout"]=layout(result)
	return result

static func item_for(hero: Dictionary,key: String) -> Dictionary:
	var inv: Dictionary=hero.get("inventory",Inventory.empty())
	if key.begins_with("equip:"):
		var slot:=key.substr(6)
		var id:=str(inv.get("equipped",{}).get(slot,""))
		if not id.is_empty() and inv.get("items",{}).has(id):
			var item: Dictionary=inv["items"][id].duplicate(true)
			item["qty"]=1
			item["source"]="Экипировано"
			return item
		return {}
	return backpack(inv,hero.get("loot",{})).get(key,{})

static func consume(hero: Dictionary,key: String) -> bool:
	if potion(item_for(hero,key)).size()!=3: return false
	var inv: Dictionary=hero.get("inventory",{})
	var loot: Dictionary=hero.get("loot",{})
	if key.begins_with("local:"):
		if not Inventory.remove_one(inv,key.substr(6)): return false
	elif key.begins_with("loot:"):
		var id:=key.substr(5)
		if not loot.has(id): return false
		loot[id]["qty"]-=1
		if int(loot[id]["qty"])<=0: loot.erase(id)
	else: return false
	inv["layout"]=layout(inv,loot)
	hero["inventory"]=inv
	hero["loot"]=loot
	return true

static func description(item: Dictionary) -> String:
	var effect:=potion(item)
	if not effect.is_empty():
		return "Восстанавливает %dd%d + %d ХП (%d–%d). Расходуется один флакон. В бою — бонусное действие."%[effect[0],effect[1],effect[2],effect[0]+effect[2],effect[0]*effect[1]+effect[2]]
	if shield_item(item): return "Надетый щит даёт +2 к КБ и открывает карту «Прикрыться щитом»."
	match str(item.get("slot","")):
		"armor":
			var name:=str(item.get("name","")).to_lower()
			if "кольчуг" in name: return "Кольчуга: базовый КБ 16. Щит учитывается отдельно."
			if "кожан" in name: return "Лёгкий доспех. КБ зависит от Ловкости."
			return "Защита тела. Для неизвестных доспехов параметры задаёт мастер."
		"main_hand","off_hand": return "Снаряжение для руки. Карты оружия пока определяются классом героя."
		"head","feet","amulet": return "Можно надеть в соответствующую ячейку. Дополнительные магические свойства пока определяет мастер."
	if item.get("kind","")=="gold": return "Монеты, полученные в приключении."
	return "Предмет без автоматического эффекта. Его применение и свойства определяет мастер."

static func action(hero: Dictionary,op: String,args: Dictionary) -> Dictionary:
	var denied: Dictionary={"ok":false,"message":"Действие недоступно."}
	if not hero.has("inventory") or not args.get("key","") is String: return denied
	var key:=str(args.get("key",""))
	if key.length()>80: return denied
	var inv: Dictionary=hero["inventory"].duplicate(true)
	var loot: Dictionary=hero.get("loot",{}).duplicate(true)
	var order:=layout(inv,loot)
	var bag:=backpack(inv,loot)
	var item:=item_for(hero,key)
	var old_ac:=armor_value(inv,hero.get("attributes",{}))
	var message: String=""
	match op:
		"move":
			if not bag.has(key) or not args.get("cell") is int: return denied
			var target:=int(args["cell"])
			if target<0 or target>=CELLS: return denied
			var previous:=int(order[key])
			for other in order:
				if int(order[other])==target and other!=key:
					order[other]=previous
					break
			order[key]=target
			message="Предмет перемещён."
		"equip":
			if not bag.has(key) or not args.get("slot") is String: return denied
			var slot: String=args["slot"]
			if not Inventory.SLOTS.has(slot) or item.get("slot")!=slot: return {"ok":false,"message":"Предмет не подходит для этой ячейки."}
			var id:=key.substr(6) if key.begins_with("local:") else ""
			if key.begins_with("loot:"):
				id=Inventory.add_item(inv,str(item["name"]),slot,1)
				if id.is_empty(): return {"ok":false,"message":"Рюкзак заполнен."}
				var loot_id:=key.substr(5)
				loot[loot_id]["qty"]-=1
				if int(loot[loot_id]["qty"])==0: loot.erase(loot_id)
			if not Inventory.equip(inv,id,slot): return denied
			message="Экипировано: "+str(item["name"])+"."
		"unequip":
			if not key.begins_with("equip:") or item.is_empty(): return denied
			var slot:=key.substr(6)
			var id:=str(inv["equipped"].get(slot,""))
			var cell: Variant=args.get("cell",-1)
			if not cell is int or int(cell)<-1 or int(cell)>=CELLS: return denied
			var bag_key: String="local:"+id
			if int(cell)>=0:
				for other in order:
					if int(order[other])==int(cell) and other!=bag_key:
						return {"ok":false,"message":"Освободите ячейку рюкзака или снимите через карточку предмета."}
				order[bag_key]=int(cell)
			if not Inventory.unequip(inv,slot): return denied
			message="Снаряжение снято: "+str(item["name"])+"."
		"use":
			var effect:=potion(item)
			if effect.is_empty() or int(hero.get("hp",0))<=0 or int(hero["hp"])>=int(hero["max_hp"]):
				return {"ok":false,"message":"Зелье недоступно или здоровье уже полное."}
			if not consume(hero,key): return denied
			var roll:=Dice.roll(effect[0],effect[1],effect[2])
			var heal:=mini(int(roll["total"]),int(hero["max_hp"])-int(hero["hp"]))
			hero["hp"]+=heal
			return {"ok":true,"message":"%s: %s. Восстановлено %d ХП."%[item["name"],Dice.describe([roll]),heal]}
		_: return denied
	inv["layout"]=order
	inv["layout"]=layout(inv,loot)
	var delta:=armor_value(inv,hero.get("attributes",{}))-old_ac
	inv["ac"]=clampi(int(inv["ac"])+delta,0,100)
	hero["ac"]=inv["ac"]
	hero["inventory"]=inv
	hero["loot"]=loot
	return {"ok":true,"message":message}
