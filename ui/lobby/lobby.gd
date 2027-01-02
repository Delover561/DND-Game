extends Control

const NetBadge = preload("res://ui/components/network_badge.gd")
const Protocol = preload("res://core/network/connection_protocol.gd")
const Campaign = preload("res://core/saves/campaign_store.gd")
const World = preload("res://core/session/world_model.gd")
const Hero = preload("res://core/network/lobby_character.gd")
const Store = preload("res://core/saves/character_store.gd")
const ReadinessBar = preload("res://ui/components/readiness_bar.gd")
const ReadinessSeal = preload("res://ui/components/readiness_seal.gd")

# Ordinary UI stays Ancient Gold. Only the two magical components are tinted.
const GOLD := Color("#e5c181")
const BACKGROUND := Color("#141510")
const PANEL := Color("#211c16")
const BORDER := Color("#937749")
const MUTED := Color("#b9a17c")
const EMPTY := Color("#8f8574")

var lobby_scroll: ScrollContainer
var hero_status: Label
var select_button: Button
var create_button: Button
var hero_view_button: Button
var hero_dialog: AcceptDialog
var hero_list: ItemList
var hero_entries: Array[Dictionary] = []
var hero_detail: AcceptDialog
var hero_detail_text: Label
var hero_detail_portrait: TextureRect
var editor_overlay: Control
var editor_confirm: ConfirmationDialog
var pending_hero: String = ""
var pending_revision: int = 0
var selection_timer: Timer

var room_label: Label
var address_label: Label
var address_picker: OptionButton
var copy_address_button: Button
var invite_addresses: Array[String]=[]
var master_label: Label
var slots_label: Label
var progress_label: Label
var status_label: Label
var bar: Control
var rows_container: VBoxContainer
var slots: Array[Dictionary] = []
var start_button: Button
var prepared_toggle: CheckBox
var campaign_picker: OptionButton
var campaign_hint: Label
var campaign_entries: Array[Dictionary]=[]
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
	NetworkManager.session_started.connect(_on_session_started)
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
	lobby_scroll = scroll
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
	_build_address_row(content)
	add_divider(content)

	crown_icon = make_icon("crown", 58)
	shield_icon = make_icon("shield", 25)
	empty_icon = make_icon("empty", 25)
	build_master_card(content)
	build_readiness(content)
	build_slots(content)
	if NetworkManager.is_host and FileAccess.file_exists(World.PREPARED_MAP_FILE):
		prepared_toggle = CheckBox.new()
		prepared_toggle.text = "Использовать подготовленную карту"
		prepared_toggle.button_pressed = true
		prepared_toggle.add_theme_color_override("font_color",GOLD)
		content.add_child(prepared_toggle)
	if NetworkManager.is_host:
		_build_campaign_picker(content)
	if not NetworkManager.is_host:
		build_character_actions(content)
	build_actions(content)

	request_timer = Timer.new()
	request_timer.one_shot = true
	request_timer.wait_time = 3.0
	add_child(request_timer)
	request_timer.timeout.connect(_on_ready_timeout)
	selection_timer = Timer.new()
	selection_timer.one_shot = true
	selection_timer.wait_time = 5.0
	add_child(selection_timer)
	selection_timer.timeout.connect(_selection_timeout)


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
	var words := VBoxContainer.new()
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation",0)
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(words)
	var nickname := add_label(words, "", 17, GOLD)
	var description := add_label(words, "", 12, MUTED)
	description.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	description.hide()
	var view := make_button(row,"Лист")
	view.custom_minimum_size = Vector2(56,30)
	view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	view.add_theme_font_size_override("font_size",13)
	view.hide()
	nickname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nickname.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var ping:=NetBadge.new()
	ping.custom_minimum_size.x=96
	ping.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(ping)
	var seal := ReadinessSeal.new()
	row.add_child(seal)
	var state := add_label(row, "", 15, MUTED)
	state.custom_minimum_size.x = 130
	state.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var entry := {"card": card, "icon": icon, "nickname": nickname, "description": description, "view": view, "seal": seal, "state": state,"ping":ping, "peer_id": 0, "portrait_bytes": PackedByteArray(), "portrait_texture": null}
	view.pressed.connect(func(): _show_hero_details(int(entry["peer_id"])))
	return entry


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

	if not NetworkManager.is_host:
		address_label.text="Мастер: %s · %s"%[Protocol.invite(NetworkManager.server_address,NetworkManager.server_port),Protocol.BUILD]
		address_label.tooltip_text=address_label.text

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
		_update_character_actions()
		var local_ready := NetworkManager.is_local_player_ready()
		if waiting_for_ready and local_ready == requested_ready:
			waiting_for_ready = false
			request_timer.stop()
			status_label.text = ""
		var local_id := NetworkManager.get_local_player_id()
		ready_button.disabled = waiting_for_ready or local_id <= 1 or not NetworkManager.local_has_character() or not pending_hero.is_empty() or editor_overlay != null
		ready_button.text = "Отменить готовность" if local_ready else "Готов к приключению"


