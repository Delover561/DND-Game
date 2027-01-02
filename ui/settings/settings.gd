extends Control

signal adventure_closed
var adventure_table: Control
var adventure_panel: VBoxContainer

const RESOLUTIONS = [
	Vector2i(1280, 720), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1080),
	Vector2i(2560, 1440), Vector2i(3440, 1440)
]
const FPS_VALUES = [30, 60, 120, 144, 165, 240, 0]

var background: ColorRect
var frame: PanelContainer
var graphics_panel: VBoxContainer
var audio_panel: VBoxContainer
var interface_panel: VBoxContainer
var tabs: Dictionary = {}
var current_tab: String = "graphics"

var resolution_option: OptionButton
var mode_option: OptionButton
var fps_option: OptionButton
var vsync_check: CheckButton
var status_label: Label
var audio_sliders: Dictionary = {}
var audio_labels: Dictionary = {}
var mute_check: CheckButton

var theme_buttons: Array[Button] = []
var glow_slider: HSlider
var glow_label: Label
var preview_panel: PanelContainer
var preview_title: Label
var preview_seal: PreviewSeal
var preview_button: Button
var pending_theme: int
var pending_glow: float

var previous_settings: Dictionary = {}
var confirmation_dialog: ConfirmationDialog
var confirmation_timer: Timer
var seconds_left: int = 15
var awaiting_confirmation: bool = false


# A lightweight preview only. The actual lobby seal is implemented separately.
class PreviewSeal extends Control:
	var accent: Color = Color("#e5c181")
	var glow: float = 0.65

	func _ready() -> void:
		custom_minimum_size = Vector2(92, 92)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var center := size * 0.5
		var radius := minf(size.x, size.y) * 0.32
		for i in range(10, 0, -1):
			var halo := accent
			halo.a = glow * 0.024 * float(11 - i) / 10.0
			draw_circle(center, radius + float(i) * 1.65, halo)
		var inner := accent
		inner.a = 0.12
		draw_circle(center, radius, inner)
		draw_arc(center, radius, 0.0, TAU, 96, accent, 1.6, true)
		draw_arc(center, radius * 0.78, 0.0, TAU, 80, accent, 1.0, true)
		for i in range(12):
			var direction := Vector2.from_angle(float(i) * TAU / 12.0)
			draw_line(center + direction * radius * 0.83,
				center + direction * radius * 0.95, accent, 1.0, true)
		var diamond := PackedVector2Array([
			center + Vector2(0, -radius * 0.65),
			center + Vector2(radius * 0.44, 0),
			center + Vector2(0, radius * 0.65),
			center + Vector2(-radius * 0.44, 0),
			center + Vector2(0, -radius * 0.65)
		])
		draw_polyline(diamond, accent, 1.4, true)
		draw_circle(center, 3.0, accent)


func _ready() -> void:
	pending_theme = InterfaceManager.selected_theme
	pending_glow = InterfaceManager.glow_intensity
	build_interface()
	create_confirmation_dialog()
	refresh_applied_theme()
	show_tab("graphics")


func build_interface() -> void:
	background = ColorRect.new()
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(center)

	frame = PanelContainer.new()
	frame.custom_minimum_size.x = 660
	center.add_child(frame)

	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	frame.add_child(content)

	var title := add_label(content, "НАСТРОЙКИ", 36)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 8)
	content.add_child(tab_row)
	add_tab(tab_row, "graphics", "Графика")
	add_tab(tab_row, "audio", "Звук")
	add_tab(tab_row, "interface", "Интерфейс")
	if is_instance_valid(adventure_table):
		add_tab(tab_row, "adventure", "Приключение")
	content.add_child(HSeparator.new())

	graphics_panel = new_section(content, 8)
	audio_panel = new_section(content, 6)
	interface_panel = new_section(content, 9)
	build_graphics_panel()
	build_audio_panel()
	build_interface_panel()
	if is_instance_valid(adventure_table):
		adventure_panel = new_section(content, 9)
		build_adventure_panel()

	content.add_child(HSeparator.new())
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	content.add_child(actions)
	make_button(actions, "Вернуться в игру" if is_instance_valid(adventure_table) else "Назад", _on_back)
	make_button(actions, "Применить", _on_apply)

	status_label = add_label(content, "", 16)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.custom_minimum_size.y = 24


