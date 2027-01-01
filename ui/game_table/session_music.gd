extends HBoxContainer
## Session-only playback. No changes to the menu/lobby AudioManager.
const MAX_BYTES := 12 * 1024 * 1024
const SETTINGS := "user://session_music.cfg"
const MUSIC_DIR := "res://assets/audio/music"
var master := false
var offline := false
var player: AudioStreamPlayer
var track_label: Label
var dialog: AcceptDialog
var picker: ItemList
var repeat_box: CheckBox
var shared_volume: HSlider
var personal_volume: HSlider
var message: Label
var paths: Array[String] = []
var personal := 0.85
var shared := 1.0

func setup(is_master: bool,is_offline: bool) -> void:
	master = is_master
	offline = is_offline
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK:
		personal = clampf(float(cfg.get_value("audio","volume",0.85)),0.0,1.0)
	player = AudioStreamPlayer.new()
	if AudioServer.get_bus_index("Music") >= 0:
		player.bus = &"Music"
	add_child(player)
	player.finished.connect(func(): track_label.text = "Музыка: тишина")
	# If the original manager exposes no stop method, stop its menu/lobby
	# streams by their resource paths without affecting settings or SFX.
	if AudioManager.has_method("stop_music"):
		AudioManager.call("stop_music")
	else:
		_stop_menu_streams(AudioManager)
	track_label = Label.new()
	track_label.text = "Музыка: тишина"
	track_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	track_label.custom_minimum_size.x = 100
	track_label.size_flags_horizontal = SIZE_EXPAND_FILL
	add_child(track_label)
	if master:
		var b := Button.new()
		b.text = "♫  Музыка"
		b.custom_minimum_size = Vector2(116,44)
		add_child(b)
		b.pressed.connect(_open)
	else:
		var b := Button.new()
		b.text = "♫  Громкость"
		add_child(b)
		b.pressed.connect(_open)
	if not offline:
		NetworkManager.session_music_changed.connect(_changed)
		_changed()

func _stop_menu_streams(node: Node) -> void:
	for child in node.get_children():
		if child is AudioStreamPlayer and child.stream != null:
			var path: String = child.stream.resource_path.to_lower()
			if "/menu/" in path or "/lobby/" in path:
				child.stop()
		_stop_menu_streams(child)

func _scan(folder: String,depth: int = 0) -> void:
	if depth>5 or paths.size()>=300:
		return
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for name in dir.get_files():
		if name.to_lower().ends_with(".mp3") and paths.size()<300:
			paths.append(folder.path_join(name))
	for name in dir.get_directories():
		if not name.begins_with(".") and name.to_lower() not in ["menu","lobby"]:
			_scan(folder.path_join(name),depth+1)

func _open() -> void:
	if dialog == null:
		dialog = AcceptDialog.new()
		dialog.title = "Музыка приключения" if master else "Моя громкость"
		dialog.ok_button_text = "Закрыть"
		add_child(dialog)
		var col := VBoxContainer.new()
		col.custom_minimum_size = Vector2(420,0)
		dialog.add_child(col)
		if master:
			var lbl := Label.new()
			lbl.text = "Библиотека фоновой музыки (MP3)"
			col.add_child(lbl)
			picker = ItemList.new()
			picker.custom_minimum_size = Vector2(420,170)
			col.add_child(picker)
			var row := HBoxContainer.new()
			col.add_child(row)
			_button(row,"Включить",_play_selected)
			_button(row,"Добавить MP3…",_choose_file)
			_button(row,"Остановить",_stop)
			repeat_box = CheckBox.new()
			repeat_box.text = "Повторять выбранную композицию"
			repeat_box.button_pressed = true
			col.add_child(repeat_box)
			shared_volume = _slider(col,"Громкость для отряда (при включении)",1.0)
		personal_volume = _slider(col,"Моя громкость (только на этом ПК)",personal)
		personal_volume.value_changed.connect(_personal_changed)
		message = Label.new()
		message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(message)
	if master:
		var imported := paths.filter(func(path: String): return not path.begins_with("res://"))
		paths.clear()
		_scan(MUSIC_DIR)
		paths.append_array(imported)
		paths.sort()
		_relist()
		message.text = "Выберите трек. Свой MP3 — до 12 МБ. Отряд получит композицию автоматически."
	dialog.popup_centered()

