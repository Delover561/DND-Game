extends RefCounted
## Host-local checkpoints. Typed Variant data (no objects), integrity check, no RPC access.
const World = preload("res://core/session/world_model.gd")
const Rest = preload("res://core/session/rest_model.gd")
const Store = preload("res://core/saves/character_store.gd")
const DIRECTORY := "user://campaigns"
const PREVIEW_DIRECTORY := "user://campaign_previews"
const VERSION := 1
const MAX_BYTES := 8 * 1024 * 1024
const MAX_SLOTS := 50

static func folder(preview: bool = false) -> String:
	return PREVIEW_DIRECTORY if preview else DIRECTORY

static func path_for(id: String, preview: bool = false) -> String:
	return folder(preview).path_join(id+".campaign") if Store.valid_id(id) else ""

static func failure(message: String) -> Dictionary:
	return {"ok":false,"message":message}

static func members(players: Dictionary) -> Dictionary:
	var result: Dictionary={}
	for peer in players:
		if int(peer)<=1: continue
		var cid:=str(players[peer].get("character",{}).get("id",""))
		if not Store.valid_id(cid) or cid in result.values(): return {}
		result[int(peer)]=cid
	return result

static func _paths(preview: bool) -> Array[String]:
	var result: Array[String]=[]
	var dir:=DirAccess.open(folder(preview))
	if dir==null: return result
	for filename in dir.get_files():
		if filename.ends_with(".campaign") and Store.valid_id(filename.get_basename()): result.append(filename.get_basename())
	return result

static func _sha(data: PackedByteArray) -> PackedByteArray:
	var hash:=HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	return hash.finish()

static func _valid_state(state: Variant, roster: Variant) -> bool:
	if not state is Dictionary or not roster is Dictionary or roster.is_empty() or roster.size()>7: return false
	if not state.get("width") is int or not state.get("height") is int or World.dimensions(state)!=Vector2i(state["width"],state["height"]): return false
	if not state.get("clock") is int or state["clock"]<0: return false
	if not state.get("journal") is Array or not state.get("quests") is Array or not state.get("fog") is Dictionary or not state.get("spawns") is Dictionary: return false
	if not state.get("entities") is Dictionary or state["entities"].size()>World.MAX_ENTITIES: return false
	if state.has("combat") or state.has("npc_sessions"): return false
	var seen: Dictionary={}
	for peer in roster:
		if not peer is int or peer<=1 or not roster[peer] is String or not Store.valid_id(roster[peer]) or roster[peer] in seen: return false
		seen[roster[peer]]=true
		var hero: Variant=state["entities"].get("hero_%d"%peer)
		if not hero is Dictionary or not hero.get("player",false) or hero.get("owner")!=peer: return false
	for id in state["entities"]:
		var e: Variant=state["entities"][id]
		if not id is String or not e is Dictionary or not e.get("asset") is String or not World.CATALOG.has(e["asset"]): return false
		if not e.get("cell") is Vector2i or not World.valid_cell(e["cell"],state) or not e.get("footprint") is Vector2i: return false
		var extent: Vector2i=e["footprint"]
		if extent.x<1 or extent.y<1 or extent.x>World.MAX_FOOTPRINT or extent.y>World.MAX_FOOTPRINT: return false
		if not e.get("name") is String or not e.get("kind") is String or not e.get("hidden") is bool or not e.get("owner") is int or not e.get("player") is bool: return false
		for key in ["hp","max_hp","ac","rotation","facing"]:
			if not e.get(key) is int: return false
		if e["player"] and (not roster.has(e["owner"]) or id!="hero_%d"%e["owner"]): return false
		if e.has("chest") and (not e["chest"] is Dictionary or not e["chest"].get("attempted",{}) is Dictionary): return false
	return true

static func read(id: String,preview: bool = false) -> Dictionary:
	var path:=path_for(id,preview)
	if path.is_empty(): return failure("Некорректный ID сохранения.")
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null: return failure("Сохранение не найдено.")
	var length:=file.get_length()
	if length<=36 or length>MAX_BYTES+36: return failure("Неверный размер сохранения.")
	if file.get_buffer(4)!=PackedByteArray([68,78,68,49]): return failure("Неизвестный формат сохранения.")
	var digest:=file.get_buffer(32)
	var data:=file.get_buffer(length-36)
	file.close()
	if digest!=_sha(data): return failure("Сохранение повреждено.")
	var raw: Variant=bytes_to_var(data)
	if not raw is Dictionary or raw.get("version")!=VERSION or raw.get("id")!=id or not raw.get("name") is String or not raw.get("saved_at") is int or not _valid_state(raw.get("world"),raw.get("roster")):
		return failure("Несовместимое или повреждённое сохранение.")
	raw["ok"]=true
	return raw

