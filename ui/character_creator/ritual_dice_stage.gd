extends Control
## Reusable 4d6 magical stage. The roll is determined once, before animation.
signal roll_finished(dice: Array[int], discarded_index: int, total: int)

const GOLD := Color("#e5c181")
const STONE := Color("#25292d")
const BORDER := Color("#937749")
const DURATION := 3.2
const NORMALS: Array[Vector3] = [
	Vector3.BACK, Vector3.UP, Vector3.RIGHT,
	Vector3.LEFT, Vector3.DOWN, Vector3.FORWARD
]
const POSITIONS: Array[Vector3] = [
	Vector3(-1.32, 1.24, 0), Vector3(1.32, 1.24, 0),
	Vector3(-1.32, -0.36, 0), Vector3(1.32, -0.36, 0)
]
const SPIN_AXES: Array[Vector3] = [
	Vector3(0.78, 0.56, 0.28), Vector3(-0.45, 0.88, 0.33),
	Vector3(0.36, -0.69, 0.72), Vector3(-0.72, -0.35, 0.61)
]
const TURNS: Array[int] = [3, 3, 2, 4]

var accent: Color = Color("#e5c181")
var glow: float = 0.65
var dice_values: Array[int] = [1, 2, 3, 4]
var dice_nodes: Array[Node3D] = []
var pip_materials: Array[StandardMaterial3D] = []
var start_rotations: Array[Quaternion] = []
var target_rotations: Array[Quaternion] = []
var discarded_index: int = -1
var rolling: bool = false
var elapsed: float = 0.0
var clock: float = 0.0
var ring_angle: float = 0.0
var flash: float = 0.0
var body_mesh: ArrayMesh
var pip_mesh: CylinderMesh
var body_material: ShaderMaterial
var viewport: SubViewport

func _ready() -> void:
	custom_minimum_size = Vector2(510, 330)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_build_world()
	set_magic(accent, glow)

func set_magic(color: Color, strength: float) -> void:
	accent = color
	glow = clampf(strength, 0.0, 1.0)
	for index in range(pip_materials.size()):
		_update_pip_material(index)
	queue_redraw()

func _update_pip_material(index: int) -> void:
	var color := accent
	if index == discarded_index:
		color = color.darkened(0.73)
	var material := pip_materials[index]
	material.albedo_color = color
	material.emission = color
	material.emission_energy_multiplier = glow * 0.65

func _build_world() -> void:
	var display := SubViewportContainer.new()
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.stretch = true
	add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	viewport = SubViewport.new()
	viewport.size = Vector2i(510, 330)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_4X
	display.add_child(viewport)

	var world := Node3D.new()
	viewport.add_child(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.65
	camera.position = Vector3(0, 0, 8)
	world.add_child(camera)
	camera.make_current()

	var environment_node := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#f0e5d7")
	environment.ambient_light_energy = 0.63
	environment_node.environment = environment
	world.add_child(environment_node)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32, -38, 0)
	key.light_color = Color("#fff1d7")
	key.light_energy = 1.1
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(28, 125, 0)
	fill.light_color = Color("#becbe2")
	fill.light_energy = 0.45
	world.add_child(fill)

	body_mesh = _make_rounded_cube()
	body_material = _make_body_material()
	pip_mesh = CylinderMesh.new()
	pip_mesh.top_radius = 0.064
	pip_mesh.bottom_radius = 0.064
	pip_mesh.height = 0.012
	pip_mesh.radial_segments = 24
	pip_mesh.rings = 1

	for index in range(4):
		var die := _create_die()
		die.position = POSITIONS[index]
		die.basis = result_basis(dice_values[index], index)
		world.add_child(die)
		dice_nodes.append(die)

# A rounded cube mesh with analytic normals. No external model or texture.
func _make_rounded_cube() -> ArrayMesh:
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const HALF := 0.5
	const BEVEL := 0.065
	var inner := HALF - BEVEL
	var divisions: int = 16
	for normal in NORMALS:
		var u := Vector3.RIGHT
		if absf(normal.x) > 0.9:
			u = Vector3.FORWARD
		var v := normal.cross(u).normalized()
		for y in range(divisions):
			for x in range(divisions):
				var u0 := -HALF + float(x) / float(divisions)
				var u1 := -HALF + float(x + 1) / float(divisions)
				var v0 := -HALF + float(y) / float(divisions)
				var v1 := -HALF + float(y + 1) / float(divisions)
				# Godot's front face winding is clockwise.
				for uv in [Vector2(u0,v0), Vector2(u0,v1), Vector2(u1,v1),
					Vector2(u0,v0), Vector2(u1,v1), Vector2(u1,v0)]:
					var raw: Vector3 = normal * HALF + u * uv.x + v * uv.y
					var core := Vector3(clampf(raw.x,-inner,inner), clampf(raw.y,-inner,inner), clampf(raw.z,-inner,inner))
					var n := (raw - core).normalized()
					surface.set_normal(n)
					surface.add_vertex(core + n * BEVEL)
	return surface.commit()