func _button(parent: Control,title: String,action: Callable) -> void:
	var b := Button.new()
	b.text = title
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(b)
	b.pressed.connect(action)

func _slider(parent: Control,title: String,value: float) -> HSlider:
	var lbl := Label.new()
	lbl.text = title
	parent.add_child(lbl)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.value = value
	parent.add_child(slider)
	return slider

func _relist() -> void:
	picker.clear()
	for path in paths:
		var index := picker.add_item(path.get_file().get_basename())
		picker.set_item_tooltip(index,path)
	if not paths.is_empty():
		picker.select(0)

func _choose_file() -> void:
	var file := FileDialog.new()
	file.title = "Выберите локальный MP3"
	file.access = FileDialog.ACCESS_FILESYSTEM
	file.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	file.filters = PackedStringArray(["*.mp3 ; MP3"])
	add_child(file)
	file.file_selected.connect(func(path: String):
		if not paths.has(path):
			paths.append(path)
		_relist()
		picker.select(paths.find(path))
		file.queue_free())
	file.canceled.connect(file.queue_free)
	file.popup_centered_ratio(0.75)

func _play_selected() -> void:
	var selected := picker.get_selected_items()
	if selected.is_empty():
		message.text = "Сначала выберите или добавьте MP3."
		return
	var path := paths[selected[0]]
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null:
		message.text = "Не удалось открыть файл."
		return
	if file.get_length()<=0 or file.get_length()>MAX_BYTES:
		message.text = "Файл пуст или больше 12 МБ."
		return
	var data := file.get_buffer(file.get_length())
	var title := path.get_file().get_basename().left(80)
	var repeat := repeat_box.button_pressed
	var level := shared_volume.value
	var stream := AudioStreamMP3.load_from_buffer(data)
	if stream == null or stream.get_length()<=0.0:
		message.text = "Godot не смог прочитать этот MP3."
		return
	if offline:
		_play(data,{"title":title,"repeat":repeat,"level":level,"offset":0.0})
	elif not NetworkManager.set_session_music(title,data,repeat,level):
		message.text = "Воспроизведение недоступно."
		return
	message.text = "Включено: " + title + (" • отправляется участникам" if not offline else "")

func _changed() -> void:
	if NetworkManager.music_info.is_empty():
		player.stop()
		player.stream = null
		track_label.text = "Музыка: тишина"
	else:
		_play(NetworkManager.music_bytes,NetworkManager.music_info)

func _play(data: PackedByteArray,info: Dictionary) -> void:
	var stream := AudioStreamMP3.load_from_buffer(data)
	if stream == null:
		return
	stream.loop = bool(info.get("repeat",true))
	player.stop()
	player.stream = stream
	shared = clampf(float(info.get("level",1.0)),0.0,1.0)
	_apply_gain()
	var offset := maxf(0.0,float(info.get("offset",0.0)))
	if stream.loop:
		offset = fmod(offset,maxf(0.01,stream.get_length()))
	if offset<stream.get_length():
		player.play(offset)
	track_label.text = "♫ " + str(info.get("title","Музыка"))
	track_label.tooltip_text = track_label.text

func _stop() -> void:
	if offline:
		player.stop()
		player.stream = null
		track_label.text = "Музыка: тишина"
	else:
		NetworkManager.stop_session_music()
	message.text = "Музыка остановлена."

func _personal_changed(value: float) -> void:
	personal = value
	_apply_gain()
	var cfg := ConfigFile.new()
	cfg.set_value("audio","volume",personal)
	cfg.save(SETTINGS)

func _apply_gain() -> void:
	player.volume_db = -80.0 if personal*shared<=0.0 else linear_to_db(personal*shared)
