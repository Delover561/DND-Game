extends RefCounted
const DIRECTORY := "user://character_notes"

static func path(key: String) -> String:
	return DIRECTORY.path_join(key.sha256_text()+".cfg")

static func read(key: String) -> Array:
	var cfg:=ConfigFile.new()
	if cfg.load(path(key))!=OK: return []
	var values: Variant=cfg.get_value("journal","entries",[])
	if not values is Array: return []
	var result: Array=[]
	for entry in values:
		if entry is Dictionary:
			result.append({"title":str(entry.get("title","Без названия")).left(96),"body":str(entry.get("body","")).left(30000)})
	return result

static func write(key: String,entries: Array) -> Error:
	var err:=DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIRECTORY))
	if err!=OK and err!=ERR_ALREADY_EXISTS: return err
	var cfg:=ConfigFile.new()
	cfg.set_value("journal","entries",entries)
	var target:=path(key)
	err=cfg.save(target+".tmp")
	if err!=OK: return err
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(target+".tmp"),ProjectSettings.globalize_path(target))