func new_section(parent: Control, separation: int) -> VBoxContainer:
	var section := VBoxContainer.new()
	section.add_theme_constant_override("separation", separation)
	parent.add_child(section)
	return section


func add_tab(parent: Control, key: String, title: String) -> void:
	var button := make_button(parent, title, show_tab.bind(key))
	button.toggle_mode = true
	tabs[key] = button


func show_tab(tab_name: String) -> void:
	if awaiting_confirmation:
		return
	current_tab = tab_name
	graphics_panel.visible = tab_name == "graphics"
	audio_panel.visible = tab_name == "audio"
	interface_panel.visible = tab_name == "interface"
	if is_instance_valid(adventure_panel): adventure_panel.visible = tab_name == "adventure"
	for key in tabs:
		tabs[key].set_pressed_no_signal(key == tab_name)
	status_label.text = ""


func build_graphics_panel() -> void:
	add_label(graphics_panel, "Разрешение экрана")
	resolution_option = OptionButton.new()
	for resolution in RESOLUTIONS:
		resolution_option.add_item("%d x %d" % [resolution.x, resolution.y])
	resolution_option.select(maxi(0, RESOLUTIONS.find(GraphicsConfig.resolution)))
	configure_button(resolution_option)
	graphics_panel.add_child(resolution_option)

	add_label(graphics_panel, "Режим экрана")
	mode_option = OptionButton.new()
	mode_option.add_item("Оконный")
	mode_option.add_item("Без рамки")
	mode_option.add_item("Полноэкранный")
	mode_option.select(GraphicsConfig.screen_mode)
	configure_button(mode_option)
	graphics_panel.add_child(mode_option)
	mode_option.item_selected.connect(_on_mode_changed)
	_on_mode_changed(mode_option.selected)

	add_label(graphics_panel, "Ограничение FPS")
	fps_option = OptionButton.new()
	for fps in FPS_VALUES:
		fps_option.add_item("Без ограничений" if fps == 0 else str(fps))
	fps_option.select(maxi(0, FPS_VALUES.find(GraphicsConfig.fps_limit)))
	configure_button(fps_option)
	graphics_panel.add_child(fps_option)

	vsync_check = CheckButton.new()
	vsync_check.text = "Вертикальная синхронизация"
	vsync_check.button_pressed = GraphicsConfig.vsync
	graphics_panel.add_child(vsync_check)


func build_audio_panel() -> void:
	add_audio_slider("Общая громкость", "Master")
	add_audio_slider("Музыка", "Music")
	add_audio_slider("Звуковые эффекты", "SFX")
	add_audio_slider("Звуки окружения", "Ambient")

	mute_check = CheckButton.new()
	mute_check.text = "Отключить весь звук"
	mute_check.button_pressed = AudioManager.muted
	mute_check.toggled.connect(_on_mute_changed)
	audio_panel.add_child(mute_check)

	make_button(audio_panel, "Сбросить настройки звука", _on_audio_reset)
	update_audio_controls()


func add_audio_slider(title: String, bus_name: String) -> void:
	var row := HBoxContainer.new()
	audio_panel.add_child(row)
	var label := add_label(row, title)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var value_label := add_label(row, "")
	value_label.custom_minimum_size.x = 70
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var slider := HSlider.new()
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.custom_minimum_size.y = 24
	slider.value = AudioManager.get_volume(bus_name)
	slider.value_changed.connect(_on_audio_volume_changed.bind(bus_name))
	audio_panel.add_child(slider)
	audio_sliders[bus_name] = slider
	audio_labels[bus_name] = value_label