func update_slot(slot: Dictionary, peer_id: int) -> void:
	var occupied := peer_id != 0
	var player: Dictionary = NetworkManager.players.get(peer_id, {})
	var is_ready := bool(player.get("ready", false))
	var nickname: Label = slot["nickname"]
	var state: Label = slot["state"]
	var icon: TextureRect = slot["icon"]
	var seal: Control = slot["seal"]
	var description: Label = slot["description"]
	var view: Button = slot["view"]
	var profile: Dictionary = player.get("character",{})
	if int(slot["peer_id"]) != peer_id:
		# A different occupant must not inherit the previous player's flash.
		seal.set_state(false, false, InterfaceManager.get_accent(), InterfaceManager.glow_intensity)
	slot["peer_id"] = peer_id
	if occupied:
		slot["ping"].setup(peer_id)
		slot["ping"].show()
		nickname.text = str(player.get("name", "Авантюрист"))
		if peer_id == NetworkManager.get_local_player_id():
			nickname.text += " (Вы)"
		nickname.add_theme_color_override("font_color", GOLD)
		var editing := bool(player.get("editing_character",false))
		description.visible = true
		description.text = "Персонаж не выбран" if profile.is_empty() else _hero_summary(profile)
		description.tooltip_text = description.text
		view.visible = not profile.is_empty()
		var bytes: PackedByteArray = profile.get("portrait",PackedByteArray())
		if bytes != slot["portrait_bytes"]:
			slot["portrait_bytes"] = bytes
			slot["portrait_texture"] = Hero.texture_for(profile)
		icon.texture = slot["portrait_texture"] if slot["portrait_texture"] != null else shield_icon
		state.text = "Создаёт героя" if editing else ("Готов" if is_ready else "Не готов")
		state.add_theme_color_override("font_color", GOLD if is_ready else MUTED)
	else:
		slot["ping"].hide()
		description.hide()
		view.hide()
		slot["portrait_bytes"] = PackedByteArray()
		slot["portrait_texture"] = null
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
	var saved_id := ""
	if is_instance_valid(campaign_picker) and campaign_picker.selected>0:
		saved_id=campaign_entries[campaign_picker.selected-1]["id"]
	if NetworkManager.start_session(is_instance_valid(prepared_toggle) and prepared_toggle.button_pressed,saved_id) != OK:
		status_label.text = NetworkManager.campaign_error if not NetworkManager.campaign_error.is_empty() else "Не удалось начать приключение."


func _on_session_started() -> void:
	get_tree().change_scene_to_file.call_deferred("res://ui/game_table/game_table.tscn")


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

func build_character_actions(content: Control) -> void:
	add_divider(content)
	var header := add_label(content,"ВАШ ПЕРСОНАЖ",16,GOLD)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_status = add_label(content,"Персонаж не выбран",14,MUTED)
	hero_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	content.add_child(row)
	select_button = make_button(row,"Выбрать героя")
	select_button.pressed.connect(_show_collection)
	create_button = make_button(row,"Создать героя")
	create_button.pressed.connect(_open_creator)
	hero_view_button = make_button(row,"Лист героя")
	hero_view_button.pressed.connect(func(): _show_hero_details(NetworkManager.get_local_player_id()))
	hero_view_button.hide()


func _hero_summary(profile: Dictionary) -> String:
	return "%s • %s • %s • Ур. %d" % [profile["name"],Hero.RACES.get(profile["race"],""),Hero.CLASSES.get(profile["class"],""),int(profile["level"])]


func _update_character_actions() -> void:
	if hero_status == null:
		return
	var local_id := NetworkManager.get_local_player_id()
	var player: Dictionary = NetworkManager.players.get(local_id,{})
	var profile: Dictionary = player.get("character",{})
	if not pending_hero.is_empty() and str(profile.get("id","")) == pending_hero and int(player.get("character_revision",0)) >= pending_revision and not bool(player.get("editing_character",false)):
		pending_hero = ""
		selection_timer.stop()
		status_label.text = "Персонаж выбран"
	hero_status.text = "Персонаж не выбран" if profile.is_empty() else _hero_summary(profile)
	hero_status.tooltip_text = hero_status.text
	var busy := local_id <= 1 or player.is_empty() or editor_overlay != null or not pending_hero.is_empty()
	select_button.disabled = busy
	create_button.disabled = busy
	hero_view_button.visible = not profile.is_empty()


