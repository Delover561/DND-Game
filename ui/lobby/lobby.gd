extends Control

const GOLD = Color("#e5c181")
const BACKGROUND = Color("#141510")
const BORDER = Color("#937749")

var players_label: Label
var slots_container: VBoxContainer


func _ready() -> void:
    AudioManager.play_lobby_music()

    if NetworkManager.is_host:
        NetworkManager.initialize_host()

    build_interface()
    update_players()

    NetworkManager.players_updated.connect(update_players)
    NetworkManager.connection_lost.connect(_on_connection_lost)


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
    panel.custom_minimum_size = Vector2(600, 0)
    panel.add_theme_constant_override("separation", 8)
    center.add_child(panel)

    add_label(panel, "ЗАЛ ПРИКЛЮЧЕНИЙ", 36)
    add_label(panel, NetworkManager.room_name, 24)

    players_label = add_label(panel, "", 18)

    panel.add_child(HSeparator.new())

    add_label(
        panel,
        "Мастер: " + NetworkManager.master_name,
        22
    )

    var address_text := NetworkManager.server_address

    if NetworkManager.is_host:
        var addresses := NetworkManager.get_local_addresses()
        address_text = "127.0.0.1"

        if not addresses.is_empty():
            address_text = ", ".join(addresses)

    add_label(panel, "IP: " + address_text, 16)

    add_label(
        panel,
        "Порт: " + str(NetworkManager.server_port),
        16
    )

    panel.add_child(HSeparator.new())

    add_label(panel, "Авантюристы", 22)

    slots_container = VBoxContainer.new()
    slots_container.add_theme_constant_override("separation", 5)
    panel.add_child(slots_container)

    panel.add_child(HSeparator.new())

    var buttons := HBoxContainer.new()
    buttons.add_theme_constant_override("separation", 12)
    panel.add_child(buttons)

    var leave_button := Button.new()
    leave_button.text = "Покинуть комнату"
    leave_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    style_button(leave_button)
    leave_button.pressed.connect(_on_leave)
    buttons.add_child(leave_button)

    if NetworkManager.is_host:
        var start_button := Button.new()
        start_button.text = "Начать приключение"
        start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        style_button(start_button)
        start_button.disabled = true
        buttons.add_child(start_button)
    else:
        var ready_button := Button.new()
        ready_button.text = "Готов"
        ready_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
        style_button(ready_button)
        ready_button.disabled = true
        buttons.add_child(ready_button)


func add_label(
    parent: VBoxContainer,
    value: String,
    font_size: int
) -> Label:
    var label := Label.new()
    label.text = value
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", GOLD)
    parent.add_child(label)

    return label


func create_style(color: Color) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = color
    style.border_color = BORDER
    style.set_border_width_all(2)
    style.set_corner_radius_all(4)
    return style


func style_button(button: Button) -> void:
    button.custom_minimum_size.y = 44
    button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

    button.add_theme_font_size_override("font_size", 18)
    button.add_theme_color_override("font_color", GOLD)

    button.add_theme_stylebox_override(
        "normal", create_style(Color("#30271c"))
    )

    button.add_theme_stylebox_override(
        "hover", create_style(Color("#51402a"))
    )

    button.add_theme_stylebox_override(
        "pressed", create_style(Color("#211b14"))
    )


func update_players() -> void:
    players_label.text = (
        "Участники: "
        + str(NetworkManager.get_player_count())
        + " / "
        + str(NetworkManager.room_max_players + 1)
    )

    for child in slots_container.get_children():
        slots_container.remove_child(child)
        child.queue_free()

    var adventurers: Array[String] = []

    for peer_id in NetworkManager.players:
        if peer_id != 1:
            var player: Dictionary = NetworkManager.players[peer_id]
            adventurers.append(str(player["name"]))

    for index in range(NetworkManager.room_max_players):
        var slot := PanelContainer.new()

        slot.add_theme_stylebox_override(
            "panel", create_style(Color("#211c16"))
        )

        slot.custom_minimum_size.y = 32
        slots_container.add_child(slot)

        var label := Label.new()
        label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
        label.add_theme_font_size_override("font_size", 16)

        if index < adventurers.size():
            label.text = adventurers[index] + " — подключён"
            label.add_theme_color_override(
                "font_color", Color("#8fc98a")
            )
        else:
            label.text = "Ожидание авантюриста..."
            label.add_theme_color_override(
                "font_color", Color("#8f8574")
            )

        slot.add_child(label)


func _on_leave() -> void:
    NetworkManager.disconnect_game()

    get_tree().change_scene_to_file(
        "res://ui/main_menu/main_menu.tscn"
    )


func _on_connection_lost() -> void:
    NetworkManager.disconnect_message = (
        "Мастер покинул комнату или потерял соединение.\n"
        + "Вы были возвращены в главное меню."
    )

    get_tree().change_scene_to_file(
        "res://ui/main_menu/main_menu.tscn"
    )