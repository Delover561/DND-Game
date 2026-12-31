extends Control

const GOLD = Color("#e5c181")
const BACKGROUND = Color("#141510")
const BORDER = Color("#937749")

var players_label: Label
var slots_container: VBoxContainer


func _ready() -> void:
    AudioManager.play_lobby_music()

    build_interface()
    update_players()

    NetworkManager.player_connected.connect(
        _on_players_changed
    )

    NetworkManager.player_disconnected.connect(
        _on_players_changed
    )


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
        "Мастер: " + NetworkManager.player_name,
        22
    )

    var addresses := NetworkManager.get_local_addresses()

    var address_text := "127.0.0.1"

    if not addresses.is_empty():
        address_text = ", ".join(addresses)

    add_label(
        panel,
        "IP: " + address_text,
        16
    )

    add_label(
        panel,
        "Порт: " + str(NetworkManager.server_port),
        16
    )

    panel.add_child(HSeparator.new())

    add_label(panel, "Авантюристы", 22)

    slots_container = VBoxContainer.new()
    slots_container.add_theme_constant_override(
        "separation", 5
    )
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

    var start_button := Button.new()
    start_button.text = "Начать приключение"
    start_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
    style_button(start_button)
    start_button.disabled = true
    buttons.add_child(start_button)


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
    var peers := multiplayer.get_peers()

    players_label.text = (
        "Участники: "
        + str(NetworkManager.get_player_count())
        + " / "
        + str(NetworkManager.room_max_players + 1)
    )

    for child in slots_container.get_children():
        slots_container.remove_child(child)
        child.queue_free()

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

        if index < peers.size():
            label.text = "Игрок #" + str(peers[index])
            label.add_theme_color_override(
                "font_color", Color("#8fc98a")
            )
        else:
            label.text = "Ожидание авантюриста..."
            label.add_theme_color_override(
                "font_color", Color("#8f8574")
            )

        slot.add_child(label)


func _on_players_changed(_peer_id: int) -> void:
    call_deferred("update_players")


func _on_leave() -> void:
    NetworkManager.disconnect_game()

    get_tree().change_scene_to_file(
        "res://ui/main_menu/main_menu.tscn"
    )