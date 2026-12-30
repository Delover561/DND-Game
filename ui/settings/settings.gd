
extends Control

const GOLD = Color("#e5c181")
const BACKGROUND = Color("#141510")
const BORDER = Color("#937749")

const RESOLUTIONS = [
    Vector2i(1280, 720),
    Vector2i(1600, 900),
    Vector2i(1920, 1080),
    Vector2i(2560, 1080),
    Vector2i(2560, 1440),
    Vector2i(3440, 1440)
]

const FPS_VALUES = [30, 60, 120, 144, 165, 240, 0]

var resolution_option: OptionButton
var mode_option: OptionButton
var fps_option: OptionButton
var vsync_check: CheckButton
var status_label: Label

var graphics_panel: VBoxContainer
var audio_panel: VBoxContainer

var graphics_tab: Button
var audio_tab: Button

var audio_sliders: Dictionary = {}
var audio_labels: Dictionary = {}
var mute_check: CheckButton

var current_tab: String = "graphics"

var previous_settings: Dictionary = {}
var confirmation_dialog: ConfirmationDialog
var confirmation_timer: Timer
var seconds_left: int = 15
var awaiting_confirmation: bool = false


func _ready() -> void:
    build_interface()
    create_confirmation_dialog()
    show_tab("graphics")


func build_interface() -> void:
    var background := ColorRect.new()
    background.color = BACKGROUND
    add_child(background)
    background.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var center := CenterContainer.new()
    add_child(center)
    center.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var panel := VBoxContainer.new()
    panel.custom_minimum_size.x = 560
    panel.add_theme_constant_override("separation", 14)
    center.add_child(panel)

    var title := Label.new()
    title.text = "НАСТРОЙКИ"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 42)
    title.add_theme_color_override("font_color", GOLD)
    panel.add_child(title)

    var tabs := HBoxContainer.new()
    tabs.add_theme_constant_override("separation", 12)
    panel.add_child(tabs)

    graphics_tab = Button.new()
    graphics_tab.text = "Графика"
    graphics_tab.toggle_mode = true
    graphics_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    style_button(graphics_tab)
    graphics_tab.pressed.connect(
        func(): show_tab("graphics")
    )
    tabs.add_child(graphics_tab)

    audio_tab = Button.new()
    audio_tab.text = "Звук"
    audio_tab.toggle_mode = true
    audio_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    style_button(audio_tab)
    audio_tab.pressed.connect(
        func(): show_tab("audio")
    )
    tabs.add_child(audio_tab)

    panel.add_child(HSeparator.new())

    graphics_panel = VBoxContainer.new()
    graphics_panel.add_theme_constant_override("separation", 12)
    panel.add_child(graphics_panel)

    audio_panel = VBoxContainer.new()
    audio_panel.add_theme_constant_override("separation", 12)
    panel.add_child(audio_panel)

    build_graphics_panel()
    build_audio_panel()

    panel.add_child(HSeparator.new())

    var buttons := HBoxContainer.new()
    buttons.add_theme_constant_override("separation", 12)
    panel.add_child(buttons)

    var back := Button.new()
    back.text = "Назад"
    back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    style_button(back)
    back.pressed.connect(_on_back)
    buttons.add_child(back)

    var apply := Button.new()
    apply.text = "Применить"
    apply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    style_button(apply)
    apply.pressed.connect(_on_apply)
    buttons.add_child(apply)

    status_label = Label.new()
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.add_theme_color_override("font_color", GOLD)
    panel.add_child(status_label)


func show_tab(tab_name: String) -> void:
    if awaiting_confirmation:
        return

    current_tab = tab_name

    graphics_panel.visible = tab_name == "graphics"
    audio_panel.visible = tab_name == "audio"

    graphics_tab.set_pressed_no_signal(
        tab_name == "graphics"
    )

    audio_tab.set_pressed_no_signal(
        tab_name == "audio"
    )

    status_label.text = ""


func build_graphics_panel() -> void:
    add_label(graphics_panel, "Разрешение экрана")

    resolution_option = OptionButton.new()

    for resolution in RESOLUTIONS:
        resolution_option.add_item(
            "%d x %d" % [resolution.x, resolution.y]
        )

    resolution_option.select(
        maxi(0, RESOLUTIONS.find(GraphicsConfig.resolution))
    )

    style_button(resolution_option)
    graphics_panel.add_child(resolution_option)

    add_label(graphics_panel, "Режим экрана")

    mode_option = OptionButton.new()
    mode_option.add_item("Оконный")
    mode_option.add_item("Без рамки")
    mode_option.add_item("Полноэкранный")

    mode_option.select(GraphicsConfig.screen_mode)

    style_button(mode_option)
    graphics_panel.add_child(mode_option)

    mode_option.item_selected.connect(
        _on_mode_changed
    )

    _on_mode_changed(mode_option.selected)

    add_label(graphics_panel, "Ограничение FPS")

    fps_option = OptionButton.new()

    for fps in FPS_VALUES:
        if fps == 0:
            fps_option.add_item("Без ограничений")
        else:
            fps_option.add_item(str(fps))

    fps_option.select(
        maxi(0, FPS_VALUES.find(GraphicsConfig.fps_limit))
    )

    style_button(fps_option)
    graphics_panel.add_child(fps_option)

    vsync_check = CheckButton.new()
    vsync_check.text = "Вертикальная синхронизация"
    vsync_check.button_pressed = GraphicsConfig.vsync
    vsync_check.add_theme_font_size_override("font_size", 20)
    vsync_check.add_theme_color_override("font_color", GOLD)
    graphics_panel.add_child(vsync_check)