func _show_collection() -> void:
	if hero_dialog == null:
		hero_dialog = AcceptDialog.new()
		hero_dialog.title = "МОИ ПЕРСОНАЖИ"
		hero_dialog.ok_button_text = "Закрыть"
		add_child(hero_dialog)
		hero_list = ItemList.new()
		hero_list.custom_minimum_size = Vector2(580,250)
		hero_dialog.add_child(hero_list)
		hero_dialog.add_button("Выбрать",true,"choose")
		hero_dialog.add_button("Создать нового",true,"new")
		hero_dialog.custom_action.connect(_collection_action)
		hero_list.item_activated.connect(func(_index: int): _collection_action("choose"))
	hero_entries = Store.list_characters()
	hero_list.clear()
	for entry in hero_entries:
		hero_list.add_item("%s — %s / %s" % [entry["name"],Hero.RACES.get(entry["race"],""),Hero.CLASSES.get(entry["class"],"")])
	if hero_entries.is_empty():
		hero_list.add_item("Нет героев. Создайте нового персонажа.")
		hero_list.set_item_disabled(0,true)
	else:
		hero_list.select(0)
	hero_dialog.popup_centered()


func _collection_action(action: StringName) -> void:
	if action == "new":
		hero_dialog.hide()
		_open_creator()
	elif action == "choose":
		var selected := hero_list.get_selected_items()
		if selected.is_empty() or selected[0] >= hero_entries.size():
			return
		var id := str(hero_entries[selected[0]]["id"])
		hero_dialog.hide()
		_select_hero(id)


func _select_hero(id: String) -> bool:
	var profile := Hero.from_save(id)
	if profile.is_empty():
		status_label.text = "Не удалось загрузить героя"
		return false
	var error := NetworkManager.select_local_character(profile)
	if error != OK:
		status_label.text = "Не удалось отправить героя"
		return false
	pending_hero = id
	var local: Dictionary = NetworkManager.players.get(NetworkManager.get_local_player_id(),{})
	pending_revision = int(local.get("character_revision",0)) + 1
	selection_timer.start()
	status_label.text = "Ожидание подтверждения сервера..."
	ready_button.disabled = true
	_update_character_actions()
	return true


func _selection_timeout() -> void:
	pending_hero = ""
	NetworkManager.set_local_character_editing(false)
	status_label.text = "Сервер не подтвердил персонажа. Выберите его снова."
	update_players()


func _open_creator() -> void:
	if editor_overlay != null or not pending_hero.is_empty():
		return
	if NetworkManager.set_local_character_editing(true) != OK:
		status_label.text = "Нет соединения с комнатой"
		return
	var scene := load("res://ui/character_creator/character_creator.tscn") as PackedScene
	if scene == null:
		NetworkManager.set_local_character_editing(false)
		return
	editor_overlay = Control.new()
	add_child(editor_overlay)
	editor_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := ColorRect.new()
	bg.color = BACKGROUND
	editor_overlay.add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	editor_overlay.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var toolbar := HBoxContainer.new()
	layout.add_child(toolbar)
	var back := make_button(toolbar,"← Вернуться в лобби")
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_confirm_editor_exit)
	var caption := add_label(toolbar,"Создание героя • Вы остаётесь в комнате",14,MUTED)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var creator := scene.instantiate() as Control
	creator.lobby_mode = true
	creator.size_flags_vertical = Control.SIZE_EXPAND_FILL
	creator.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	creator.lobby_character_selected.connect(_on_creator_selected)
	layout.add_child(creator)
	lobby_scroll.hide()
	ready_button.disabled = true
	_update_character_actions()


func _confirm_editor_exit() -> void:
	if editor_confirm == null:
		editor_confirm = ConfirmationDialog.new()
		editor_confirm.title = "Вернуться в лобби?"
		editor_confirm.dialog_text = "Несохранённые изменения могут быть потеряны."
		editor_confirm.ok_button_text = "Вернуться"
		editor_confirm.cancel_button_text = "Продолжить"
		add_child(editor_confirm)
		editor_confirm.confirmed.connect(_cancel_creator)
	editor_confirm.popup_centered()


func _cancel_creator() -> void:
	NetworkManager.set_local_character_editing(false)
	_close_creator()


func _on_creator_selected(id: String) -> void:
	if _select_hero(id):
		_close_creator()


func _close_creator() -> void:
	if editor_overlay != null:
		editor_overlay.hide()
		editor_overlay.queue_free()
		editor_overlay = null
	lobby_scroll.show()
	update_players()


