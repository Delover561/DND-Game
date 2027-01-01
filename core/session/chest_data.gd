extends RefCounted
## Pure chest data; only authority may mutate it.
const ASSETS := ["chest","iron_chest","lockbox"]
const KINDS := {"gold":"Золото","potion":"Зелье","weapon":"Оружие","armor":"Доспех","scroll":"Свиток","misc":"Предмет"}
const MAX_STACKS := 30

static func empty() -> Dictionary:
	return {"locked":false,"opened":false,"dc":12,"items":{},"attempted":{}}

static func clean(raw: Variant) -> Dictionary:
	var data := empty()
	if not raw is Dictionary:
		return data
	data["locked"] = raw.get("locked",false)==true
	data["opened"] = not data["locked"] and raw.get("opened",false)==true
	if raw.get("dc") is int:
		data["dc"] = clampi(raw["dc"],1,30)
	var stacks: Variant = raw.get("items",{})
	if stacks is Dictionary:
		for id in stacks:
			if data["items"].size()>=MAX_STACKS:
				break
			if not id is String or id.length()>64 or id.is_empty():
				continue
			var item := clean_item(stacks[id])
			if not item.is_empty():
				data["items"][id] = item
	# Attempts belong to a live session, aren't reused after loading a map.
	return data

static func clean_item(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var kind: Variant = raw.get("kind")
	var title: Variant = raw.get("name")
	var qty: Variant = raw.get("qty")
	if not kind is String or not KINDS.has(kind) or not title is String or not qty is int:
		return {}
	title = title.strip_edges()
	if kind=="gold":
		title = "Золотые монеты"
	if title.is_empty() or title.length()>60 or qty<1 or qty>(999999 if kind=="gold" else 999):
		return {}
	return {"kind":kind,"name":title,"qty":qty}

static func add(stacks: Dictionary,item: Dictionary,limit: int = MAX_STACKS) -> bool:
	var clean_stack := clean_item(item)
	if clean_stack.is_empty():
		return false
	for id in stacks:
		var old: Dictionary = stacks[id]
		if old["name"]==clean_stack["name"] and old["kind"]==clean_stack["kind"]:
			var sum: int = int(old["qty"])+int(clean_stack["qty"])
			if sum>(999999 if old["kind"]=="gold" else 999):
				return false
			old["qty"] = sum
			return true
	if stacks.size()>=limit:
		return false
	stacks[Crypto.new().generate_random_bytes(12).hex_encode()] = clean_stack
	return true

static func view(data: Dictionary,actor: int,allow_contents: bool) -> Dictionary:
	return {"locked":data.get("locked",false),"opened":data.get("opened",false),"dc":data.get("dc",12),
		"can_pick":not data.get("attempted",{}).has(actor),
		"items":data.get("items",{}).duplicate(true) if allow_contents and data.get("opened",false) else {}}