func _make_body_material() -> ShaderMaterial:
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
varying vec3 local_pos;
uniform vec4 stone : source_color = vec4(0.13,0.15,0.17,1.0);
uniform vec4 gold : source_color = vec4(0.78,0.59,0.30,1.0);
void vertex() { local_pos = VERTEX; }
void fragment() {
	vec3 a = abs(local_pos);
	float second = max(min(a.x,a.y),min(max(a.x,a.y),a.z));
	float rim = smoothstep(0.425,0.459,second);
	ALBEDO = mix(stone.rgb,gold.rgb,rim);
	METALLIC = mix(0.12,0.55,rim);
	ROUGHNESS = mix(0.72,0.35,rim);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	material.set_shader_parameter("stone", STONE)
	material.set_shader_parameter("gold", GOLD.darkened(0.15))
	return material

func _create_die() -> Node3D:
	var die := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = body_mesh
	body.material_override = body_material
	die.add_child(body)

	var material := StandardMaterial3D.new()
	material.roughness = 0.55
	material.emission_enabled = true
	pip_materials.append(material)

	for face in range(6):
		var normal: Vector3 = NORMALS[face]
		var u := Vector3.RIGHT if absf(normal.x) < 0.9 else Vector3.FORWARD
		var v := normal.cross(u).normalized()
		for point in pip_positions(face + 1):
			var pip := MeshInstance3D.new()
			pip.mesh = pip_mesh
			pip.material_override = material
			pip.position = normal * 0.504 + u * point.x + v * point.y
			pip.quaternion = Quaternion(Vector3.UP, normal)
			die.add_child(pip)
	return die

func pip_positions(value: int) -> Array[Vector2]:
	var points: Array[Vector2] = []
	const O := 0.245
	if value % 2 == 1:
		points.append(Vector2.ZERO)
	if value >= 2:
		points.append(Vector2(-O, -O))
		points.append(Vector2(O, O))
	if value >= 4:
		points.append(Vector2(O, -O))
		points.append(Vector2(-O, O))
	if value == 6:
		points.append(Vector2(-O, 0))
		points.append(Vector2(O, 0))
	return points

func result_basis(value: int, index: int) -> Basis:
	var normal: Vector3 = NORMALS[value - 1]
	var facing := Quaternion(normal, Vector3.BACK)
	var side := -0.34 if index % 2 == 0 else 0.34
	var tilt := Basis.from_euler(Vector3(-0.28, side, float(index - 1) * 0.045))
	return tilt * Basis(facing)

func start_roll() -> bool:
	if rolling or dice_nodes.size() != 4:
		return false
	discarded_index = -1
	elapsed = 0.0
	flash = 0.0
	rolling = true
	start_rotations.clear()
	target_rotations.clear()
	for index in range(4):
		var die := dice_nodes[index]
		start_rotations.append(die.basis.orthonormalized().get_rotation_quaternion())
		die.scale = Vector3.ONE
		dice_values[index] = randi_range(1, 6)
		target_rotations.append(result_basis(dice_values[index], index).get_rotation_quaternion())
		_update_pip_material(index)
	return true

func reset_stage() -> void:
	rolling = false
	elapsed = 0.0
	flash = 0.0
	discarded_index = -1
	dice_values = [1, 2, 3, 4]
	for index in range(dice_nodes.size()):
		dice_nodes[index].basis = result_basis(dice_values[index], index)
		dice_nodes[index].position = POSITIONS[index]
		_update_pip_material(index)
	queue_redraw()

func _process(delta: float) -> void:
	clock = fmod(clock + delta, 100000.0)
	ring_angle = fmod(ring_angle + delta * (1.7 if rolling else 0.28), TAU)
	flash = move_toward(flash, 0.0, delta * 2.0)
	if rolling:
		elapsed += delta
		for index in range(4):
			var stagger := float(index) * 0.09
			var p := clampf((elapsed - stagger) / (DURATION - stagger), 0.0, 1.0)
			# Whole revolutions ensure the final winning face is exact.
			var eased: float = 1.0 - pow(1.0 - p, 2.6)
			var facing := start_rotations[index].slerp(target_rotations[index], eased)
			var spin := Quaternion(SPIN_AXES[index].normalized(), TAU * TURNS[index] * eased)
			dice_nodes[index].basis = Basis(spin * facing)
			dice_nodes[index].position = POSITIONS[index] + Vector3(
				sin(p * TAU + index) * 0.16 * sin(p * PI),
				sin(p * PI) * (0.32 + index * 0.03), 0)
		if elapsed >= DURATION:
			_finish_roll()
	else:
		for index in range(dice_nodes.size()):
			var offset := -0.12 if index == discarded_index else 0.0
			dice_nodes[index].position = POSITIONS[index] + Vector3(0, offset + sin(clock * 1.45 + index) * 0.055, 0)
			var desired := 0.68 if index == discarded_index else 1.0
			dice_nodes[index].scale = dice_nodes[index].scale.lerp(Vector3.ONE * desired, minf(delta * 6.0, 1.0))
	queue_redraw()

func _finish_roll() -> void:
	rolling = false
	flash = 1.0
	discarded_index = dice_values.find(dice_values.min())
	var total: int = 0
	for index in range(4):
		dice_nodes[index].basis = result_basis(dice_values[index], index)
		_update_pip_material(index)
		if index != discarded_index:
			total += dice_values[index]
	var result: Array[int] = dice_values.duplicate()
	roll_finished.emit(result, discarded_index, total)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101211"))
	var middle := Vector2(size.x * 0.5, size.y * 0.80)
	var radius := minf(size.x * 0.45, size.y * 0.39)
	if radius < 10:
		return
	draw_set_transform(middle, 0.0, Vector2(1.0, 0.43))
	for index in range(14, 0, -1):
		var aura := accent
		aura.a = glow * (0.021 if rolling else 0.009)
		draw_circle(Vector2.ZERO, radius + float(index) * 3.0, aura)
	var faint := accent
	faint.a = 0.28
	var rune := accent
	rune.a = 0.86
	draw_arc(Vector2.ZERO, radius, 0, TAU, 120, rune, 1.8, true)
	draw_arc(Vector2.ZERO, radius * 0.93, 0, TAU, 120, faint, 1, true)
	draw_arc(Vector2.ZERO, radius * 0.78, 0, TAU, 100, rune, 1, true)
	draw_arc(Vector2.ZERO, radius * 0.61, 0, TAU, 80, faint, 1, true)
	for index in range(24):
		var angle := TAU * float(index) / 24.0 + ring_angle
		var d := Vector2.from_angle(angle)
		var tangent := Vector2(-d.y, d.x)
		var c := d * radius * 0.86
		draw_polyline(PackedVector2Array([c - d * 6 - tangent * 3, c + d * 6, c - d * 6 + tangent * 3]), rune, 1.15, true)
	for index in range(2):
		var polygon := PackedVector2Array()
		for vertex in range(4):
			var angle := TAU * float(vertex) / 3.0 + PI * index + ring_angle * 0.45
			polygon.append(Vector2.from_angle(angle) * radius * 0.73)
		draw_polyline(polygon, faint, 1.4, true)
	if flash > 0.0 and glow > 0.0:
		var flash_color := accent.lightened(0.3)
		flash_color.a = flash * glow * 0.85
		draw_arc(Vector2.ZERO, radius * (1.0 + (1.0-flash) * 0.2), 0, TAU, 100, flash_color, 3.0, true)
	draw_set_transform(Vector2.ZERO)
	for index in range(32):
		var seed_value := float(index)
		var x := middle.x + sin(seed_value * 2.399 + clock * 0.24) * radius * 0.96
		var y := middle.y - fmod(seed_value * 31.7 + clock * (38.0 if rolling else 13.0), size.y * 0.7)
		var particle := accent
		particle.a = glow * (0.16 + 0.35 * (0.5 + 0.5 * sin(clock * 2.3 + seed_value)))
		draw_circle(Vector2(x, y), 1.4 if index % 4 == 0 else 0.8, particle)
	draw_rect(Rect2(1, 1, size.x-2, size.y-2), BORDER.darkened(0.45), false, 1.0)
