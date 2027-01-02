extends RefCounted
## Inventory, including equipped copies and saved backpack layout.
const SLOTS: Array[String] = ["head", "armor", "main_hand", "off_hand", "feet", "amulet"]
const SLOT_NAMES: Array[String] = ["Голова", "Доспех", "Основная рука", "Вторая рука", "Обувь", "Амулет"]
const MAX_ITEMS := 80
const STATS := {"hp": [1, 9999], "ac": [0, 100], "speed": [0, 300], "gold": [0, 999999]}

static func empty() -> Dictionary:
	return {"items": {}, "equipped": {}, "hp": 10, "ac": 10, "speed": 30, "gold": 0}

static func validate(data: Variant) -> bool:
	if not data is Dictionary:
		return false
	for key in STATS:
		var value: Variant = data.get(key)
		if typeof(value) != TYPE_INT or value < STATS[key][0] or value > STATS[key][1]:
			return false
	var items: Variant = data.get("items")
	var equipped: Variant = data.get("equipped")
	if not items is Dictionary or not equipped is Dictionary or items.size() > MAX_ITEMS or equipped.size() > SLOTS.size():
		return false
	for id in items:
		if not id is String or id.is_empty() or id.length() > 64:
			return false
		var item: Variant = items[id]
		if not item is Dictionary:
			return false
		var name_value: Variant = item.get("name")
		var slot: Variant = item.get("slot")
		var quantity: Variant = item.get("quantity")
		if not name_value is String or name_value.strip_edges().is_empty() or name_value.length() > 60:
			return false
		if not slot is String or (slot != "" and not SLOTS.has(slot)):
			return false
		if typeof(quantity) != TYPE_INT or quantity < 1 or quantity > 999:
			return false
	for slot in equipped:
		var id: Variant = equipped[slot]
		if not SLOTS.has(slot) or not id is String or not items.has(id) or items[id]["slot"] != slot:
			return false
		if int(items[id]["quantity"])<equipped.values().count(id): return false
	var positions: Variant=data.get("layout",{})
	if not positions is Dictionary or positions.size()>160: return false
	var used: Dictionary={}
	for key in positions:
		var index: Variant=positions[key]
		if not key is String or key.length()>80 or not (key.begins_with("local:") or key.begins_with("loot:")) or not index is int or index<0 or index>=168 or used.has(index): return false
		used[index]=true
	return true

static func clean(raw: Variant) -> Dictionary:
	if not validate(raw): return {}
	var data:=empty()
	for key in STATS: data[key]=raw[key]
	for id in raw["items"]:
		var item: Dictionary=raw["items"][id]
		data["items"][id]={"name":item["name"],"slot":item["slot"],"quantity":item["quantity"]}
	data["equipped"]=raw["equipped"].duplicate()
	data["layout"]=raw.get("layout",{}).duplicate()
	return data

static func available(data: Dictionary, id: String) -> int:
	if not data["items"].has(id):
		return 0
	return int(data["items"][id]["quantity"]) - data["equipped"].values().count(id)

static func add_item(data: Dictionary, title: String, slot: String, quantity: int = 1) -> String:
	title = title.strip_edges()
	if title.is_empty() or title.length() > 60 or (slot != "" and not SLOTS.has(slot)) or quantity < 1 or quantity > 999:
		return ""
	for id in data["items"]:
		var item: Dictionary = data["items"][id]
		if item["name"] == title and item["slot"] == slot:
			if int(item["quantity"]) + quantity > 999:
				return ""
			item["quantity"] += quantity
			return str(id)
	if data["items"].size() >= MAX_ITEMS:
		return ""
	var id := Crypto.new().generate_random_bytes(12).hex_encode()
	if id.is_empty() or data["items"].has(id):
		return ""
	data["items"][id] = {"name": title, "slot": slot, "quantity": quantity}
	return id

static func equip(data: Dictionary, id: String, slot: String) -> bool:
	if not SLOTS.has(slot) or not data["items"].has(id) or data["items"][id]["slot"] != slot or available(data, id) <= 0:
		return false
	# The replaced copy automatically becomes available in the backpack.
	data["equipped"][slot] = id
	return true

static func unequip(data: Dictionary, slot: String) -> bool:
	return data["equipped"].erase(slot)

static func remove_one(data: Dictionary, id: String) -> bool:
	if available(data, id) <= 0:
		return false
	data["items"][id]["quantity"] -= 1
	if int(data["items"][id]["quantity"]) == 0:
		data["items"].erase(id)
	return true

static func starting(class_id: String, attrs: Dictionary, race_id: String, manual: bool) -> Dictionary:
	var data := empty()
	if manual:
		return data
	var constitution := floori((float(attrs.get("constitution", 10)) - 10.0) / 2.0)
	var dexterity := floori((float(attrs.get("dexterity", 10)) - 10.0) / 2.0)
	var bases := {"warrior":10, "mage":6, "rogue":8, "cleric":8, "ranger":10, "paladin":10}
	data["hp"] = maxi(1, int(bases.get(class_id, 8)) + constitution)
	data["speed"] = 25 if race_id in ["dwarf","halfling"] else 30
	data["gold"] = 15
	var kits := {
		"warrior": [["Длинный меч","main_hand"],["Кольчуга","armor"],["Деревянный щит","off_hand"]],
		"mage": [["Посох","main_hand"],["Мантия","armor"],["Магический фокус","amulet"]],
		"rogue": [["Кинжал","main_hand"],["Кожаный доспех","armor"],["Отмычки",""]],
		"cleric": [["Булава","main_hand"],["Кольчуга","armor"],["Священный символ","amulet"]],
		"ranger": [["Короткий лук","main_hand"],["Кожаный доспех","armor"],["Стрелы","",20]],
		"paladin": [["Длинный меч","main_hand"],["Кольчуга","armor"],["Щит","off_hand"]]
	}
	for item in kits.get(class_id, []):
		var slot: String = item[1]
		var id := add_item(data, item[0], slot, int(item[2]) if item.size() > 2 else 1)
		if not slot.is_empty():
			equip(data, id, slot)
	var boots := add_item(data, "Дорожные сапоги", "feet")
	equip(data, boots, "feet")
	add_item(data, "Рюкзак", "")
	add_item(data, "Зелье лечения", "", 2)
	# Suggested initial combat values, editable independent of equipment.
	if class_id in ["warrior","paladin"]:
		data["ac"] = 18
	elif class_id == "cleric":
		data["ac"] = 16
	elif class_id in ["rogue","ranger"]:
		data["ac"] = maxi(0, 11 + dexterity)
	else:
		data["ac"] = maxi(0, 10 + dexterity)
	return data

static func from_profile(profile: Dictionary) -> Dictionary:
	var result:=clean(profile.get("inventory",{}))
	if result.is_empty():
		result=starting(str(profile.get("class","warrior")),profile.get("attributes",{}),str(profile.get("race","human")),false)
		result["hp"]=clampi(int(profile.get("max_hp",10))-int(profile.get("advance",{}).get("hp_bonus",0)),1,9999)
		result["ac"]=clampi(int(profile.get("ac",10)),0,100)
		result["speed"]=clampi(int(profile.get("speed",30)),0,300)
	return result
