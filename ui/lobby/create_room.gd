extends Control

const GOLD = Color("#e5c181")
const BACKGROUND = Color("#141510")
const BORDER = Color("#937749")

var room_input: LineEdit
var name_input: LineEdit
var players_option: OptionButton
var port_input: SpinBox
var status_label: Label


func _ready() -> void:
    AudioManager.play_menu_music()
    build_interface()


func build_interface() -> void:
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

    var panel := VBoxContainer.new()
    panel.custom_minimum_size = Vector2(480, 0)
    panel.add_theme_constant_override("separation", 10)
    center.add_child(panel)

    var title := Label.new()
    title.text = "СОЗДАТЬ ПРИКЛЮЧЕНИЕ"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 32)
    title.add_theme_color_override("font_color", GOLD)
    panel.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "Собери свою команду авантюристов"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_color_override(
        "font_color", Color("#b4a58a")
    )
    panel.add_child(subtitle)

    panel.add_child(HSeparator.new())

    add_label(panel, "Название приключения")

    room_input = LineEdit.new()
    room_input.placeholder_text = "Название комнаты"
    room_input.text = "Новое приключение"
    room_input.max_length = 40
    style_input(room_input)
    panel.add_child(room_input)

    add_label(panel, "Имя мастера")

    name_input = LineEdit.new()
    name_input.placeholder_text = "Введите имя"
    name_input.text = "Dungeon Master"
    name_input.max_length = 24
    style_input(name_input)
    panel.add_child(name_input)

    add_label(panel, "Количество авантюристов")

    players_option = OptionButton.new()

    for count in range(1, 8):
        players_option.add_item(str(count), count)

    players_option.select(6)
    style_button(players_option)
    style_popup(players_option.get_popup())
    panel.add_child(players_option)
    add_label(panel, "Порт сервера")

    port_input = SpinBox.new()
    port_input.min_value = 1024
    port_input.max_value = 65535
    port_input.value = NetworkManager.DEFAULT_PORT
    port_input.custom_minimum_size.y = 42
    style_input(port_input.get_line_edit())
    panel.add_child(port_input)

    var info := Label.new()
    info.text = "Подключение по IP-адресу"
    info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    info.add_theme_color_override(
        "font_color", Color("#b4a58a")
    )
    panel.add_child(info)

    status_label = Label.new()
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.add_theme_color_override(
        "font_color", Color("#e88b7b")
    )
    panel.add_child(status_label)

    var buttons := HBoxContainer.new()
    buttons.add_theme_constant_override("separation", 12)
    panel.add_child(buttons)

    var back_button := Button.new()
    back_button.text = "Назад"
    back_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    style_button(back_button)
    back_button.pressed.connect(_on_back)
    buttons.add_child(back_button)

    var create_button := Button.new()
    create_button.text = "Создать комнату"
    create_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    style_button(create_button)
    create_button.pressed.connect(_on_create)
    buttons.add_child(create_button)


func add_label(parent: VBoxContainer, value: String) -> void:
    var label := Label.new()
    label.text = value
    label.add_theme_font_size_override("font_size", 18)
    label.add_theme_color_override("font_color", GOLD)
    parent.add_child(label)


func create_style(color: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.border_color = BORDER
    style.set_border_width_all(2)
    style.set_corner_radius_all(4)
    style.content_margin_left = 12
    style.content_margin_right = 12
    return style


func style_input(input: LineEdit) -> void:
    input.custom_minimum_size.y = 42
    input.add_theme_font_size_override("font_size", 18)
    input.add_theme_color_override("font_color", GOLD)
    input.add_theme_stylebox_override(
        "normal", create_style(Color("#211c16"))
    )
    input.add_theme_stylebox_override(
        "focus", create_style(Color("#30271c"))
    )


func style_button(button: Button) -> void:
    button.custom_minimum_size.y = 44
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

    button.add_theme_font_size_override("font_size", 18)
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


func _on_create() -> void:
    var room := room_input.text.strip_edges()
    var master := name_input.text.strip_edges()

    if room.is_empty():
        status_label.text = "Введите название приключения"
        return

    if master.is_empty():
        status_label.text = "Введите имя мастера"
        return

    var port := int(port_input.value)
    var max_players := players_option.get_selected_id()

    var error := NetworkManager.host_game(
        port,
        max_players
    )

    if error != OK:
        status_label.text = "Не удалось создать комнату"
        return

    NetworkManager.room_name = room
    NetworkManager.player_name = master

    var scene_error := get_tree().change_scene_to_file(
        "res://ui/lobby/lobby.tscn"
    )

    if scene_error != OK:
        NetworkManager.disconnect_game()
        status_label.text = "Не удалось открыть лобби"


func _on_back() -> void:
    get_tree().change_scene_to_file(
        "res://ui/main_menu/main_menu.tscn"
    )

func style_popup(popup: PopupMenu) -> void:
    popup.add_theme_stylebox_override(
        "panel", create_style(Color("#211c16"))
    )

    popup.add_theme_stylebox_override(
        "hover", create_style(Color("#51402a"))
    )

    popup.add_theme_color_override("font_color", GOLD)
    popup.add_theme_color_override("font_hover_color", Color.WHITE)
    popup.add_theme_color_override("font_pressed_color", GOLD)

    popup.add_theme_font_size_override("font_size", 18)
    popup.add_theme_constant_override("v_separation", 10)