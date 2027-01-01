extends Control
## Compact magical seal. An hourglass is shown until the player is ready.

const Hourglass = preload("res://ui/components/hourglass.gd")
const GOLD := Color("#e5c181")
const BORDER := Color("#937749")

var accent: Color = GOLD
var glow: float = 0.65
var ready_state: bool = false
var occupied: bool = false
var phase: float = 0.0
var flash: float = 0.0
var hourglass: Control


func _ready() -> void:
	custom_minimum_size = Vector2(36, 36)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hourglass = Hourglass.new()
	add_child(hourglass)
	hourglass.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hourglass.offset_left = 5
	hourglass.offset_top = 5
	hourglass.offset_right = -5
	hourglass.offset_bottom = -5
	refresh_hourglass()


func set_state(is_occupied: bool, is_ready: bool, color: Color, strength: float) -> void:
	if occupied and is_occupied and is_ready and not ready_state:
		flash = 1.0
	occupied = is_occupied
	ready_state = is_ready
	accent = color
	glow = clampf(strength, 0.0, 1.0)
	refresh_hourglass()
	queue_redraw()


func refresh_hourglass() -> void:
	if hourglass == null:
		return
	hourglass.visible = occupied and not ready_state
	hourglass.accent = accent
	hourglass.glow = glow
	hourglass.queue_redraw()


func _process(delta: float) -> void:
	if not occupied or not is_visible_in_tree():
		return
	phase = fmod(phase + delta * 0.65, TAU)
	flash = maxf(0.0, flash - delta * 2.2)
	queue_redraw()


func _draw() -> void:
	if not occupied:
		return
	var center := size * 0.5
	var radius := minf(size.x, size.y) * 0.38
	var line_color := accent if ready_state else BORDER
	var light := accent.lightened(0.25)
	if ready_state:
		var pulse := 0.75 + 0.25 * sin(phase * 2.0)
		for index in range(6, 0, -1):
			var halo := accent
			halo.a = glow * (0.025 + 0.018 * flash) * pulse
			draw_circle(center, radius + float(index) * 1.4, halo)
	var interior := line_color
	interior.a = 0.09
	draw_circle(center, radius, interior)
	draw_arc(center, radius, 0.0, TAU, 64, line_color, 1.2, true)
	draw_arc(center, radius * 0.79, 0.0, TAU, 56, line_color, 0.7, true)
	for index in range(12):
		var angle := float(index) * TAU / 12.0
		if ready_state:
			angle += phase
		var point := Vector2.from_angle(angle)
		draw_line(center + point * radius * 0.83, center + point * radius * 0.97, line_color, 1.0, true)
	if ready_state:
		var diamond := PackedVector2Array([
			center + Vector2(0, -radius * 0.63),
			center + Vector2(radius * 0.59, 0),
			center + Vector2(0, radius * 0.63),
			center + Vector2(-radius * 0.59, 0),
			center + Vector2(0, -radius * 0.63)
		])
		draw_polyline(diamond, accent, 1.0, true)
		draw_polyline(PackedVector2Array([
			center + Vector2(-5, 0), center + Vector2(-1, 4), center + Vector2(6, -5)
		]), light, 2.1, true)
