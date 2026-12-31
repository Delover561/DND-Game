extends Node

signal theme_changed

const SAVE_PATH = "user://interface.cfg"

const DEFAULT_THEME = 0
const DEFAULT_GLOW = 0.65

const THEMES = [
    {
        "name": "Древнее золото",
        "accent": Color("#e5c181"),
        "background": Color("#141510"),
        "panel": Color("#211c16"),
        "border": Color("#937749")
    },
    {
        "name": "Лунное серебро",
        "accent": Color("#c4d2e5"),
        "background": Color("#111720"),
        "panel": Color("#202833"),
        "border": Color("#78889f")
    },
    {
        "name": "Магический аметист",
        "accent": Color("#b698df"),
        "background": Color("#1a1324"),
        "panel": Color("#291e38"),
        "border": Color("#79609d")
    },
    {
        "name": "Ледяной сапфир",
        "accent": Color("#78b5e5"),
        "background": Color("#101b29"),
        "panel": Color("#192b40"),
        "border": Color("#497aa3")
    },
    {
        "name": "Лесной изумруд",
        "accent": Color("#79b69b"),
        "background": Color("#101e19"),
        "panel": Color("#1b3028"),
        "border": Color("#4c8069")
    },
    {
        "name": "Алый рубин",
        "accent": Color("#d17c86"),
        "background": Color("#241317"),
        "panel": Color("#381f26"),
        "border": Color("#96515e")
    }
]

var selected_theme: int = DEFAULT_THEME
var glow_intensity: float = DEFAULT_GLOW


func _ready() -> void:
    load_settings()


func get_theme_names() -> PackedStringArray:
    var names := PackedStringArray()

    for item in THEMES:
        names.append(str(item["name"]))

    return names


func get_palette() -> Dictionary:
    return THEMES[selected_theme].duplicate()


func get_accent() -> Color:
    return THEMES[selected_theme]["accent"]


func get_background() -> Color:
    return THEMES[selected_theme]["background"]


func get_panel_color() -> Color:
    return THEMES[selected_theme]["panel"]


func get_border() -> Color:
    return THEMES[selected_theme]["border"]


func get_glow_color() -> Color:
    var color := get_accent()
    color.a = glow_intensity * 0.4

    return color


func set_theme(index: int) -> void:
    selected_theme = clampi(
        index, 0, THEMES.size() - 1
    )

    theme_changed.emit()


func set_glow(value: float) -> void:
    glow_intensity = clampf(value, 0.0, 1.0)

    theme_changed.emit()


func apply_settings(
    theme_index: int,
    glow: float
) -> void:

    selected_theme = clampi(
        theme_index, 0, THEMES.size() - 1
    )

    glow_intensity = clampf(glow, 0.0, 1.0)

    theme_changed.emit()


func reset_settings() -> void:
    apply_settings(DEFAULT_THEME, DEFAULT_GLOW)


func create_panel_style(
    background: Color,
    border_width: int = 2,
    glow: bool = false
) -> StyleBoxFlat:

    var style := StyleBoxFlat.new()

    style.bg_color = background
    style.border_color = get_border()

    style.set_border_width_all(border_width)
    style.set_corner_radius_all(5)

    style.content_margin_left = 16
    style.content_margin_right = 16
    style.content_margin_top = 8
    style.content_margin_bottom = 8

    if glow:
        style.shadow_color = get_glow_color()
        style.shadow_size = int(
            round(12.0 * glow_intensity)
        )
        style.shadow_offset = Vector2.ZERO

    return style


func style_button(button: Button) -> void:
    button.custom_minimum_size.y = 44

    button.mouse_default_cursor_shape = (
        Control.CURSOR_POINTING_HAND
    )

    var accent := get_accent()
    var panel := get_panel_color()

    button.add_theme_font_size_override(
        "font_size", 18
    )

    button.add_theme_color_override(
        "font_color", accent
    )

    button.add_theme_color_override(
        "font_hover_color", accent.lightened(0.2)
    )

    button.add_theme_color_override(
        "font_pressed_color", accent
    )

    button.add_theme_color_override(
        "font_focus_color", accent
    )

    button.add_theme_color_override(
        "font_disabled_color", accent.darkened(0.55)
    )

    var normal := create_panel_style(panel)

    var hover := create_panel_style(
        panel.lerp(accent, 0.12),
        2,
        true
    )

    hover.border_color = accent

    var pressed := create_panel_style(
        panel.lerp(accent, 0.20),
        2,
        true
    )

    pressed.border_color = accent

    var disabled := create_panel_style(
        panel.darkened(0.25)
    )

    disabled.border_color = get_border().darkened(0.5)

    var focus := StyleBoxFlat.new()

    focus.bg_color = Color.TRANSPARENT
    focus.border_color = accent
    focus.set_border_width_all(1)
    focus.set_corner_radius_all(5)

    button.add_theme_stylebox_override(
        "normal", normal
    )

    button.add_theme_stylebox_override(
        "hover", hover
    )

    button.add_theme_stylebox_override(
        "pressed", pressed
    )

    button.add_theme_stylebox_override(
        "hover_pressed", pressed
    )

    button.add_theme_stylebox_override(
        "disabled", disabled
    )

    button.add_theme_stylebox_override(
        "focus", focus
    )


func save_settings() -> void:
    var config := ConfigFile.new()

    config.set_value(
        "interface", "theme", selected_theme
    )

    config.set_value(
        "interface", "glow", glow_intensity
    )

    var error := config.save(SAVE_PATH)

    if error != OK:
        push_error(
            "Не удалось сохранить настройки интерфейса"
        )


func load_settings() -> void:
    var config := ConfigFile.new()

    if config.load(SAVE_PATH) != OK:
        return

    selected_theme = clampi(
        int(config.get_value(
            "interface", "theme", DEFAULT_THEME
        )),
        0,
        THEMES.size() - 1
    )

    glow_intensity = clampf(
        float(config.get_value(
            "interface", "glow", DEFAULT_GLOW
        )),
        0.0,
        1.0
    )
