
extends Control

const GOLD = Color("#e5c181")
const BACKGROUND = Color("#141510")

var status_label: Label


func _ready() -> void:
    AudioManager.play_menu_music()
    build_menu()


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
    status_label.text = "Подключение — в разработке"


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
