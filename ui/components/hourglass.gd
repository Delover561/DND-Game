extends Control

var accent: Color = Color("#e5c181")
var glow: float = 0.65
var elapsed: float = 0.0

const GOLD := Color("#e5c181")
const FRAME := Color("#b69458")

const CYCLE: float = 3.8
const TURN_TIME: float = 0.65


func _ready() -> void:
    custom_minimum_size = Vector2(24, 24)
    mouse_filter = Control.MOUSE_FILTER_IGNORE


func _process(delta: float) -> void:
    if not is_visible_in_tree():
        return

    elapsed = fmod(elapsed + delta, CYCLE)
    queue_redraw()


func _draw() -> void:
    var center := size * 0.5
    var scale_factor := minf(size.x, size.y) / 40.0

    var turn_progress := clampf(
        (elapsed - (CYCLE - TURN_TIME)) / TURN_TIME,
        0.0,
        1.0
    )

    var sand := clampf(
        elapsed / (CYCLE - TURN_TIME),
        0.0,
        1.0
    )

    var angle := PI * smoothstep(
        0.0,
        1.0,
        turn_progress
    )

    draw_set_transform(
        center,
        angle,
        Vector2.ONE * scale_factor
    )

    var glass := PackedVector2Array([
        Vector2(-7, -11),
        Vector2(7, -11),
        Vector2(5, -5),
        Vector2(1, 0),
        Vector2(5, 5),
        Vector2(7, 11),
        Vector2(-7, 11),
        Vector2(-5, 5),
        Vector2(-1, 0),
        Vector2(-5, -5)
    ])

    draw_colored_polygon(
        glass,
        Color(1.0, 0.9, 0.7, 0.04)
    )

    var outline := glass.duplicate()
    outline.append(glass[0])

    draw_polyline(
        outline,
        FRAME,
        1.2,
        true
    )

    draw_line(
        Vector2(-9, -12),
        Vector2(9, -12),
        GOLD,
        2.5,
        true
    )

    draw_line(
        Vector2(-9, 12),
        Vector2(9, 12),
        GOLD,
        2.5,
        true
    )

    var sand_color := accent.lightened(
        glow * 0.25
    )

    if sand < 0.98:
        var top_y := lerpf(-9.0, -1.0, sand)
        var top_width := lerpf(5.5, 0.5, sand)

        draw_colored_polygon(
            PackedVector2Array([
                Vector2(-top_width, top_y),
                Vector2(top_width, top_y),
                Vector2(0, -1)
            ]),
            sand_color
        )

        var grain_y := fmod(
            elapsed * 10.0,
            9.0
        )

        draw_circle(
            Vector2(0, grain_y),
            0.8,
            sand_color
        )

    if sand > 0.02:
        var bottom_width := lerpf(
            0.5,
            5.5,
            sand
        )

        draw_colored_polygon(
            PackedVector2Array([
                Vector2(-bottom_width, 10),
                Vector2(bottom_width, 10),
                Vector2(0, 10 - sand * 8.0)
            ]),
            sand_color
        )

    draw_set_transform(Vector2.ZERO)