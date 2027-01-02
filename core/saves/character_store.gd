extends RefCounted
## Local character collection. A custom image is embedded as PNG bytes.
const Skills = preload("res://core/characters/character_skills.gd")
const Progress = preload("res://core/characters/character_progress.gd")
const Inventory = preload("res://core/characters/character_inventory.gd")
const DIRECTORY := "user://characters"
const VERSION := 1
const KEYS: Array[String] = ["strength","dexterity","constitution","intelligence","wisdom","charisma"]
const RACES: Array[String] = ["human","elf","dwarf","halfling","half_orc"]
const CLASSES: Array[String] = ["warrior","mage","rogue","cleric","ranger","paladin"]
const GENDERS: Array[String] = ["male","female"]

static func valid_id(id: String) -> bool:
	if id.length() != 32:
		return false
	for c in id:
		if not "0123456789abcdef".contains(c):
			return false
	return true

static func validate(data: Dictionary) -> bool:
	var name_value: String = str(data.get("name","")).strip_edges()
	if name_value.is_empty() or name_value.length() > 32:
		return false
	if not RACES.has(str(data.get("race",""))) or not CLASSES.has(str(data.get("class",""))) or not GENDERS.has(str(data.get("gender",""))):
		return false
	var mode: String = str(data.get("attribute_method",""))
	if mode not in ["manual","ritual"]:
		return false
	var raw: Variant = data.get("attributes",{})
	if not raw is Dictionary or raw.size() != 6:
		return false
	var minimum := 1 if mode == "manual" else 3
	var maximum := 30 if mode == "manual" else 18
	for key in KEYS:
		var value: Variant = raw.get(key)
		if typeof(value) != TYPE_INT or int(value) < minimum or int(value) > maximum:
			return false
	if data.has("inventory") and not Inventory.validate(data["inventory"]):
		return false
	if data.has("progress") and (not data.has("inventory") or not Progress.valid(data["progress"], int(data["inventory"]["hp"]))):
		return false
	if data.has("skills") and not Skills.valid(data["skills"]):
		return false
	return str(data.get("backstory","")).length() <= 20000

static func save_character(data: Dictionary, existing_id: String = "") -> Dictionary:
	if not validate(data):
		return {"error": ERR_INVALID_DATA}
	var error := DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY))
	if error != OK and error != ERR_ALREADY_EXISTS:
		return {"error": error}
	var id := existing_id
	if id.is_empty():
		id = Crypto.new().generate_random_bytes(16).hex_encode()
		if not valid_id(id):
			return {"error": ERR_CANT_CREATE}
	elif not valid_id(id):
		return {"error": ERR_INVALID_PARAMETER}
	var config := ConfigFile.new()
	config.set_value("meta","version",VERSION)
	config.set_value("meta","id",id)
	config.set_value("meta","updated",int(Time.get_unix_time_from_system()))
	for key in ["name","race","class","gender","attribute_method","attributes","backstory"]:
		config.set_value("character",key,data[key])
	if data.has("inventory"):
		config.set_value("character","inventory",data["inventory"])
	if data.has("progress"):
		config.set_value("character","progress",data["progress"])
	elif not existing_id.is_empty() and data.has("inventory"):
		var previous := load_character(existing_id)
		if previous.has("progress"):
			config.set_value("character","progress",Progress.adapted(previous["progress"],int(data["inventory"]["hp"])))
	if data.has("skills"):
		config.set_value("character","skills",data["skills"])
	elif not existing_id.is_empty():
		var prior := load_character(existing_id)
		if prior.has("skills"):
			config.set_value("character","skills",prior["skills"])
	var texture: Texture2D = data.get("portrait_texture")
	var custom: bool = bool(data.get("custom_portrait",false))
	config.set_value("portrait","custom",custom)
	config.set_value("portrait","path",str(data.get("portrait_path","")) if not custom else "")
	if custom and texture != null:
		var image := texture.get_image()
		if image == null or image.is_empty():
			return {"error": ERR_INVALID_DATA}
		var png := image.save_png_to_buffer()
		if png.is_empty() or png.size() > 4 * 1024 * 1024:
			return {"error": ERR_INVALID_DATA}
		config.set_value("portrait","png",png)

	error = _write_config(config,id)
	return {"error": error, "id": id} if error == OK else {"error": error}

static func _write_config(config: ConfigFile, id: String) -> Error:
	var target := DIRECTORY.path_join(id + ".cfg")
	var temporary := target + ".tmp"
	var error := config.save(temporary)
	if error != OK:
		return error
	error = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(target))
	if error != OK:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(temporary))
		return error
	return OK

