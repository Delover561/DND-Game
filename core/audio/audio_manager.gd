
extends Node

const CONFIG_PATH = "user://audio_settings.cfg"

const DEFAULT_VOLUMES = {
    "Master": 100.0,
    "Music": 70.0,
    "SFX": 80.0,
    "Ambient": 60.0
}

var volumes: Dictionary = DEFAULT_VOLUMES.duplicate()
var muted: bool = false

var music_player: AudioStreamPlayer
var ambient_player: AudioStreamPlayer

var current_track: String = ""
var music_loop: bool = true

const MENU_MUSIC = "res://assets/audio/music/menu/main_menu.mp3"
const LOBBY_MUSIC = "res://assets/audio/music/lobby/lobby.mp3"

const FADE_DURATION: float = 1.5

var music_tween: Tween

func _ready() -> void:
    create_audio_buses()
    create_audio_players()
    load_settings()
    apply_settings()


func create_audio_buses() -> void:
    for bus_name in ["Music", "SFX", "Ambient"]:
        if AudioServer.get_bus_index(bus_name) == -1:
            AudioServer.add_bus()

            var index := AudioServer.bus_count - 1

            AudioServer.set_bus_name(index, bus_name)
            AudioServer.set_bus_send(index, "Master")


func create_audio_players() -> void:
    music_player = AudioStreamPlayer.new()
    music_player.bus = "Music"
    add_child(music_player)

    music_player.finished.connect(_on_music_finished)

    ambient_player = AudioStreamPlayer.new()
    ambient_player.bus = "Ambient"
    add_child(ambient_player)


func set_volume(bus_name: String, value: float) -> void:
    if not volumes.has(bus_name):
        return

    volumes[bus_name] = clampf(value, 0.0, 100.0)
    apply_settings()


func get_volume(bus_name: String) -> float:
    return float(volumes.get(bus_name, 100.0))


func set_muted(value: bool) -> void:
    muted = value
    apply_settings()


func apply_settings() -> void:
    for bus_name in volumes:
        var index := AudioServer.get_bus_index(bus_name)

        if index == -1:
            continue

        var value := float(volumes[bus_name]) / 100.0

        AudioServer.set_bus_volume_db(
            index,
            linear_to_db(maxf(value, 0.0001))
        )

        AudioServer.set_bus_mute(
            index,
            value <= 0.0 or (bus_name == "Master" and muted)
        )


func save_settings() -> void:
    var config := ConfigFile.new()

    for bus_name in volumes:
        config.set_value(
            "volume",
            bus_name,
            volumes[bus_name]
        )

    config.set_value("audio", "muted", muted)
    config.save(CONFIG_PATH)


func load_settings() -> void:
    var config := ConfigFile.new()

    if config.load(CONFIG_PATH) != OK:
        return

    for bus_name in DEFAULT_VOLUMES:
        volumes[bus_name] = clampf(
            float(config.get_value(
                "volume",
                bus_name,
                DEFAULT_VOLUMES[bus_name]
            )),
            0.0,
            100.0
        )

    muted = bool(config.get_value("audio", "muted", false))


func reset_settings() -> void:
    volumes = DEFAULT_VOLUMES.duplicate()
    muted = false

    apply_settings()
    save_settings()


func play_music(path: String, loop: bool = true) -> void:
    if current_track == path and music_player.playing:
        music_loop = loop
        music_player.stream_paused = false
        return

    if not ResourceLoader.exists(path):
        push_warning("Music file not found: " + path)
        return

    var stream := load(path) as AudioStream

    if stream == null:
        return

    music_player.stop()
    music_player.stream = stream
    music_player.stream_paused = false

    current_track = path
    music_loop = loop

    music_player.play()


func pause_music() -> void:
    music_player.stream_paused = true


func resume_music() -> void:
    music_player.stream_paused = false


func stop_music() -> void:
    music_player.stop()
    music_player.stream_paused = false
    current_track = ""


func _on_music_finished() -> void:
    if music_loop and current_track != "":
        music_player.play()

func play_menu_music() -> void:
    play_music_smooth(MENU_MUSIC)


func play_lobby_music() -> void:
    play_music_smooth(LOBBY_MUSIC)


func play_music_smooth(
    path: String,
    loop: bool = true
) -> void:

    if not ResourceLoader.exists(path):
        push_warning("Music file not found: " + path)
        return

    if music_tween != null and music_tween.is_valid():
        music_tween.kill()

    if current_track == path and music_player.playing:
        music_loop = loop
        music_player.stream_paused = false

        music_tween = create_tween()
        music_tween.tween_property(
            music_player,
            "volume_db",
            0.0,
            FADE_DURATION
        )
        return

    music_tween = create_tween()

    if music_player.playing:
        music_tween.tween_property(
            music_player,
            "volume_db",
            -60.0,
            FADE_DURATION
        )

    music_tween.tween_callback(
        func():
            music_player.volume_db = -60.0
            play_music(path, loop)
    )

    music_tween.tween_property(
        music_player,
        "volume_db",
        0.0,
        FADE_DURATION
    )