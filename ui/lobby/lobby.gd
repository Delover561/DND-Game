extends Control

const ReadinessBar = preload("res://ui/components/readiness_bar.gd")
const ReadinessSeal = preload("res://ui/components/readiness_seal.gd")

# Ordinary UI stays Ancient Gold. Only the two magical components are tinted.
const GOLD := Color("#e5c181")
const BACKGROUND := Color("#141510")
const PANEL := Color("#211c16")
const BORDER := Color("#937749")
const MUTED := Color("#b9a17c")
const EMPTY := Color("#8f8574")

var room_label: Label
var address_label: Label
var master_label: Label
var slots_label: Label
var progress_label: Label
var status_label: Label
var bar: Control
var rows_container: VBoxContainer
var slots: Array[Dictionary] = []
var start_button: Button
var ready_button: Button
var waiting_for_ready: bool = false
var requested_ready: bool = false
var request_timer: Timer

var crown_icon: Texture2D
var shield_icon: Texture2D
var empty_icon: Texture2D


func _ready() -> void:
	AudioManager.play_lobby_music()
	build_interface()
	NetworkManager.players_updated.connect(update_players)
	NetworkManager.connection_lost.connect(_on_connection_lost)
	InterfaceManager.theme_changed.connect(refresh_magic)
	if NetworkManager.is_host:
		NetworkManager.initialize_host()
	update_players()


func build_interface() -> void:
	var background := ColorRect.new()
	background.color = BACKGROUND
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	var frame := PanelContainer.new()
	frame.custom_minimum_size.x = 760
	frame.add_theme_stylebox_override("panel", make_style(BACKGROUND, BORDER, 1, 16, 10))
	center.add_child(frame)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	frame.add_child(content)

	var title := add_label(content, "ЗАЛ ПРИКЛЮЧЕНИЙ", 30, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	room_label = add_label(content, "", 18, MUTED)
	room_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	room_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	address_label = add_label(content, "", 13, MUTED)
	address_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	address_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_divider(content)

	crown_icon = make_icon("crown", 58)
	shield_icon = make_icon("shield", 25)
	empty_icon = make_icon("empty", 25)
	build_master_card(content)
	build_readiness(content)
	build_slots(content)
	build_actions(content)

	request_timer = Timer.new()
	request_timer.one_shot = true
	request_timer.wait_time = 3.0
	add_child(request_timer)
	request_timer.timeout.connect(_on_ready_timeout)


func build_master_card(content: Control) -> void:
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", make_style(PANEL, GOLD.darkened(0.22), 2, 12, 4))
	content.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	card.add_child(row)
	add_icon(row, crown_icon, Vector2(58, 60))
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 1)
	row.add_child(words)
	add_label(words, "МАСТЕР ИГРЫ", 13, MUTED)
	master_label = add_label(words, "", 24, GOLD)
	master_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var role := add_label(row, "Создатель комнаты", 14, MUTED)
	role.vertical_alignment = VERTICAL_ALIGNMENT_CENTER


func build_readiness(content: Control) -> void:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", 0)
	content.add_child(section)
	var title := add_label(section, "ГОТОВНОСТЬ ОТРЯДА", 16, GOLD)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bar = ReadinessBar.new()
	section.add_child(bar)
	progress_label = add_label(section, "", 15, GOLD)
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func build_slots(content: Control) -> void:
	var header := HBoxContainer.new()
	content.add_child(header)
	var title := add_label(header, "АВАНТЮРИСТЫ", 17, GOLD)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slots_label = add_label(header, "", 15, MUTED)
	rows_container = VBoxContainer.new()
	rows_container.add_theme_constant_override("separation", 3)
	content.add_child(rows_container)


func create_slot() -> Dictionary:
	var card := PanelContainer.new()
	card.custom_minimum_size.y = 38
	card.add_theme_stylebox_override("panel", make_style(PANEL, BORDER, 1, 10, 0))
	rows_container.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	card.add_child(row)
	var icon := add_icon(row, empty_icon, Vector2(26, 26))
	var nickname := add_label(row, "", 17, GOLD)
	nickname.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nickname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nickname.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var seal := ReadinessSeal.new()
	row.add_child(seal)
	var state := add_label(row, "", 15, MUTED)
	state.custom_minimum_size.x = 116
	state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	return {"card": card, "icon": icon, "nickname": nickname, "seal": seal, "state": state, "peer_id": 0}


func ensure_slots(count: int) -> void:
	while slots.size() > count:
		var old: Dictionary = slots.pop_back()
		rows_container.remove_child(old["card"])
		old["card"].queue_free()
	while slots.size() < count:
		slots.append(create_slot())