func _on_audio_volume_changed(value: float, bus_name: String) -> void:
	AudioManager.set_volume(bus_name, value)
	audio_labels[bus_name].text = "%d%%" % int(value)
	status_label.text = "Громкость изменена"


func _on_mute_changed(value: bool) -> void:
	AudioManager.set_muted(value)
	update_audio_controls()
	status_label.text = "Звук отключён" if value else "Звук включён"


func update_audio_controls() -> void:
	for bus_name in audio_sliders:
		var value: float = AudioManager.get_volume(bus_name)
		audio_sliders[bus_name].set_value_no_signal(value)
		audio_sliders[bus_name].editable = not AudioManager.muted
		audio_labels[bus_name].text = "%d%%" % int(value)
	mute_check.set_pressed_no_signal(AudioManager.muted)


func _on_audio_reset() -> void:
	AudioManager.reset_settings()
	update_audio_controls()
	status_label.text = "Настройки звука восстановлены"


func build_interface_panel() -> void:
	add_label(interface_panel, "Магическая тема", 20)
	var palette_grid := GridContainer.new()
	palette_grid.columns = 3
	palette_grid.add_theme_constant_override("h_separation", 8)
	palette_grid.add_theme_constant_override("v_separation", 8)
	interface_panel.add_child(palette_grid)

	var names := InterfaceManager.get_theme_names()
	for index in range(names.size()):
		var button := make_button(palette_grid, names[index],
			_on_theme_selected.bind(index))
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(192, 46)
		var swatch: Dictionary = InterfaceManager.THEMES[index]
		button.icon = create_crystal_icon(swatch["accent"])
		button.expand_icon = false
		theme_buttons.append(button)

	var glow_row := HBoxContainer.new()
	interface_panel.add_child(glow_row)
	var glow_title := add_label(glow_row, "Интенсивность свечения")
	glow_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	glow_label = add_label(glow_row, "", 18)
	glow_label.custom_minimum_size.x = 64
	glow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

	glow_slider = HSlider.new()
	glow_slider.min_value = 0.0
	glow_slider.max_value = 100.0
	glow_slider.step = 1.0
	glow_slider.custom_minimum_size.y = 24
	glow_slider.value = pending_glow * 100.0
	glow_slider.value_changed.connect(_on_glow_changed)
	interface_panel.add_child(glow_slider)

	preview_panel = PanelContainer.new()
	preview_panel.custom_minimum_size.y = 114
	interface_panel.add_child(preview_panel)
	var preview_row := HBoxContainer.new()
	preview_row.add_theme_constant_override("separation", 14)
	preview_panel.add_child(preview_row)
	preview_seal = PreviewSeal.new()
	preview_row.add_child(preview_seal)
	var preview_text := VBoxContainer.new()
	preview_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview_text.alignment = BoxContainer.ALIGNMENT_CENTER
	preview_row.add_child(preview_text)
	preview_title = add_label(preview_text, "", 21)
	add_label(preview_text, "Предварительный просмотр", 15)
	preview_button = make_button(preview_text, "Готов к приключению", Callable())
	preview_button.focus_mode = Control.FOCUS_NONE
	preview_button.mouse_filter = Control.MOUSE_FILTER_IGNORE

	make_button(interface_panel, "По умолчанию", _on_interface_reset)
	update_preview()


func _on_theme_selected(index: int) -> void:
	pending_theme = index
	update_preview()
	status_label.text = "Нажми «Применить», чтобы сохранить тему"


func _on_glow_changed(value: float) -> void:
	pending_glow = value / 100.0
	update_preview()
	status_label.text = "Нажми «Применить», чтобы сохранить свечение"


