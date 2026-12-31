extends Control
## Animated magical artifact. Only its energy and crystals use the magic palette.

const GOLD := Color("#e5c181")
const BORDER := Color("#937749")
const METAL := Color("#30271c")
const DARK := Color("#0c0e0b")

var accent: Color = GOLD
var glow: float = 0.65
var ready_count: int = 0
var total_count: int = 0
var target: float = 0.0
var displayed: float = 0.0
var phase: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(220, 48)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_progress(ready_players: int, total_players: int) -> void:
	total_count = maxi(0, total_players)
	ready_count = clampi(ready_players, 0, total_count)
	target = float(ready_count) / float(total_count) if total_count > 0 else 0.0
	queue_redraw()


func set_magic(color: Color, strength: float) -> void:
	accent = color
	glow = clampf(strength, 0.0, 1.0)
	queue_redraw()


func _process(delta: float) -> void:
	phase = fmod(phase + delta * 42.0, 100000.0)
	displayed = move_toward(displayed, target, delta * 1.4)
	queue_redraw()


func _draw() -> void:
	var center_y := size.y * 0.5 + 2.0
	var x0 := 24.0
	var x1 := size.x - 24.0
	var width := maxf(0.0, x1 - x0)
	if width < 10:
		return
	var outer := PackedVector2Array([
		Vector2(x0 - 4, center_y - 13), Vector2(x1 + 4, center_y - 13),
		Vector2(x1 + 13, center_y), Vector2(x1 + 4, center_y + 13),
		Vector2(x0 - 4, center_y + 13), Vector2(x0 - 13, center_y),
		Vector2(x0 - 4, center_y - 13)
	])
	var pulse := 0.75 + 0.25 * sin(phase * 0.09)
	if displayed > 0.001 and glow > 0.0:
		for index in range(5, 0, -1):
			var halo := accent
			halo.a = glow * 0.033 * pulse
			var extra := float(index) * 1.6
			draw_rect(Rect2(x0 - extra, center_y - 8 - extra,
				width * displayed + extra * 2, 16 + extra * 2), halo)
	draw_colored_polygon(outer, METAL)
	draw_polyline(outer, BORDER, 1.5, true)
	draw_rect(Rect2(x0, center_y - 8, width, 16), DARK)
	draw_rect(Rect2(x0, center_y - 8, width, 16), GOLD.darkened(0.33), false, 1.0)

	# Horizontal bands give the energy a luminous core. Moving streaks
	# remain inside the filled area.
	var filled := width * displayed
	if filled > 0.2:
		for band in range(8):
			var distance := absf(float(band) - 3.5) / 3.5
			var color := accent.lerp(Color.WHITE, (1.0 - distance) * 0.38 * glow)
			color = color.darkened(distance * 0.27)
			draw_rect(Rect2(x0, center_y - 7 + band * 1.75, filled, 1.8), color)
		for index in range(ceili(width / 30.0) + 1):
			var x := x0 + fmod(float(index) * 30.0 + phase, width)
			if x + 7.0 < x0 + filled:
				var streak := accent.lightened(0.65)
				streak.a = 0.12 + glow * 0.35
				draw_polyline(PackedVector2Array([
					Vector2(x, center_y - 6), Vector2(x + 6, center_y),
					Vector2(x, center_y + 6)
				]), streak, 1.0, true)
		if filled < width - 1.0:
			var edge := accent.lightened(0.45 * glow)
			draw_line(Vector2(x0 + filled, center_y - 7), Vector2(x0 + filled, center_y + 7), edge, 1.5, true)

	# The number of segments follows connected adventurers, not empty slots.
	if total_count > 1:
		for index in range(1, total_count):
			var marker_x := x0 + width * float(index) / float(total_count)
			draw_line(Vector2(marker_x, center_y - 10), Vector2(marker_x, center_y + 10), BORDER, 1.3, true)
			draw_line(Vector2(marker_x - 2, center_y - 14), Vector2(marker_x + 2, center_y - 14), GOLD, 0.8, true)

	draw_crystal(Vector2(x0 - 10, center_y), Vector2(8, 15), pulse)
	draw_crystal(Vector2(x1 + 10, center_y), Vector2(8, 15), pulse)
	draw_crystal(Vector2(size.x * 0.5, center_y - 17), Vector2(6, 6), pulse)


func draw_crystal(center: Vector2, dimensions: Vector2, pulse: float) -> void:
	var top := center + Vector2(0, -dimensions.y)
	var right := center + Vector2(dimensions.x, 0)
	var bottom := center + Vector2(0, dimensions.y)
	var left := center + Vector2(-dimensions.x, 0)
	for index in range(4, 0, -1):
		var halo := accent
		halo.a = glow * pulse * 0.03
		draw_circle(center, dimensions.length() + float(index), halo)
	draw_colored_polygon(PackedVector2Array([top, right, bottom, left]), accent)
	draw_colored_polygon(PackedVector2Array([top, center, left]), accent.lightened(0.28 + glow * 0.17))
	draw_colored_polygon(PackedVector2Array([center, right, bottom]), accent.darkened(0.34))
	draw_polyline(PackedVector2Array([top, right, bottom, left, top]), GOLD, 1.0, true)
