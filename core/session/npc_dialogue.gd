extends RefCounted
## Private, bounded NPC dialogue graph. Nodes indexed 1–8; target 0 closes the conversation.
const MAX_NODES := 8
const MAX_OPTIONS := 3

static func blank() -> Dictionary:
	return {"text":"","options":[],"quest":"","description":""}

static func empty() -> Dictionary:
	var nodes: Array = []
	for i in range(MAX_NODES):
		nodes.append(blank())
	return {"enabled":false,"nodes":nodes,"issued":{}}

static func clean(raw: Variant) -> Dictionary:
	var data := empty()
	if not raw is Dictionary:
		return data
	data["enabled"] = bool(raw.get("enabled",false))
	var nodes: Variant = raw.get("nodes",[])
	if not nodes is Array:
		return data
	for i in range(mini(nodes.size(),MAX_NODES)):
		var n: Variant = nodes[i]
		if not n is Dictionary:
			continue
		var node := blank()
		node["text"] = str(n.get("text","")).strip_edges().left(800)
		node["quest"] = str(n.get("quest","")).strip_edges().left(96)
		node["description"] = str(n.get("description","")).strip_edges().left(480)
		var options: Variant = n.get("options",[])
		if options is Array:
			for k in range(mini(options.size(),MAX_OPTIONS)):
				var option: Variant = options[k]
				if option is Dictionary and option.get("next") is int and int(option["next"])>=0 and int(option["next"])<=MAX_NODES:
					var text := str(option.get("text","")).strip_edges().left(140)
					if not text.is_empty():
						node["options"].append({"text":text,"next":int(option["next"])})
		data["nodes"][i] = node
	if data["nodes"][0]["text"].is_empty():
		data["enabled"] = false
	return data

static func valid(data: Dictionary) -> bool:
	if not data.get("enabled",false):
		return true
	var nodes: Array = data["nodes"]
	for n in nodes:
		for option in n["options"]:
			var dest := int(option["next"])
			if dest>0 and str(nodes[dest-1]["text"]).is_empty():
				return false
	return not str(nodes[0]["text"]).is_empty()