func build_audio_panel() -> void:
    add_audio_slider("Общая громкость", "Master")
    add_audio_slider("Музыка", "Music")
    add_audio_slider("Звуковые эффекты", "SFX")
    add_audio_slider("Звуки окружения", "Ambient")

    mute_check = CheckButton.new()
    mute_check.text = "Отключить весь звук"
    mute_check.button_pressed = AudioManager.muted

    mute_check.add_theme_font_size_override(
        "font_size", 20
    )

    mute_check.add_theme_color_override(
        "font_color", GOLD
    )

    mute_check.toggled.connect(_on_mute_changed)
    audio_panel.add_child(mute_check)

    var reset := Button.new()
    reset.text = "Сбросить настройки звука"
    style_button(reset)
    reset.pressed.connect(_on_audio_reset)
    audio_panel.add_child(reset)

    update_audio_controls()


func add_audio_slider(
    title: String,
    bus_name: String
) -> void:

    var row := HBoxContainer.new()
    audio_panel.add_child(row)

    var label := Label.new()
    label.text = title
    label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    label.add_theme_font_size_override("font_size", 20)
    label.add_theme_color_override("font_color", GOLD)
    row.add_child(label)

    var value_label := Label.new()
    value_label.custom_minimum_size.x = 70
    value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

    value_label.text = "%d%%" % int(
        AudioManager.get_volume(bus_name)
    )

    value_label.add_theme_font_size_override(
        "font_size", 20
    )

    value_label.add_theme_color_override(
        "font_color", GOLD
    )

    row.add_child(value_label)

    var slider := HSlider.new()
    slider.min_value = 0
    slider.max_value = 100
    slider.step = 1
    slider.custom_minimum_size.y = 28
    slider.value = AudioManager.get_volume(bus_name)

    var track_style := StyleBoxFlat.new()
    track_style.bg_color = Color("#30271c")
    track_style.border_color = BORDER
    track_style.set_border_width_all(1)
    track_style.set_corner_radius_all(4)
    track_style.content_margin_top = 5
    track_style.content_margin_bottom = 5

    var fill_style := StyleBoxFlat.new()
    fill_style.bg_color = GOLD
    fill_style.set_corner_radius_all(4)
    fill_style.content_margin_top = 5
    fill_style.content_margin_bottom = 5

    slider.add_theme_stylebox_override(
        "slider", track_style
    )

    slider.add_theme_stylebox_override(
        "grabber_area", fill_style
    )

    slider.add_theme_stylebox_override(
        "grabber_area_highlight", fill_style
    )

    slider.value_changed.connect(
        _on_audio_volume_changed.bind(bus_name)
    )

    audio_panel.add_child(slider)

    audio_sliders[bus_name] = slider
    audio_labels[bus_name] = value_label


func _on_audio_volume_changed(
    value: float,
    bus_name: String
) -> void:

    AudioManager.set_volume(bus_name, value)

    audio_labels[bus_name].text = "%d%%" % int(value)

    status_label.text = "Громкость изменена"


func _on_mute_changed(value: bool) -> void:
    AudioManager.set_muted(value)
    update_audio_controls()

    if value:
        status_label.text = "Звук отключён"
    else:
        status_label.text = "Звук включён"


func update_audio_controls() -> void:
    for bus_name in audio_sliders:
        var value := AudioManager.get_volume(bus_name)

        audio_sliders[bus_name].set_value_no_signal(value)
        audio_sliders[bus_name].editable = not AudioManager.muted

        audio_labels[bus_name].text = "%d%%" % int(value)

    mute_check.set_pressed_no_signal(AudioManager.muted)


func _on_audio_reset() -> void:
    AudioManager.reset_settings()
    update_audio_controls()

    status_label.text = "Настройки звука восстановлены"


func add_label(parent: Control, value: String) -> void:
    var label := Label.new()
    label.text = value
    label.add_theme_font_size_override("font_size", 20)
    label.add_theme_color_override("font_color", GOLD)
    parent.add_child(label)