func _on_interface_reset() -> void:
	pending_theme = InterfaceManager.DEFAULT_THEME
	pending_glow = InterfaceManager.DEFAULT_GLOW
	glow_slider.set_value_no_signal(pending_glow * 100.0)
	update_preview()
	status_label.text = "Настройки по умолчанию: нажми «Применить»"


func update_preview() -> void:
	var palette: Dictionary = InterfaceManager.THEMES[pending_theme]
	var gold: Dictionary = InterfaceManager.THEMES[InterfaceManager.DEFAULT_THEME]
	glow_label.text = "%d%%" % roundi(pending_glow * 100.0)
	for index in range(theme_buttons.size()):
		theme_buttons[index].set_pressed_no_signal(index == pending_theme)

	# Only magical elements use the selected palette.
	preview_panel.add_theme_stylebox_override("panel",
		panel_style(gold, gold["background"], 0.0, 12))
	preview_title.text = str(palette["name"])
	preview_seal.accent = palette["accent"]
	preview_seal.glow = pending_glow
	preview_seal.queue_redraw()

	# The track and thumb remain gold; only the filled part changes color.
	var accent: Color = palette["accent"]
	var fill := StyleBoxFlat.new()
	fill.bg_color = accent
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5
	var halo := accent
	halo.a = pending_glow * 0.35
	fill.shadow_color = halo
	fill.shadow_size = roundi(6.0 * pending_glow)
	glow_slider.add_theme_stylebox_override("grabber_area", fill)
	glow_slider.add_theme_stylebox_override("grabber_area_highlight", fill)


func create_crystal_icon(accent: Color) -> Texture2D:
	# Original faceted crystal, colored with each of the six palettes.
	var svg := """
	<svg xmlns="http://www.w3.org/2000/svg" width="18" height="24" viewBox="0 0 18 24">
	  <path d="M9 1 16 7 15 16 9 23 3 16 2 7Z" fill="#%s" stroke="#%s" stroke-width="1"/>
	  <path d="M9 1 9 10 2 7Z" fill="#%s"/>
	  <path d="M9 10 16 7 15 16 9 23Z" fill="#%s"/>
	  <path d="M9 1 9 10 9 23 M2 7 9 10 16 7" fill="none" stroke="#%s" stroke-width="0.8"/>
	</svg>
	""" % [
		accent.to_html(false),
		accent.lightened(0.35).to_html(false),
		accent.lightened(0.52).to_html(false),
		accent.darkened(0.32).to_html(false),
		accent.lightened(0.28).to_html(false)
	]
	var image := Image.new()
	if image.load_svg_from_string(svg) != OK:
		return null
	return ImageTexture.create_from_image(image)


func add_label(parent: Control, value: String, font_size: int = 18) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label


