
extends Control

const GOLD = Color("#e5c181")
const BACKGROUND = Color("#141510")

var status_label: Label


func _ready() -> void:
    AudioManager.play_menu_music()
    build_menu()

    if not NetworkManager.disconnect_message.is_empty():
        show_disconnect_dialog()

func build_menu() -> void:
    var background := ColorRect.new()
    background.color = BACKGROUND
    background.mouse_filter = Control.MOUSE_FILTER_IGNORE
    add_child(background)
    background.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var center := CenterContainer.new()
    add_child(center)
    center.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var menu := VBoxContainer.new()
    menu.custom_minimum_size = Vector2(360, 0)
    menu.add_theme_constant_override("separation", 12)
    center.add_child(menu)

    var title := Label.new()
    title.text = "DND-GAME"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 56)
    title.add_theme_color_override("font_color", GOLD)
    menu.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "Твоё приключение начинается здесь"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_font_size_override("font_size", 18)
    subtitle.add_theme_color_override(
        "font_color", Color("#b4a58a")
    )
    menu.add_child(subtitle)

    var spacer := Control.new()
    spacer.custom_minimum_size.y = 20
    menu.add_child(spacer)

    add_menu_button(
        menu, "Создать приключение", _on_create_game
    )
    add_menu_button(
        menu, "Присоединиться к игре", _on_join_game
    )
    add_menu_button(
        menu, "Мои персонажи", _on_characters
    )
    add_menu_button(
        menu, "Настройки", _on_settings
    )
    add_menu_button(
        menu, "Авторы", _on_credits
    )
    add_menu_button(
        menu, "Выход", _on_exit
    )

    status_label = Label.new()
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.add_theme_font_size_override("font_size", 16)
    status_label.add_theme_color_override("font_color", GOLD)
    menu.add_child(status_label)

    var version := Label.new()
    version.text = "v0.0.1 Alpha"
    version.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    version.add_theme_color_override(
        "font_color", Color("#8f8574")
    )
    add_child(version)
    version.set_anchors_and_offsets_preset(
        Control.PRESET_BOTTOM_RIGHT
    )
    version.offset_left = -220
    version.offset_top = -40
    version.offset_right = -20
    version.offset_bottom = -10


func add_menu_button(
    parent: VBoxContainer,
    button_text: String,
    action: Callable
) -> void:
    var button := Button.new()
    button.text = button_text
    button.custom_minimum_size = Vector2(360, 48)
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

    button.add_theme_font_size_override("font_size", 22)
    button.add_theme_color_override("font_color", GOLD)
    button.add_theme_color_override("font_hover_color", Color.WHITE)
    button.add_theme_color_override("font_pressed_color", GOLD)

    button.add_theme_stylebox_override(
        "normal", create_style(Color("#30271c"))
    )
    button.add_theme_stylebox_override(
        "hover", create_style(Color("#51402a"))
    )
    button.add_theme_stylebox_override(
        "pressed", create_style(Color("#211b14"))
    )

    button.pressed.connect(action)
    parent.add_child(button)


func create_style(background_color: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = background_color
    style.border_color = Color("#937749")
    style.set_border_width_all(2)
    style.set_corner_radius_all(4)
    return style


func _on_create_game() -> void:
    get_tree().change_scene_to_file(
        "res://ui/lobby/create_room.tscn"
    )

func _on_join_game() -> void:
    get_tree().change_scene_to_file(
        "res://ui/lobby/join_room.tscn"
    )

func _on_characters() -> void:
    status_label.text = "Редактор персонажей — в разработке"


func _on_settings() -> void:
    get_tree().change_scene_to_file(
        "res://ui/settings/settings.tscn"
    )

func _on_credits() -> void:
    status_label.text = "Команда разработчиков DND-Game"


func _on_exit() -> void:
    get_tree().quit()

func show_disconnect_dialog() -> void:
    var overlay := ColorRect.new()
    overlay.color = Color(0.0, 0.0, 0.0, 0.75)
    overlay.mouse_filter = Control.MOUSE_FILTER_STOP
    overlay.z_index = 100

    add_child(overlay)

    overlay.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var center := CenterContainer.new()
    overlay.add_child(center)

    center.set_anchors_and_offsets_preset(
        Control.PRESET_FULL_RECT
    )

    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(580, 280)

    var panel_style := create_style(Color("#211c16"))

    panel_style.content_margin_left = 30
    panel_style.content_margin_right = 30
    panel_style.content_margin_top = 24
    panel_style.content_margin_bottom = 24

    panel.add_theme_stylebox_override(
        "panel", panel_style
    )

    center.add_child(panel)

    var content := VBoxContainer.new()
    content.add_theme_constant_override("separation", 20)
    panel.add_child(content)

    var title := Label.new()
    title.text = "ПРИКЛЮЧЕНИЕ ЗАВЕРШЕНО"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

    title.add_theme_font_size_override("font_size", 26)
    title.add_theme_color_override("font_color", GOLD)

    content.add_child(title)

    var separator := HSeparator.new()

    var separator_style := StyleBoxLine.new()
    separator_style.color = Color("#937749")
    separator_style.thickness = 2

    separator.add_theme_stylebox_override(
        "separator", separator_style
    )

    content.add_child(separator)

    var message := Label.new()
    message.text = NetworkManager.disconnect_message
    message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    message.custom_minimum_size = Vector2(500, 70)

    message.add_theme_font_size_override("font_size", 19)
    message.add_theme_color_override("font_color", GOLD)

    content.add_child(message)

    NetworkManager.disconnect_message = ""

    var button_center := CenterContainer.new()
    content.add_child(button_center)

    var button := Button.new()
    button.text = "Понятно"
    button.custom_minimum_size = Vector2(220, 48)

    button.mouse_default_cursor_shape = (
        Control.CURSOR_POINTING_HAND
    )

    button.add_theme_font_size_override("font_size", 22)
    button.add_theme_color_override("font_color", GOLD)
    button.add_theme_color_override("font_hover_color", Color.WHITE)

    button.add_theme_stylebox_override(
        "normal", create_style(Color("#30271c"))
    )

    button.add_theme_stylebox_override(
        "hover", create_style(Color("#51402a"))
    )

    button.add_theme_stylebox_override(
        "pressed", create_style(Color("#211b14"))
    )

    button.add_theme_stylebox_override(
        "focus", StyleBoxEmpty.new()
    )

    button_center.add_child(button)

    button.pressed.connect(overlay.queue_free)

    button.grab_focus()