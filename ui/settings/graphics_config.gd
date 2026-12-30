
extends Node

const SAVE_PATH = "user://settings.cfg"

var resolution := Vector2i(1280, 720)
var screen_mode: int = 0
var fps_limit: int = 60
var vsync: bool = true


func _ready() -> void:
    load_settings()
    apply_settings()


func apply_settings() -> void:
    var window := get_window()

    window.mode = Window.MODE_WINDOWED
    window.borderless = false

    match screen_mode:
        0:
            window.size = resolution

        1:
            window.borderless = true
            window.size = DisplayServer.screen_get_size(
                window.current_screen
            )
            window.position = DisplayServer.screen_get_position(
                window.current_screen
            )

        2:
            window.mode = Window.MODE_FULLSCREEN

    if screen_mode == 0:
        var area := DisplayServer.screen_get_usable_rect(
            window.current_screen
        )
        window.size = Vector2i(
            mini(resolution.x, area.size.x),
            mini(resolution.y, area.size.y)
        )
        window.position = area.position + (
            area.size - window.size
        ) / 2

    Engine.max_fps = fps_limit

    if vsync:
        DisplayServer.window_set_vsync_mode(
            DisplayServer.VSYNC_ENABLED
        )
    else:
        DisplayServer.window_set_vsync_mode(
            DisplayServer.VSYNC_DISABLED
        )


func save_settings() -> void:
    var config := ConfigFile.new()

    config.set_value("graphics", "resolution", resolution)
    config.set_value("graphics", "screen_mode", screen_mode)
    config.set_value("graphics", "fps_limit", fps_limit)
    config.set_value("graphics", "vsync", vsync)

    var error := config.save(SAVE_PATH)

    if error != OK:
        push_error("Не удалось сохранить настройки")


func load_settings() -> void:
    var config := ConfigFile.new()

    if config.load(SAVE_PATH) != OK:
        return

    resolution = config.get_value(
        "graphics", "resolution", Vector2i(1280, 720)
    )
    screen_mode = config.get_value(
        "graphics", "screen_mode", 0
    )
    fps_limit = config.get_value(
        "graphics", "fps_limit", 60
    )
    vsync = config.get_value(
        "graphics", "vsync", true
    )