static func load_character(id: String) -> Dictionary:
	if not valid_id(id):
		return {}
	var path := DIRECTORY.path_join(id + ".cfg")
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		return {}
	var length := file.get_length()
	file.close()
	if length > 16 * 1024 * 1024:
		return {}
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return {}
	if config.get_value("meta","version",0) != VERSION or config.get_value("meta","id","") != id:
		return {}
	var data: Dictionary = {"id":id}
	for key in ["name","race","class","gender","attribute_method","attributes","backstory"]:
		data[key] = config.get_value("character",key,"")
	if config.has_section_key("character","inventory"):
		data["inventory"] = config.get_value("character","inventory")
	if config.has_section_key("character","progress"):
		data["progress"] = config.get_value("character","progress")
	if config.has_section_key("character","skills"):
		data["skills"] = config.get_value("character","skills")
	if not validate(data):
		return {}
	data["updated"] = int(config.get_value("meta","updated",0))
	data["custom_portrait"] = bool(config.get_value("portrait","custom",false))
	data["portrait_path"] = str(config.get_value("portrait","path",""))
	var png: Variant = config.get_value("portrait","png",PackedByteArray())
	data["portrait_png"] = png if png is PackedByteArray and png.size() <= 4 * 1024 * 1024 else PackedByteArray()
	return data

static func list_characters() -> Array[Dictionary]:
	var list: Array[Dictionary] = []
	var directory := DirAccess.open(DIRECTORY)
	if directory == null:
		return list
	for filename in directory.get_files():
		if filename.get_extension() != "cfg":
			continue
		var data := load_character(filename.get_basename())
		if not data.is_empty():
			# Do not retain image buffers in the selection list.
			list.append({"id":data["id"],"name":data["name"],"race":data["race"],"class":data["class"],"updated":data["updated"]})
	list.sort_custom(func(a: Dictionary,b: Dictionary): return int(a["updated"]) > int(b["updated"]))
	return list

## Resolve a legacy hero without changing the saved file until a real edit.
static func inventory_for(data: Dictionary) -> Dictionary:
	if data.has("inventory"):
		return data["inventory"].duplicate(true)
	return Inventory.starting(str(data["class"]), data["attributes"], str(data["race"]), data["attribute_method"] == "manual")

## Change gameplay progress without re-encoding portraits or overwriting equipment.
static func update_progress(id: String, progress: Dictionary) -> Error:
	var saved := load_character(id)
	if saved.is_empty():
		return ERR_FILE_NOT_FOUND
	var inventory := inventory_for(saved)
	if not Progress.valid(progress, int(inventory["hp"])):
		return ERR_INVALID_DATA
	var config := ConfigFile.new()
	var error := config.load(DIRECTORY.path_join(id + ".cfg"))
	if error != OK:
		return error
	if not config.has_section_key("character","inventory"):
		config.set_value("character","inventory",inventory)
	config.set_value("character","progress",progress)
	config.set_value("meta","updated",int(Time.get_unix_time_from_system()))
	return _write_config(config,id)

static func update_skills(id: String, ranks: Dictionary) -> Error:
	if not Skills.valid(ranks):
		return ERR_INVALID_DATA
	if load_character(id).is_empty():
		return ERR_FILE_NOT_FOUND
	var config := ConfigFile.new()
	var error := config.load(DIRECTORY.path_join(id + ".cfg"))
	if error != OK:
		return error
	config.set_value("character","skills",ranks)
	config.set_value("meta","updated",int(Time.get_unix_time_from_system()))
	return _write_config(config,id)


## Atomically store backpack and progression together, preserving portrait, notes and skills.
static func update_inventory(id: String,inventory: Dictionary,progress: Dictionary) -> Error:
	if not valid_id(id) or not Inventory.validate(inventory) or not Progress.valid(progress,int(inventory["hp"])): return ERR_INVALID_DATA
	var config:=ConfigFile.new()
	var error:=config.load(DIRECTORY.path_join(id+".cfg"))
	if error!=OK: return error
	if config.get_value("meta","version",0)!=VERSION or config.get_value("meta","id","")!=id: return ERR_INVALID_DATA
	config.set_value("character","inventory",inventory)
	config.set_value("character","progress",progress)
	config.set_value("meta","updated",int(Time.get_unix_time_from_system()))
	return _write_config(config,id)
