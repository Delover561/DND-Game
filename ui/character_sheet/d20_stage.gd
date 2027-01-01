extends Control
## A procedural physical icosahedron: 20 numbered faces, no external assets.
signal finished(face: int)

const GOLD := Color("#bb9658")
const STONE := Color("#293037")
const DURATION := 2.35
var accent := Color("#8fcaff")
var glow := 0.65
var dice: Node3D
var numbers: Array[Label3D] = []
var orientations: Array[Basis] = []
var rolling := false
var result := 1
var elapsed := 0.0
var clock := 0.0
var start: Quaternion
var target: Quaternion
var axis := Vector3(0.7,0.5,0.4).normalized()
var flash := 0.0

func _ready() -> void:
	custom_minimum_size = Vector2(420,250)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_build()
	set_magic(InterfaceManager.get_accent(),float(InterfaceManager.glow_intensity))
	InterfaceManager.theme_changed.connect(_refresh_magic)
	dice.basis = result_basis(1)

func _refresh_magic() -> void:
	set_magic(InterfaceManager.get_accent(),float(InterfaceManager.glow_intensity))

func set_magic(color: Color, strength: float) -> void:
	accent = color
	glow = clampf(strength,0.0,1.0)
	for number in numbers:
		number.modulate = GOLD.lerp(accent,0.85)
		number.outline_modulate = Color("#171717")
	queue_redraw()

func _build() -> void:
	var display := SubViewportContainer.new()
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	display.stretch = true
	add_child(display)
	display.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var viewport := SubViewport.new()
	viewport.size = Vector2i(420,250)
	viewport.own_world_3d = true
	viewport.transparent_bg = true
	viewport.gui_disable_input = true
	viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	viewport.msaa_3d = Viewport.MSAA_4X
	display.add_child(viewport)
	var world := Node3D.new()
	viewport.add_child(world)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 3.3
	camera.position = Vector3(0,0,7)
	world.add_child(camera)
	camera.make_current()
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#eee0ce")
	env.ambient_light_energy = 0.72
	env_node.environment = env
	world.add_child(env_node)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-35,-30,0)
	key.light_energy = 1.15
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(35,120,0)
	fill.light_energy = 0.5
	world.add_child(fill)
	dice = Node3D.new()
	world.add_child(dice)
	_make_die()

func _triangle(surface: SurfaceTool, a: Vector3,b: Vector3,c: Vector3,n: Vector3,color: Color) -> void:
	# Godot's front face winding is clockwise.
	for point in [a,c,b]:
		surface.set_normal(n)
		surface.set_color(color)
		surface.add_vertex(point)

func _make_die() -> void:
	var phi := (1.0 + sqrt(5.0))/2.0
	var vertices: Array[Vector3] = []
	for a in [-1.0,1.0]:
		for b in [-phi,phi]:
			vertices.append(Vector3(0,a,b))
			vertices.append(Vector3(a,b,0))
			vertices.append(Vector3(b,0,a))
	var faces: Array[PackedInt32Array] = []
	for i in range(12):
		for j in range(i+1,12):
			if not is_equal_approx(vertices[i].distance_to(vertices[j]),2.0):
				continue
			for k in range(j+1,12):
				if is_equal_approx(vertices[i].distance_to(vertices[k]),2.0) and is_equal_approx(vertices[j].distance_to(vertices[k]),2.0):
					faces.append(PackedInt32Array([i,j,k]))
	for i in range(vertices.size()):
		vertices[i] = vertices[i].normalized() * 1.12
	var surface := SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index in range(faces.size()):
		var face := faces[index]
		var a := vertices[face[0]]
		var b := vertices[face[1]]
		var c := vertices[face[2]]
		var center := (a+b+c)/3.0
		var n := center.normalized()
		if (b-a).cross(c-a).dot(n) < 0.0:
			var temp := b
			b = c
			c = temp
		_triangle(surface,a,b,c,n,GOLD)
		var inset := n * 0.002
		_triangle(surface,center.lerp(a,0.91)+inset,center.lerp(b,0.91)+inset,center.lerp(c,0.91)+inset,n,STONE)
		var up := Vector3.UP - n * n.dot(Vector3.UP)
		if up.length() < 0.1:
			up = Vector3.FORWARD - n * n.dot(Vector3.FORWARD)
		up = up.normalized()
		var right := up.cross(n).normalized()
		var facing := Basis(right,up,n)
		orientations.append(facing)
		var number := Label3D.new()
		number.text = str(index+1)
		number.font_size = 82
		number.pixel_size = 0.0052
		number.outline_size = 8
		number.no_depth_test = false
		number.double_sided = false
		number.position = center + n * 0.012
		number.basis = facing
		dice.add_child(number)
		numbers.append(number)
	var body := MeshInstance3D.new()
	body.mesh = surface.commit()
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.65
	body.material_override = material
	dice.add_child(body)

func result_basis(face: int) -> Basis:
	return Basis.from_euler(Vector3(-0.15,0.15,0.0)) * orientations[clampi(face,1,20)-1].inverse()

func begin(face: int) -> bool:
	if rolling or dice == null or face < 1 or face > 20:
		return false
	result = face
	start = dice.basis.orthonormalized().get_rotation_quaternion()
	target = result_basis(face).get_rotation_quaternion()
	axis = Vector3(randf_range(0.4,1.0),randf_range(-0.85,0.85),randf_range(0.2,0.8)).normalized()
	elapsed = 0.0
	rolling = true
	flash = 0.0
	return true

func cancel() -> void:
	rolling = false
	flash = 0.0
	if dice != null:
		dice.position = Vector3.ZERO
		dice.basis = result_basis(result)

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	clock += delta
	flash = move_toward(flash,0.0,delta * 1.7)
	if rolling:
		elapsed += delta
		var p := clampf(elapsed / DURATION,0.0,1.0)
		var ease := 1.0 - pow(1.0-p,2.7)
		var spin := Quaternion(axis,TAU * 3.0 * ease)
		dice.basis = Basis(spin * start.slerp(target,ease))
		dice.position = Vector3(0.19*sin(p*TAU)*sin(p*PI),0.38*sin(p*PI),0)
		if p >= 1.0:
			rolling = false
			flash = 1.0
			dice.basis = result_basis(result)
			dice.position = Vector3.ZERO
			finished.emit(result)
	else:
		dice.position.y = sin(clock*1.6)*0.035
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#101211"))
	var r := minf(size.x*0.34,size.y*0.56)
	if r < 8:
		return
	var center := Vector2(size.x*0.5,size.y*0.83)
	draw_set_transform(center,0,Vector2(1,0.30))
	var ring := accent
	ring.a = 0.8
	for i in range(7,0,-1):
		var aura := accent
		aura.a = glow*0.025
		draw_circle(Vector2.ZERO,r+i*4.0,aura)
	for ratio in [1.0,0.85,0.68]:
		draw_arc(Vector2.ZERO,r*ratio,0,TAU,100,ring,1.4,true)
	for i in range(16):
		var angle := float(i)*TAU/16.0+clock*(1.9 if rolling else 0.24)
		var d := Vector2.from_angle(angle)
		draw_line(d*r*0.87,d*r*0.97,ring,2,true)
	if flash > 0:
		var color := accent
		color.a = flash*glow
		draw_arc(Vector2.ZERO,r*(1.0+0.20*(1.0-flash)),0,TAU,100,color,3,true)
	draw_set_transform(Vector2.ZERO)
