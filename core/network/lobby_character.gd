extends RefCounted
## Compact, bounded character summary. Never transmits file paths or full saves.
const Inventory = preload("res://core/characters/character_inventory.gd")
const Actions = preload("res://core/characters/inventory_actions.gd")
const Store = preload("res://core/saves/character_store.gd")
const Progress = preload("res://core/characters/character_progress.gd")
const RACES := {"human":"Человек","elf":"Эльф","dwarf":"Дварф","halfling":"Полурослик","half_orc":"Полуорк"}
const CLASSES := {"warrior":"Воин","mage":"Маг","rogue":"Плут","cleric":"Жрец","ranger":"Следопыт","paladin":"Паладин"}
const TITLES := ["Сила","Ловкость","Телосложение","Интеллект","Мудрость","Харизма"]
const MAX_PORTRAIT := 65536
const THUMB_SIZE := 96

static func from_save(id: String) -> Dictionary:
	var data := Store.load_character(id)
	if data.is_empty():
		return {}
	var stats := Store.inventory_for(data)
	var progress := Progress.adapted(data.get("progress",{}),int(stats["hp"]))
	var image: Image
	if bool(data.get("custom_portrait",false)):
		image = Image.new()
		if image.load_png_from_buffer(data["portrait_png"]) != OK:
			image = null
	else:
		var path := str(data.get("portrait_path",""))
		if path.begins_with("res://assets/characters/portraits/") and ResourceLoader.exists(path):
			var texture := load(path) as Texture2D
			if texture != null:
				image = texture.get_image()
	var thumb := PackedByteArray()
	if image != null and not image.is_empty():
		var scale_value := minf(float(THUMB_SIZE)/image.get_width(),float(THUMB_SIZE)/image.get_height())
		image.resize(maxi(1,roundi(image.get_width()*scale_value)),maxi(1,roundi(image.get_height()*scale_value)),Image.INTERPOLATE_LANCZOS)
		image.convert(Image.FORMAT_RGBA8)
		thumb = image.save_png_to_buffer()
		if thumb.size() > MAX_PORTRAIT:
			thumb = PackedByteArray()
	return clean({"id":id,"name":data["name"],"race":data["race"],"class":data["class"],"level":Progress.actual(progress),"advance":progress["advance"],"recovery":progress["recovery"],"xp":int(progress["xp"]),"attributes":Progress.attributes(data["attributes"],progress),"hp":progress["hp"],"max_hp":int(stats["hp"])+int(progress["advance"]["hp_bonus"]),"ac":stats["ac"],"speed":stats["speed"],"inventory":Actions.persistent(stats),"portrait":thumb})

static func _valid_int(value: Variant, low: int, high: int) -> bool:
	return typeof(value) == TYPE_INT and int(value) >= low and int(value) <= high

static func _safe_thumb(bytes: Variant) -> PackedByteArray:
	if not bytes is PackedByteArray or bytes.size() < 33 or bytes.size() > MAX_PORTRAIT:
		return PackedByteArray()
	# Check the PNG signature and IHDR dimensions before decoding remote data.
	if bytes.slice(0,8) != PackedByteArray([137,80,78,71,13,10,26,10]) or bytes.slice(12,16) != PackedByteArray([73,72,68,82]):
		return PackedByteArray()
	var width: int = (int(bytes[16]) << 24) | (int(bytes[17]) << 16) | (int(bytes[18]) << 8) | int(bytes[19])
	var height: int = (int(bytes[20]) << 24) | (int(bytes[21]) << 16) | (int(bytes[22]) << 8) | int(bytes[23])
	if width < 1 or width > THUMB_SIZE or height < 1 or height > THUMB_SIZE:
		return PackedByteArray()
	return bytes

static func clean(raw: Variant) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var id: Variant = raw.get("id")
	var name_value: Variant = raw.get("name")
	var race: Variant = raw.get("race")
	var cls: Variant = raw.get("class")
	if not id is String or not Store.valid_id(id) or not name_value is String or name_value.strip_edges().is_empty() or name_value.length() > 32:
		return {}
	if not race is String or not RACES.has(race) or not cls is String or not CLASSES.has(cls):
		return {}
	if not _valid_int(raw.get("level"),1,20) or not _valid_int(raw.get("max_hp"),1,9999) or not _valid_int(raw.get("hp"),0,int(raw["max_hp"])) or not _valid_int(raw.get("ac"),0,100) or not _valid_int(raw.get("speed"),0,300):
		return {}
	var attributes: Variant = raw.get("attributes")
	if not attributes is Dictionary or attributes.size() != 6:
		return {}
	var safe_attrs: Dictionary = {}
	for key in Store.KEYS:
		if not _valid_int(attributes.get(key),1,30):
			return {}
		safe_attrs[key] = attributes[key]
	var xp: Variant=raw.get("xp",Progress.threshold(int(raw["level"])))
	if not _valid_int(xp,0,Progress.MAX_XP): return {}
	var inventory:=Inventory.clean(raw.get("inventory",{}))
	if raw.has("inventory") and inventory.is_empty(): return {}
	var advance:=Progress.advance(raw,Progress.level_for(int(xp)))
	if not inventory.is_empty() and (int(inventory["hp"])+int(advance["hp_bonus"])!=int(raw["max_hp"]) or inventory["ac"]!=raw["ac"] or inventory["speed"]!=raw["speed"]): return {}
	var result: Dictionary={"id":id,"name":name_value.strip_edges(),"race":race,"class":cls,"level":int(Progress.advance(raw,Progress.level_for(int(xp)))["level"]),"advance":Progress.advance(raw,Progress.level_for(int(xp))),"xp":xp,"attributes":safe_attrs,"hp":raw["hp"],"max_hp":raw["max_hp"],"ac":raw["ac"],"speed":raw["speed"],"portrait":_safe_thumb(raw.get("portrait"))}
	result["recovery"]=Progress.recovery(raw,int(advance["level"]))
	result["inventory"]=Actions.persistent(inventory if not inventory.is_empty() else Inventory.from_profile(result))
	return result

static func texture_for(profile: Dictionary) -> Texture2D:
	var bytes := _safe_thumb(profile.get("portrait"))
	if bytes.is_empty():
		return null
	var image := Image.new()
	if image.load_png_from_buffer(bytes) != OK or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)