func _show_hero_details(peer_id: int) -> void:
	var player: Dictionary = NetworkManager.players.get(peer_id,{})
	var profile: Dictionary = player.get("character",{})
	if profile.is_empty():
		return
	if hero_detail == null:
		hero_detail = AcceptDialog.new()
		hero_detail.title = "ЛИСТ АВАНТЮРИСТА"
		hero_detail.ok_button_text = "Закрыть"
		add_child(hero_detail)
		var row := HBoxContainer.new()
		row.custom_minimum_size.x = 460
		hero_detail.add_child(row)
		hero_detail_portrait = add_icon(row,shield_icon,Vector2(112,112))
		hero_detail_text = add_label(row,"",17,GOLD)
		hero_detail_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hero_detail_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var texture := Hero.texture_for(profile)
	hero_detail_portrait.texture = texture if texture != null else shield_icon
	var lines := PackedStringArray([_hero_summary(profile),"Здоровье: %d / %d  •  Броня: %d" % [profile["hp"],profile["max_hp"],profile["ac"]],"Скорость: %d футов" % profile["speed"],""])
	for i in range(Store.KEYS.size()):
		var score := int(profile["attributes"][Store.KEYS[i]])
		lines.append("%s: %d (%+d)" % [Hero.TITLES[i],score,floori((float(score)-10.0)/2.0)])
	hero_detail_text.text = "
".join(lines)
	hero_detail.popup_centered()


func _build_campaign_picker(content: Control) -> void:
	campaign_entries=Campaign.list_saves()
	var row:=HBoxContainer.new()
	content.add_child(row)
	add_label(row,"Кампания",14,GOLD)
	campaign_picker=OptionButton.new()
	campaign_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	campaign_picker.add_theme_color_override("font_color",GOLD)
	campaign_picker.add_theme_stylebox_override("normal",make_style(PANEL,BORDER,1,7,5))
	campaign_picker.add_item("Новое приключение")
	for r in campaign_entries:
		campaign_picker.add_item(r["name"]+(" · "+str(r.get("clock","")) if r["valid"] else ""))
		if not r["valid"]: campaign_picker.set_item_disabled(campaign_picker.item_count-1,true)
	row.add_child(campaign_picker)
	campaign_hint=add_label(content,"",13,MUTED)
	campaign_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	campaign_hint.hide()
	campaign_picker.item_selected.connect(_campaign_selected)

func _campaign_selected(index: int) -> void:
	if is_instance_valid(prepared_toggle): prepared_toggle.disabled=index>0
	campaign_hint.visible=index>0
	if index>0:
		var r:=campaign_entries[index-1]
		campaign_hint.text="Для продолжения выберите тот же отряд: "+", ".join(r.get("names",[]))


func _build_address_row(content: Control) -> void:
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",8)
	content.add_child(row)
	if NetworkManager.is_host:
		address_label=add_label(row,"Адрес LAN/VPN",13,MUTED)
		address_picker=OptionButton.new()
		address_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		address_picker.add_theme_color_override("font_color",GOLD)
		address_picker.add_theme_stylebox_override("normal",make_style(PANEL,BORDER,1,7,5))
		invite_addresses=NetworkManager.get_local_addresses()
		if invite_addresses.is_empty(): invite_addresses.append("127.0.0.1")
		for ip in invite_addresses: address_picker.add_item(Protocol.invite(ip,NetworkManager.server_port))
		row.add_child(address_picker)
	else:
		address_label=add_label(row,"",13,MUTED)
		address_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		address_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	copy_address_button=make_button(row,"IP:порт")
	copy_address_button.custom_minimum_size.y=30
	copy_address_button.size_flags_horizontal=Control.SIZE_SHRINK_END
	copy_address_button.add_theme_font_size_override("font_size",13)
	copy_address_button.tooltip_text="Копирует IP:порт. В Интернете используйте адрес общей VPN-сети или настроенный внешний адрес."
	copy_address_button.pressed.connect(_copy_address.bind(true,copy_address_button))
	var ip_only:=make_button(row,"Только IP")
	ip_only.custom_minimum_size.y=30
	ip_only.size_flags_horizontal=Control.SIZE_SHRINK_END
	ip_only.add_theme_font_size_override("font_size",13)
	ip_only.tooltip_text="Для формы с отдельными полями IP и порт. Порт виден рядом с адресом."
	ip_only.pressed.connect(_copy_address.bind(false,ip_only))
	if NetworkManager.is_host:
		var version:=add_label(content,"Сборка: "+Protocol.BUILD,12,MUTED)
		version.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER

func _copy_address(with_port: bool,button: Button) -> void:
	var ip:=NetworkManager.server_address
	if NetworkManager.is_host:
		if not is_instance_valid(address_picker) or address_picker.selected<0: return
		ip=invite_addresses[address_picker.selected]
	if ip.is_empty(): return
	DisplayServer.clipboard_set(Protocol.invite(ip,NetworkManager.server_port) if with_port else ip)
	button.text="Скопировано"
	get_tree().create_timer(1.7).timeout.connect(func():
		if is_instance_valid(button): button.text="IP:порт" if with_port else "Только IP"
	)