func configure_button(button: Button) -> void:
	button.custom_minimum_size.y = 42
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func make_button(parent: Control, title: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = title
	configure_button(button)
	parent.add_child(button)
	if action.is_valid():
		button.pressed.connect(action)
	return button


func panel_style(palette: Dictionary, fill: Color, glow: float = 0.0,
		margin: float = 8.0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = palette["border"]
	style.set_border_width_all(2)
	style.set_corner_radius_all(5)
	style.set_content_margin_all(margin)
	var halo: Color = palette["accent"]
	halo.a = glow * 0.32
	style.shadow_color = halo
	style.shadow_size = roundi(12.0 * glow)
	return style


func build_theme(palette: Dictionary, glow: float) -> Theme:
	var result := Theme.new()
	result.default_font_size = 18
	var accent: Color = palette["accent"]
	var fill: Color = palette["panel"]
	result.set_color("font_color", "Label", accent)
	for type in ["Button", "OptionButton", "CheckButton", "CheckBox"]:
		result.set_color("font_color", type, accent)
		result.set_color("font_hover_color", type, accent.lightened(0.18))
		result.set_color("font_pressed_color", type, accent)
		result.set_color("font_focus_color", type, accent)
		result.set_color("font_hover_pressed_color", type, accent)
		result.set_color("font_disabled_color", type, accent.darkened(0.45))
		if type == "CheckButton" or type == "CheckBox":
			continue
		var normal := panel_style(palette, fill)
		var hover := panel_style(palette, fill.lerp(accent, 0.12), glow)
		hover.border_color = accent
		var pressed := panel_style(palette, fill.lerp(accent, 0.22), glow)
		pressed.border_color = accent
		var disabled := panel_style(palette, fill.darkened(0.25))
		var focus := StyleBoxFlat.new()
		focus.bg_color = Color.TRANSPARENT
		focus.border_color = accent
		focus.set_border_width_all(1)
		focus.set_corner_radius_all(5)
		result.set_stylebox("normal", type, normal)
		result.set_stylebox("hover", type, hover)
		result.set_stylebox("pressed", type, pressed)
		result.set_stylebox("hover_pressed", type, pressed)
		result.set_stylebox("disabled", type, disabled)
		result.set_stylebox("focus", type, focus)
	var track := panel_style(palette, fill, 0.0, 0.0)
	track.content_margin_top = 5
	track.content_margin_bottom = 5
	var progress := StyleBoxFlat.new()
	progress.bg_color = accent
	progress.set_corner_radius_all(4)
	progress.content_margin_top = 5
	progress.content_margin_bottom = 5
	result.set_stylebox("slider", "HSlider", track)
	result.set_stylebox("grabber_area", "HSlider", progress)
	result.set_stylebox("grabber_area_highlight", "HSlider", progress)
	result.set_color("font_color", "PopupMenu", accent)
	result.set_color("font_hover_color", "PopupMenu", accent)
	result.set_stylebox("panel", "PopupMenu", panel_style(palette, fill))
	result.set_stylebox("hover", "PopupMenu", panel_style(palette,
		fill.lerp(accent, 0.12)))
	result.set_stylebox("panel", "AcceptDialog", panel_style(palette, fill, glow, 24))
	return result


func refresh_applied_theme() -> void:
	# Keep the entire ordinary UI in Ancient Gold regardless of selected magic.
	var gold: Dictionary = InterfaceManager.THEMES[InterfaceManager.DEFAULT_THEME]
	theme = build_theme(gold, InterfaceManager.DEFAULT_GLOW)
	background.color = gold["background"]
	frame.add_theme_stylebox_override("panel", panel_style(gold,
		gold["panel"], InterfaceManager.DEFAULT_GLOW * 0.5, 18))
	confirmation_dialog.theme = theme


func _on_mode_changed(index: int) -> void:
	resolution_option.disabled = index != 0


func _on_apply() -> void:
	if awaiting_confirmation:
		return
	if current_tab == "adventure":
		status_label.text = "Настройки приключения применены"
		return
	if current_tab == "interface":
		InterfaceManager.apply_settings(pending_theme, pending_glow)
		InterfaceManager.save_settings()
		refresh_applied_theme()
		status_label.text = "Настройки интерфейса сохранены"
		return
	if current_tab == "audio":
		AudioManager.save_settings()
		status_label.text = "Настройки звука сохранены"
		return

	previous_settings = {
		"resolution": GraphicsConfig.resolution,
		"screen_mode": GraphicsConfig.screen_mode,
		"fps_limit": GraphicsConfig.fps_limit,
		"vsync": GraphicsConfig.vsync
	}
	GraphicsConfig.resolution = RESOLUTIONS[resolution_option.selected]
	GraphicsConfig.screen_mode = mode_option.selected
	GraphicsConfig.fps_limit = FPS_VALUES[fps_option.selected]
	GraphicsConfig.vsync = vsync_check.button_pressed
	GraphicsConfig.apply_settings()
	awaiting_confirmation = true
	seconds_left = 15
	update_confirmation_text()
	confirmation_dialog.popup_centered(Vector2i(560, 320))
	confirmation_timer.start()


func _on_back() -> void:
	if awaiting_confirmation:
		return
	AudioManager.save_settings()
	if is_instance_valid(adventure_table):
		adventure_closed.emit()
		return
	get_tree().change_scene_to_file("res://ui/main_menu/main_menu.tscn")


func create_confirmation_dialog() -> void:
	confirmation_dialog = ConfirmationDialog.new()
	confirmation_dialog.title = "Подтверждение настроек"
	confirmation_dialog.ok_button_text = "Сохранить"
	confirmation_dialog.cancel_button_text = "Отменить"
	confirmation_dialog.exclusive = true
	confirmation_dialog.unresizable = true
	confirmation_dialog.borderless = true
	add_child(confirmation_dialog)
	var dialog_label := confirmation_dialog.get_label()
	dialog_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dialog_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dialog_label.add_theme_font_size_override("font_size", 22)
	confirmation_dialog.get_ok_button().custom_minimum_size = Vector2(180, 48)
	confirmation_dialog.get_cancel_button().custom_minimum_size = Vector2(180, 48)
	confirmation_dialog.confirmed.connect(confirm_settings)
	confirmation_dialog.canceled.connect(restore_settings)
	confirmation_timer = Timer.new()
	confirmation_timer.wait_time = 1.0
	confirmation_timer.one_shot = false
	add_child(confirmation_timer)
	confirmation_timer.timeout.connect(_on_confirmation_tick)


func update_confirmation_text() -> void:
	confirmation_dialog.dialog_text = (
		"◆ Подтверждение настроек ◆\n\n"
		+ "Сохранить новые настройки?\n\n"
		+ "Автоматический возврат через\n%d сек." % seconds_left
	)


func _on_confirmation_tick() -> void:
	seconds_left -= 1
	if seconds_left <= 0:
		restore_settings()
		return
	update_confirmation_text()


func confirm_settings() -> void:
	if not awaiting_confirmation:
		return
	awaiting_confirmation = false
	confirmation_timer.stop()
	confirmation_dialog.hide()
	GraphicsConfig.save_settings()
	status_label.text = "Настройки сохранены"


func restore_settings() -> void:
	if not awaiting_confirmation:
		return
	awaiting_confirmation = false
	confirmation_timer.stop()
	confirmation_dialog.hide()
	GraphicsConfig.resolution = previous_settings["resolution"]
	GraphicsConfig.screen_mode = previous_settings["screen_mode"]
	GraphicsConfig.fps_limit = previous_settings["fps_limit"]
	GraphicsConfig.vsync = previous_settings["vsync"]
	GraphicsConfig.apply_settings()
	resolution_option.select(maxi(0, RESOLUTIONS.find(GraphicsConfig.resolution)))
	mode_option.select(GraphicsConfig.screen_mode)
	fps_option.select(maxi(0, FPS_VALUES.find(GraphicsConfig.fps_limit)))
	vsync_check.button_pressed = GraphicsConfig.vsync
	_on_mode_changed(GraphicsConfig.screen_mode)
	status_label.text = "Предыдущие настройки восстановлены"


func build_adventure_panel() -> void:
	var grid := CheckBox.new()
	grid.text = "Показывать сетку"
	grid.button_pressed = adventure_table.board.grid_visible
	grid.toggled.connect(func(value: bool): adventure_table.board.grid_visible = value)
	adventure_panel.add_child(grid)
	make_button(adventure_panel,"Вся карта",adventure_table.board.reset_camera)
	add_label(adventure_panel,"Моя громкость музыки приключения",16)
	var slider := HSlider.new()
	slider.min_value=0.0
	slider.max_value=1.0
	slider.step=0.01
	slider.value=adventure_table.session_music.personal
	slider.value_changed.connect(adventure_table.session_music._personal_changed)
	adventure_panel.add_child(slider)
	var hint:=add_label(adventure_panel,"Настройки действуют только на вашем компьютере. Сетевая игра не ставится на паузу.",14)
	hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