func build_actions(content: Control) -> void:
	add_divider(content)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	content.add_child(actions)
	var leave_button := make_button(actions, "Покинуть комнату")
	leave_button.pressed.connect(_on_leave)
	if NetworkManager.is_host:
		start_button = make_button(actions, "Начать приключение")
		start_button.disabled = true
		start_button.pressed.connect(_on_start_pressed)
	else:
		ready_button = make_button(actions, "Готов к приключению")
		ready_button.disabled = true
		ready_button.pressed.connect(_on_ready_pressed)
	status_label = add_label(content, "", 14, MUTED)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER


func update_players() -> void:
	room_label.text = NetworkManager.room_name if not NetworkManager.room_name.is_empty() else "Комната приключений"
	master_label.text = NetworkManager.master_name if not NetworkManager.master_name.is_empty() else "Мастер игры"

	var address := NetworkManager.server_address
	if NetworkManager.is_host:
		var addresses := NetworkManager.get_local_addresses()
		address = ", ".join(addresses) if not addresses.is_empty() else "127.0.0.1"
	address_label.text = "IP: %s    •    Порт: %d" % [address, NetworkManager.server_port]
	address_label.tooltip_text = address_label.text

	var adventurers: Array[int] = []
	for peer_id in NetworkManager.players:
		var player: Dictionary = NetworkManager.players[peer_id]
		if peer_id != 1 and player.get("role", "") == "player":
			adventurers.append(int(peer_id))
	# Keep existing rows stable and append new players. This avoids resetting
	# the animated seals when one participant changes readiness.
	var ordered: Array[int] = []
	for slot in slots:
		var old_id: int = slot["peer_id"]
		if adventurers.has(old_id):
			ordered.append(old_id)
	for peer_id in adventurers:
		if not ordered.has(peer_id):
			ordered.append(peer_id)

	ensure_slots(clampi(NetworkManager.room_max_players, 1, NetworkManager.MAX_PLAYERS))
	for index in range(slots.size()):
		var peer_id := ordered[index] if index < ordered.size() else 0
		update_slot(slots[index], peer_id)

	var total := NetworkManager.get_adventurer_count()
	var ready := NetworkManager.get_ready_count()
	slots_label.text = "%d / %d" % [total, NetworkManager.room_max_players]
	bar.set_progress(ready, total)
	if total == 0:
		progress_label.text = "0 / 0  •  Ожидание авантюристов"
	elif ready == total:
		progress_label.text = "%d / %d  •  Отряд готов к приключению" % [ready, total]
	else:
		progress_label.text = "%d / %d  •  Ожидание готовности" % [ready, total]

	refresh_magic()
	if start_button != null:
		start_button.disabled = not NetworkManager.can_start_adventure()
	if ready_button != null:
		var local_ready := NetworkManager.is_local_player_ready()
		if waiting_for_ready and local_ready == requested_ready:
			waiting_for_ready = false
			request_timer.stop()
			status_label.text = ""
		var local_id := NetworkManager.get_local_player_id()
		ready_button.disabled = waiting_for_ready or local_id <= 1 or not NetworkManager.players.has(local_id)
		ready_button.text = "Отменить готовность" if local_ready else "Готов к приключению"


func update_slot(slot: Dictionary, peer_id: int) -> void:
	var occupied := peer_id != 0
	var player: Dictionary = NetworkManager.players.get(peer_id, {})
	var is_ready := bool(player.get("ready", false))
	var nickname: Label = slot["nickname"]
	var state: Label = slot["state"]
	var icon: TextureRect = slot["icon"]
	var seal: Control = slot["seal"]
	if int(slot["peer_id"]) != peer_id:
		# A different occupant must not inherit the previous player's flash.
		seal.set_state(false, false, InterfaceManager.get_accent(), InterfaceManager.glow_intensity)
	slot["peer_id"] = peer_id
	if occupied:
		nickname.text = str(player.get("name", "Авантюрист"))
		if peer_id == NetworkManager.get_local_player_id():
			nickname.text += " (Вы)"
		nickname.add_theme_color_override("font_color", GOLD)
		icon.texture = shield_icon
		state.text = "Готов" if is_ready else "Не готов"
		state.add_theme_color_override("font_color", GOLD if is_ready else MUTED)
	else:
		nickname.text = "Свободное место"
		nickname.add_theme_color_override("font_color", EMPTY)
		icon.texture = empty_icon
		state.text = "Ожидание"
		state.add_theme_color_override("font_color", EMPTY)
	seal.set_state(occupied, is_ready, InterfaceManager.get_accent(), InterfaceManager.glow_intensity)


