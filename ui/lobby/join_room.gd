extends Control

const GOLD = Color("#e5c181")
const BACKGROUND = Color("#141510")
const BORDER = Color("#937749")

var name_input: LineEdit
var address_input: LineEdit
var port_input: SpinBox
var status_label: Label
var connect_button: Button


func _ready() -> void:
    AudioManager.play_menu_music()

    build_interface()

    NetworkManager.connection_succeeded.connect(_on_connected)
    NetworkManager.connection_failed.connect(_on_failed)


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
    panel.add_theme_constant_override("separation", 12)
    center.add_child(panel)

    var title := Label.new()
    title.text = "ПРИСОЕДИНИТЬСЯ К ИГРЕ"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 32)
    title.add_theme_color_override("font_color", GOLD)
    panel.add_child(title)

    var subtitle := Label.new()
    subtitle.text = "Твоё приключение ждёт тебя"
    subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    subtitle.add_theme_color_override(
        "font_color", Color("#b4a58a")
    )
    panel.add_child(subtitle)

    panel.add_child(HSeparator.new())

    add_label(panel, "Имя авантюриста")

    name_input = LineEdit.new()
    name_input.placeholder_text = "Введите имя"
    name_input.max_length = 24
    style_input(name_input)
    panel.add_child(name_input)

    add_label(panel, "IP-адрес мастера")

    address_input = LineEdit.new()
    address_input.placeholder_text = "IP-адрес"
    address_input.text = "127.0.0.1"
    style_input(address_input)
    panel.add_child(address_input)

    add_label(panel, "Порт сервера")

    port_input = SpinBox.new()
    port_input.min_value = 1024
    port_input.max_value = 65535
    port_input.value = NetworkManager.DEFAULT_PORT
    style_input(port_input.get_line_edit())
    panel.add_child(port_input)

    status_label = Label.new()
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    status_label.add_theme_color_override("font_color", GOLD)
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

    connect_button = Button.new()
    connect_button.text = "Подключиться"
    connect_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    style_button(connect_button)
    connect_button.pressed.connect(_on_join)
    buttons.add_child(connect_button)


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

    button.add_theme_stylebox_override(
        "disabled", create_style(Color("#211c16"))
    )


func _on_join() -> void:
    var nickname := name_input.text.strip_edges()
    var address := address_input.text.strip_edges()

    if nickname.is_empty():
        status_label.text = "Введите имя авантюриста"
        return

    if address.is_empty():
        status_label.text = "Введите IP-адрес мастера"
        return

    connect_button.disabled = true
    status_label.text = "Подключение..."

    var error := NetworkManager.join_game(
        address,
        int(port_input.value),
        nickname
    )

    if error != OK:
        _on_failed()


func _on_connected() -> void:
    var error := get_tree().change_scene_to_file(
        "res://ui/lobby/lobby.tscn"
    )

    if error != OK:
        NetworkManager.disconnect_game()
        _on_failed()


func _on_failed() -> void:
    connect_button.disabled = false
    status_label.text = "Не удалось подключиться к комнате"


func _on_back() -> void:
    NetworkManager.disconnect_game()

    get_tree().change_scene_to_file(
        "res://ui/main_menu/main_menu.tscn"
    )