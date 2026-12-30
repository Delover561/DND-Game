
extends Control

const GOLD = Color("#e5c181")
const BACKGROUND = Color("#141510")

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


func _ready() -> void:
    build_interface()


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
    panel.custom_minimum_size.x = 480
    panel.add_theme_constant_override("separation", 12)
    center.add_child(panel)

    var title := Label.new()
    title.text = "НАСТРОЙКИ"
    title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    title.add_theme_font_size_override("font_size", 42)
    title.add_theme_color_override("font_color", GOLD)
    panel.add_child(title)

    add_label(panel, "Разрешение экрана")

    resolution_option = OptionButton.new()

    for resolution in RESOLUTIONS:
        resolution_option.add_item(
            "%d x %d" % [resolution.x, resolution.y]
        )

    resolution_option.select(
        maxi(0, RESOLUTIONS.find(GraphicsConfig.resolution))
    )

    style_button(resolution_option)
    panel.add_child(resolution_option)

    add_label(panel, "Режим экрана")

    mode_option = OptionButton.new()
    mode_option.add_item("Оконный")
    mode_option.add_item("Без рамки")
    mode_option.add_item("Полноэкранный")
    mode_option.select(GraphicsConfig.screen_mode)
    style_button(mode_option)
    panel.add_child(mode_option)

    mode_option.item_selected.connect(
        _on_mode_changed
    )
    _on_mode_changed(mode_option.selected)

    add_label(panel, "Ограничение FPS")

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
    panel.add_child(fps_option)

    vsync_check = CheckButton.new()
    vsync_check.text = "Вертикальная синхронизация"
    vsync_check.button_pressed = GraphicsConfig.vsync
    vsync_check.add_theme_font_size_override("font_size", 20)
    panel.add_child(vsync_check)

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


func add_label(parent: Control, value: String) -> void:
    var label := Label.new()
    label.text = value
    label.add_theme_font_size_override("font_size", 20)
    label.add_theme_color_override("font_color", GOLD)
    parent.add_child(label)


func style_button(button: Button) -> void:
    button.custom_minimum_size.y = 44
    button.add_theme_font_size_override("font_size", 20)
    button.add_theme_color_override("font_color", GOLD)

    var style := StyleBoxFlat.new()
    style.bg_color = Color("#30271c")
    style.border_color = Color("#937749")
    style.set_border_width_all(2)
    style.set_corner_radius_all(4)

    button.add_theme_stylebox_override("normal", style)

    var hover := style.duplicate() as StyleBoxFlat
    hover.bg_color = Color("#51402a")
    button.add_theme_stylebox_override("hover", hover)


func _on_mode_changed(index: int) -> void:
    resolution_option.disabled = index != 0


func _on_apply() -> void:
    GraphicsConfig.resolution = RESOLUTIONS[
        resolution_option.selected
    ]

    GraphicsConfig.screen_mode = mode_option.selected

    GraphicsConfig.fps_limit = FPS_VALUES[
        fps_option.selected
    ]

    GraphicsConfig.vsync = vsync_check.button_pressed

    GraphicsConfig.apply_settings()
    GraphicsConfig.save_settings()

    status_label.text = "Настройки применены"


func _on_back() -> void:
    get_tree().change_scene_to_file(
        "res://ui/main_menu/main_menu.tscn"
    )