func refresh_magic() -> void:
	var accent := InterfaceManager.get_accent()
	var strength: float = InterfaceManager.glow_intensity
	bar.set_magic(accent, strength)
	for slot in slots:
		var peer_id: int = slot["peer_id"]
		var player: Dictionary = NetworkManager.players.get(peer_id, {})
		slot["seal"].set_state(peer_id != 0, bool(player.get("ready", false)), accent, strength)


func _on_ready_pressed() -> void:
	if waiting_for_ready:
		return
	requested_ready = not NetworkManager.is_local_player_ready()
	var error := NetworkManager.set_local_ready(requested_ready)
	if error != OK:
		status_label.text = "Не удалось изменить готовность"
		return
	waiting_for_ready = true
	ready_button.disabled = true
	request_timer.start()
	status_label.text = "Ожидание подтверждения сервера..."


func _on_ready_timeout() -> void:
	waiting_for_ready = false
	status_label.text = "Нет подтверждения сервера. Попробуйте снова."
	update_players()


func _on_start_pressed() -> void:
	if not NetworkManager.is_host or not NetworkManager.can_start_adventure():
		return
	# The game world does not exist yet. Do not change to a nonexistent scene.
	status_label.text = "Отряд готов! Игровая сцена будет подключена следующим этапом."


func _on_leave() -> void:
	NetworkManager.disconnect_game()
	get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")


func _on_connection_lost() -> void:
	NetworkManager.disconnect_message = (
		"Мастер покинул комнату или потерял соединение.\n"
		+ "Вы были возвращены в главное меню."
	)
	get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")


func add_label(parent: Control, value: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
	return label


func add_divider(parent: Control) -> void:
	var separator := ColorRect.new()
	separator.color = BORDER.darkened(0.25)
	separator.custom_minimum_size.y = 1
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(separator)


func make_style(fill: Color, outline: Color, border_width: int, horizontal: float, vertical: float) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = outline
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(4)
	style.content_margin_left = horizontal
	style.content_margin_right = horizontal
	style.content_margin_top = vertical
	style.content_margin_bottom = vertical
	return style


func make_button(parent: Control, title: String) -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size.y = 44
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 17)
	for property in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(property, GOLD)
	button.add_theme_color_override("font_disabled_color", GOLD.darkened(0.48))
	button.add_theme_stylebox_override("normal", make_style(Color("#30271c"), BORDER, 2, 12, 5))
	button.add_theme_stylebox_override("hover", make_style(Color("#51402a"), GOLD, 2, 12, 5))
	button.add_theme_stylebox_override("pressed", make_style(Color("#443522"), GOLD, 2, 12, 5))
	button.add_theme_stylebox_override("disabled", make_style(PANEL, BORDER.darkened(0.4), 2, 12, 5))
	var focus := make_style(Color.TRANSPARENT, GOLD, 1, 0, 0)
	button.add_theme_stylebox_override("focus", focus)
	parent.add_child(button)
	return button


func add_icon(parent: Control, texture: Texture2D, min_size: Vector2) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = texture
	rect.custom_minimum_size = min_size
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(rect)
	return rect


func make_icon(kind: String, pixel_size: int) -> Texture2D:
	var paths: String
	match kind:
		"crown":
			paths = """
			<path d="M32 2 58 16 54 46 32 62 10 46 6 16Z" fill="#30271c" stroke="#937749" stroke-width="2"/>
			<path d="M32 8 52 19 49 43 32 55 15 43 12 19Z" fill="none" stroke="#e5c181" stroke-width="0.8"/>
			<path d="M16 24 24 32 32 18 40 32 48 24 44 43H20Z" fill="#b69458" stroke="#e5c181" stroke-width="1.5"/>
			<path d="M27 37 32 32 37 37 32 42Z" fill="#141510"/>
			<circle cx="32" cy="18" r="2.5" fill="#e5c181"/>
			"""
		"shield":
			paths = """
			<path d="M32 5 54 15 51 39Q44 53 32 60 20 53 13 39L10 15Z" fill="#30271c" stroke="#b69458" stroke-width="3"/>
			<path d="M32 15 44 22 42 37 32 48 22 37 20 22Z" fill="none" stroke="#e5c181" stroke-width="2"/>
			<path d="M32 23V39M25 29H39" stroke="#e5c181" stroke-width="2"/>
			"""
		_:
			paths = """
			<path d="M32 5 54 15 51 39Q44 53 32 60 20 53 13 39L10 15Z" fill="none" stroke="#73664f" stroke-width="3"/>
			<path d="M32 22V42M22 32H42" stroke="#73664f" stroke-width="3"/>
			"""
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 64 64">%s</svg>' % [pixel_size, pixel_size, paths]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		return null
	return ImageTexture.create_from_image(image)