static func list_saves(preview: bool=false) -> Array[Dictionary]:
	var result: Array[Dictionary]=[]
	for id in _paths(preview):
		var data:=read(id,preview)
		if not data.get("ok",false):
			result.append({"id":id,"name":"Повреждённое сохранение","saved_at":0,"valid":false})
			continue
		var names: Array[String]=[]
		for peer in data["roster"]: names.append(str(data["world"]["entities"]["hero_%d"%peer]["name"]))
		result.append({"id":id,"name":data["name"],"saved_at":data["saved_at"],"valid":true,"names":names,"clock":Rest.clock_text(data["world"])})
	result.sort_custom(func(a,b): return int(a["saved_at"])>int(b["saved_at"]))
	return result

static func save(state: Dictionary,roster: Dictionary,name_value: String,id: String="",preview: bool=false) -> Dictionary:
	if state.get("combat",{}).get("active",false): return failure("Сохранение доступно после завершения боя.")
	var title:=name_value.strip_edges().replace("\n"," ").replace("\r"," ").left(64)
	if title.is_empty(): return failure("Введите название кампании.")
	if id.is_empty():
		if _paths(preview).size()>=MAX_SLOTS: return failure("Достигнут лимит сохранений (50). Перезапишите существующее.")
		id=Crypto.new().generate_random_bytes(16).hex_encode()
	elif not read(id,preview).get("ok",false): return failure("Выбранное сохранение отсутствует или повреждено.")
	var world:=state.duplicate(true)
	for key in ["combat","npc_sessions","last_roll","party"]: world.erase(key)
	for e in world.get("entities",{}).values():
		for key in ["route","route_start","offline"]: e.erase(key)
	if not _valid_state(world,roster): return failure("Не удалось проверить состояние кампании.")
	var payload:=var_to_bytes({"version":VERSION,"id":id,"name":title,"saved_at":int(Time.get_unix_time_from_system()),"world":world,"roster":roster.duplicate()})
	if payload.size()>MAX_BYTES: return failure("Сохранение превышает 8 МБ.")
	var error:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder(preview)))
	if error!=OK and error!=ERR_ALREADY_EXISTS: return failure("Не удалось создать папку сохранений.")
	var path:=path_for(id,preview)
	var file:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file==null: return failure("Не удалось записать сохранение.")
	file.store_buffer(PackedByteArray([68,78,68,49]))
	file.store_buffer(_sha(payload))
	file.store_buffer(payload)
	file.flush()
	error=file.get_error()
	file.close()
	if error!=OK: return failure("Ошибка записи сохранения.")
	error=DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))
	if error!=OK: return failure("Не удалось заменить сохранение; предыдущий файл не удалён.")
	return {"ok":true,"id":id,"name":title,"message":"Кампания сохранена."}

static func restore(id: String,current: Dictionary,preview: bool=false) -> Dictionary:
	var data:=read(id,preview)
	if not data.get("ok",false): return data
	var old: Dictionary=data["roster"]
	if current.size()!=old.size(): return failure("Для продолжения нужен тот же состав персонажей.")
	var peer_map: Dictionary={}
	for peer in old:
		var found: Variant=current.find_key(old[peer])
		if found==null: return failure("Выберите тех же персонажей, что и при сохранении кампании.")
		peer_map[peer]=found
	var world: Dictionary=data["world"].duplicate(true)
	var entities: Dictionary={}
	for key in world["entities"]:
		var e: Dictionary=world["entities"][key]
		var next_id: String=key
		if e["player"]:
			e["owner"]=peer_map[e["owner"]]
			next_id="hero_%d"%e["owner"]
		if e.has("chest"):
			var attempted: Dictionary={}
			for peer in e["chest"].get("attempted",{}):
				if peer_map.has(peer): attempted[peer_map[peer]]=true
			e["chest"]["attempted"]=attempted
		entities[next_id]=e
	world["entities"]=entities
	World.append_log(world,"Мастер продолжил кампанию «%s»."%data["name"])
	return {"ok":true,"world":world,"id":id,"name":data["name"]}