func style_button(button: Button) -> void:
    button.custom_minimum_size.y = 44

    button.add_theme_font_size_override(
        "font_size", 20
    )

    button.add_theme_color_override("font_color", GOLD)
    button.add_theme_color_override("font_hover_color", GOLD)
    button.add_theme_color_override("font_pressed_color", GOLD)
    button.add_theme_color_override("font_focus_color", GOLD)

    var style := StyleBoxFlat.new()
    style.bg_color = Color("#30271c")
    style.border_color = BORDER
    style.set_border_width_all(2)
    style.set_corner_radius_all(4)

    button.add_theme_stylebox_override("normal", style)

    var hover := style.duplicate() as StyleBoxFlat
    hover.bg_color = Color("#51402a")

    button.add_theme_stylebox_override("hover", hover)

    var pressed := style.duplicate() as StyleBoxFlat
    pressed.bg_color = Color("#443522")
    pressed.border_color = GOLD

    button.add_theme_stylebox_override("pressed", pressed)
    button.add_theme_stylebox_override("hover_pressed", pressed)

    var focus := StyleBoxFlat.new()
    focus.bg_color = Color.TRANSPARENT
    focus.border_color = GOLD
    focus.set_border_width_all(1)
    focus.set_corner_radius_all(4)

    button.add_theme_stylebox_override("focus", focus)


func _on_mode_changed(index: int) -> void:
    resolution_option.disabled = index != 0


func _on_apply() -> void:
    if awaiting_confirmation:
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

    GraphicsConfig.resolution = RESOLUTIONS[
        resolution_option.selected
    ]

    GraphicsConfig.screen_mode = mode_option.selected

    GraphicsConfig.fps_limit = FPS_VALUES[
        fps_option.selected
    ]

    GraphicsConfig.vsync = vsync_check.button_pressed

    GraphicsConfig.apply_settings()

    awaiting_confirmation = true
    seconds_left = 15

    update_confirmation_text()

    confirmation_dialog.popup_centered(
        Vector2i(560, 320)
    )

    confirmation_timer.start()


func _on_back() -> void:
    if awaiting_confirmation:
        return

    AudioManager.save_settings()

    get_tree().change_scene_to_file(
        "res://ui/main_menu/main_menu.tscn"
    )


func create_confirmation_dialog() -> void:
    confirmation_dialog = ConfirmationDialog.new()
    confirmation_dialog.title = "Подтверждение настроек"
    confirmation_dialog.ok_button_text = "Сохранить"
    confirmation_dialog.cancel_button_text = "Отменить"
    confirmation_dialog.exclusive = true
    confirmation_dialog.unresizable = true
    confirmation_dialog.borderless = true

    var dialog_theme := Theme.new()
    dialog_theme.default_font_size = 20

    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color("#211c16")
    panel_style.border_color = BORDER
    panel_style.set_border_width_all(2)
    panel_style.set_corner_radius_all(6)
    panel_style.set_content_margin_all(24)
    panel_style.shadow_color = Color(0, 0, 0, 0.6)
    panel_style.shadow_size = 10

    dialog_theme.set_stylebox(
        "panel", "AcceptDialog", panel_style
    )

    dialog_theme.set_color(
        "font_color", "Label", GOLD
    )

    dialog_theme.set_color(
        "font_color", "Button", GOLD
    )

    confirmation_dialog.theme = dialog_theme

    add_child(confirmation_dialog)

    var dialog_label := confirmation_dialog.get_label()

    dialog_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    dialog_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER

    dialog_label.add_theme_font_size_override(
        "font_size", 22
    )

    style_button(confirmation_dialog.get_ok_button())
    style_button(confirmation_dialog.get_cancel_button())

    confirmation_dialog.get_ok_button().custom_minimum_size = Vector2(180, 48)
    confirmation_dialog.get_cancel_button().custom_minimum_size = Vector2(180, 48)

    confirmation_dialog.confirmed.connect(
        confirm_settings
    )

    confirmation_dialog.canceled.connect(
        restore_settings
    )

    confirmation_timer = Timer.new()
    confirmation_timer.wait_time = 1.0
    confirmation_timer.one_shot = false

    add_child(confirmation_timer)

    confirmation_timer.timeout.connect(
        _on_confirmation_tick
    )


func update_confirmation_text() -> void:
    confirmation_dialog.dialog_text = (
        "◆ Подтверждение настроек ◆\n\n"
        + "Сохранить новые настройки?\n\n"
        + "Автоматический возврат через\n"
        + "%d сек." % seconds_left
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

    resolution_option.select(
        maxi(0, RESOLUTIONS.find(GraphicsConfig.resolution))
    )

    mode_option.select(GraphicsConfig.screen_mode)

    fps_option.select(
        maxi(0, FPS_VALUES.find(GraphicsConfig.fps_limit))
    )

    vsync_check.button_pressed = GraphicsConfig.vsync

    _on_mode_changed(GraphicsConfig.screen_mode)

    status_label.text = "Предыдущие настройки восстановлены"
