extends Control
## Canvas coordinates are grid cells, sprites are purely presentation.
signal selected(id: String)
signal place_requested(asset: String, cell: Vector2i)
signal move_requested(id: String, cell: Vector2i)
signal fog_requested(a: Vector2i,b: Vector2i,dark: bool)
signal spawn_requested(slot: int,cell: Vector2i)
var spawn_slot := 0
const Motion = preload("res://ui/components/creature_motion.gd")
const RigPool = preload("res://ui/components/creature_rig_pool.gd")
var rig_pool = RigPool.new()
const World = preload("res://core/session/world_model.gd")
const GOLD := Color("#e5c181")
const FogShader = preload("res://ui/game_table/fog_clouds.gdshader")
const TEAMS := {"ally":Color("#86ab78"),"enemy":Color("#c86559"),"neutral":Color("#d5aa5e")}
var state: Dictionary = World.empty()
var displayed: Dictionary = {}
var walking: Dictionary = {}
var rects: Dictionary = {}
var textures: Dictionary = {}
var background: Texture2D
var atlas: Texture2D
var object_atlases: Dictionary = {}
# Ground contact points in the existing atlas, measured per sprite.
# Each profile: local foot/footprint center and shadow radius (relative to cell).
const GROUND := {
	"warrior":[Vector2(0.58,0.96),Vector2(0.25,0.105)],
	"mage":[Vector2(0.51,0.95),Vector2(0.24,0.10)],
	"cleric":[Vector2(0.49,0.94),Vector2(0.28,0.115)],
	"rogue":[Vector2(0.51,0.95),Vector2(0.25,0.10)],
	"goblin":[Vector2(0.47,0.93),Vector2(0.28,0.11)],
	"orc":[Vector2(0.52,0.95),Vector2(0.31,0.13)],
	"wolf":[Vector2(0.50,0.87),Vector2(0.36,0.13)],
	"guard":[Vector2(0.51,0.94),Vector2(0.24,0.11)],
	"chest":[Vector2(0.50,0.82),Vector2(0.36,0.13)],
	"table":[Vector2(0.50,0.80),Vector2(0.41,0.18)],
	"house":[Vector2(0.51,0.86),Vector2(0.43,0.19)],
	"tree":[Vector2(0.50,0.88),Vector2(0.27,0.12)],
	"barrel":[Vector2(0.50,0.89),Vector2(0.29,0.12)],
	"well":[Vector2(0.49,0.88),Vector2(0.38,0.16)],
	"merchant":[Vector2(0.50,0.93),Vector2(0.26,0.11)],
	"skeleton":[Vector2(0.48,0.93),Vector2(0.27,0.11)]
}
# Contact patches in normalized atlas coordinates: (center x, center y, radius x, radius y).
# Several patches on furniture and buildings follow the visible base/individual legs.
const CONTACTS := {
	"house":[Vector4(0.47,0.82,0.34,0.12),Vector4(0.48,0.91,0.13,0.045),Vector4(0.72,0.885,0.19,0.055),Vector4(0.22,0.78,0.12,0.055)],
	"chest":[Vector4(0.50,0.77,0.32,0.11),Vector4(0.39,0.845,0.14,0.035),Vector4(0.71,0.76,0.13,0.04)],
	"table":[Vector4(0.50,0.69,0.34,0.17),Vector4(0.38,0.855,0.075,0.04),Vector4(0.16,0.69,0.06,0.035),Vector4(0.80,0.69,0.065,0.035)],
	"tree":[Vector4(0.51,0.855,0.28,0.10),Vector4(0.49,0.91,0.16,0.045)],
	"barrel":[Vector4(0.50,0.89,0.27,0.065)],
	"well":[Vector4(0.49,0.87,0.29,0.09),Vector4(0.48,0.93,0.19,0.04)],
	"wolf":[Vector4(0.24,0.745,0.075,0.04),Vector4(0.60,0.885,0.08,0.045),Vector4(0.76,0.805,0.07,0.035)],
	"warrior":[Vector4(0.32,0.88,0.09,0.045),Vector4(0.67,0.965,0.075,0.04)],
	"mage":[Vector4(0.46,0.92,0.085,0.045)],
	"cleric":[Vector4(0.42,0.94,0.085,0.045),Vector4(0.75,0.855,0.09,0.04)],
	"rogue":[Vector4(0.35,0.94,0.075,0.045),Vector4(0.62,0.81,0.085,0.04)],
	"goblin":[Vector4(0.31,0.93,0.08,0.04),Vector4(0.57,0.79,0.09,0.04)],
	"orc":[Vector4(0.27,0.94,0.09,0.045),Vector4(0.75,0.86,0.09,0.04)],
	"guard":[Vector4(0.41,0.94,0.085,0.04),Vector4(0.64,0.88,0.09,0.04)],
	"merchant":[Vector4(0.39,0.94,0.09,0.04),Vector4(0.70,0.85,0.09,0.04)],
	"skeleton":[Vector4(0.29,0.95,0.10,0.045),Vector4(0.63,0.86,0.09,0.04)]
}
var chosen := ""
var placement := ""
var master := false
var local_id := 0
var grid_visible := true
var zoom := 1.0
var pan := Vector2.ZERO
var clock := 0.0
var dragging := ""
var drag_offset := Vector2i.ZERO
var down_position := Vector2.ZERO
var pressed_entity := ""
var pressed_was_selected := false
var gesture_dragged := false
const DRAG_THRESHOLD := 6.0
var pan_active := false
var camera_mode := false
var fog_mode := 0 # 0 select, 1 darken, 2 reveal
var fog_start := Vector2i(-1,-1)
var hero_only := false
var player_move_mode := false
var route_cell := Vector2i(-999,-999)
var route_cache: Array[Vector2i] = []
var pan_button: int = 0
var pan_start := Vector2.ZERO
var pan_last := Vector2.ZERO
var pan_moved := false
const CAMERA_SPEED := 620.0
const PAN_THRESHOLD := 4.0
var hover_cell := Vector2i(-1,-1)
var fog_layer: ColorRect
var fog_marks: Control
var fog_material: ShaderMaterial
var fog_texture: ImageTexture
var cloud_cells: Dictionary = {}
var fog_dimensions := Vector2i.ZERO
var fog_clock := 0.0

func _ready() -> void:
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_CLICK
	resized.connect(_clamp_pan)
	custom_minimum_size = Vector2(280,300)
	_build_fog_visual()
	if ResourceLoader.exists("res://assets/world/forest_clearing.png"):
		background = load("res://assets/world/forest_clearing.png")
	if ResourceLoader.exists("res://assets/world/props_atlas.png"):
		atlas = load("res://assets/world/props_atlas.png")
	queue_redraw()

func _build_fog_visual() -> void:
	fog_layer = ColorRect.new()
	fog_layer.name = "AnimatedCloudFog"
	fog_layer.mouse_filter = MOUSE_FILTER_IGNORE
	fog_layer.color = Color.WHITE
	fog_material = ShaderMaterial.new()
	fog_material.shader = FogShader
	fog_material.set_shader_parameter("master_opacity",0.25 if master else 1.0)
	fog_layer.material = fog_material
	add_child(fog_layer)
	fog_layer.hide()
	# This overlay draws tool marks and routes above fog. It never captures input.
	fog_marks = Control.new()
	fog_marks.name = "FogToolMarks"
	fog_marks.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(fog_marks)
	fog_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fog_marks.draw.connect(_draw_fog_marks)

func _position_fog() -> void:
	if not is_instance_valid(fog_layer):
		return
	fog_layer.position = _origin()
	fog_layer.size = Vector2(World.dimensions(state))*_scale()

func _refresh_fog_visual(force: bool = false) -> void:
	if not is_instance_valid(fog_layer):
		return
	var dims := World.dimensions(state)
	var next := World.obscured_cells(state,displayed,0 if master else local_id)
	if not force and next==cloud_cells and fog_dimensions==dims:
		return
	cloud_cells = next
	fog_layer.visible = not cloud_cells.is_empty()
	if cloud_cells.is_empty():
		fog_dimensions = dims
		return
	var image := Image.create_empty(dims.x,dims.y,false,Image.FORMAT_R8)
	image.fill(Color.BLACK)
	for cell in cloud_cells:
		if World.valid_cell(cell,state):
			image.set_pixel(cell.x,cell.y,Color.WHITE)
	if fog_texture==null or fog_texture.get_size()!=Vector2(dims):
		fog_texture = ImageTexture.create_from_image(image)
	else:
		fog_texture.update(image)
	fog_dimensions = dims
	fog_material.set_shader_parameter("fog_mask",fog_texture)
	fog_material.set_shader_parameter("map_cells",Vector2(dims))
	fog_material.set_shader_parameter("master_opacity",0.25 if master else 1.0)
	_position_fog()

func image_for(asset: String) -> Texture2D:
	if textures.has(asset):
		return textures[asset]
	if not World.CATALOG.has(asset):
		return null
	var definition: Dictionary = World.CATALOG[asset]
	var source: Texture2D = atlas
	if definition.has("atlas"):
		var sheet: String = definition["atlas"]
		if not object_atlases.has(sheet):
			var path := "res://assets/world/library/%s.png" % sheet
			object_atlases[sheet] = load(path) if ResourceLoader.exists(path) else null
		source = object_atlases[sheet]
	if source == null:
		return null
	var index := int(definition["sprite"])
	var columns := int(definition.get("columns",4))
	var cell_size := Vector2(source.get_size()) / float(columns)
	var tile := Vector2(index%columns,floori(float(index)/float(columns)))
	var pixel_start := (tile*cell_size).floor()
	var pixel_end := ((tile+Vector2.ONE)*cell_size).floor()
	var region := AtlasTexture.new()
	region.atlas = source
	region.region = definition.get("region",Rect2(pixel_start,pixel_end-pixel_start))
	# Transparent virtual padding restores the square art cell without distortion.
	region.margin = definition.get("margin",Rect2())
	region.filter_clip = true
	textures[asset] = region
	return region

func update_state(next: Dictionary) -> void:
	var old_dimensions := World.dimensions(state)
	state = next.duplicate(true)
	route_cell = Vector2i(-999,-999)
	rig_pool.sync(self,state["entities"])
	if old_dimensions != World.dimensions(state):
		reset_camera()
	for id in displayed.keys():
		if not state["entities"].has(id):
			displayed.erase(id)
			walking.erase(id)
	for id in state["entities"]:
		if not displayed.has(id) or state["entities"][id]["kind"] == "object":
			displayed[id] = Vector2(state["entities"][id]["cell"])
			walking.erase(id)
		else:
			var goal:=Vector2(state["entities"][id]["cell"])
			var previous: Dictionary=walking.get(id,{})
			if displayed[id].distance_to(goal)>0.001 and previous.get("goal")!=goal:
				var track := {"from":displayed[id],"goal":goal,"elapsed":0.0,"duration":clampf(displayed[id].distance_to(goal)/3.7,0.32,2.8)}
				var e: Dictionary = state["entities"][id]
				var cells: Array = e.get("route",[])
				if not cells.is_empty() and Vector2(cells[-1])==goal and Vector2(e.get("route_start",goal)).distance_to(displayed[id])<0.15:
					track["points"] = cells.duplicate()
					track["duration"] = clampf(float(cells.size())/4.0,0.32,10.0)
				walking[id]=track
			elif displayed[id].distance_to(goal)<=0.001 and previous.get("goal")!=goal:
				walking.erase(id)
	if not state["entities"].has(chosen):
		chosen = ""
	if not pressed_entity.is_empty() and not state["entities"].has(pressed_entity):
		_clear_entity_press()
	_refresh_fog_visual(true)
	queue_redraw()

func _scale() -> float:
	var dims := World.dimensions(state)
	return maxf(1.0,minf(size.x/dims.x,size.y/dims.y))*zoom

func _origin() -> Vector2:
	return (size-Vector2(World.dimensions(state))*_scale())*0.5+pan

func _cell_at(point: Vector2) -> Vector2i:
	var v := (point-_origin())/_scale()
	return Vector2i(floori(v.x),floori(v.y))

func _point(cell: Vector2) -> Vector2:
	return _origin()+(cell+Vector2(0.5,0.5))*_scale()

func _entity_feet(e: Dictionary,cell: Vector2) -> Vector2:
	return _origin()+(cell+Vector2(World.footprint(e))*0.5)*_scale()

func _visual_extent(e: Dictionary,cell_size: float) -> float:
	var base := World.default_footprint(e["asset"])
	var current := World.base_footprint(e)
	var ratio := float(maxi(current.x,current.y))/float(maxi(base.x,base.y))
	return cell_size*float(e["scale"])*1.24*ratio

func _screen_area(cell: Vector2i,extent: Vector2i) -> Rect2:
	return Rect2(_origin()+Vector2(cell)*_scale(),Vector2(extent)*_scale())

func _clamp_pan() -> void:
	# Keep the entire camera travel within the map. A fitted/smaller axis is centered.
	var pixels := Vector2(World.dimensions(state))*_scale()
	var limit := ((pixels-size)*0.5).max(Vector2.ZERO)
	pan = Vector2(clampf(pan.x,-limit.x,limit.x),clampf(pan.y,-limit.y,limit.y))
	_position_fog()
	queue_redraw()

func pan_camera(delta: Vector2) -> void:
	pan += delta
	_clamp_pan()

func reset_camera() -> void:
	zoom = 1.0
	pan = Vector2.ZERO
	_clamp_pan()

func set_zoom(value: float) -> void:
	set_zoom_at(value,size*0.5)

func set_zoom_at(value: float,anchor: Vector2) -> void:
	var world_point := (anchor-_origin())/_scale()
	zoom = clampf(value,0.5,16.0)
	var new_scale := _scale()
	var centered_origin := (size-Vector2(World.dimensions(state))*new_scale)*0.5
	pan = anchor-centered_origin-world_point*new_scale
	_clamp_pan()

func _clear_entity_press() -> void:
	pressed_entity = ""
	pressed_was_selected = false
	gesture_dragged = false
	dragging = ""
	drag_offset = Vector2i.ZERO

func set_player_move_mode(enabled: bool) -> void:
	player_move_mode = enabled and not master
	route_cell = Vector2i(-999,-999)
	route_cache.clear()
	if player_move_mode:
		set_camera_mode(false)
		chosen = "hero_%d"%local_id
	queue_redraw()

func _route_to(cell: Vector2i) -> Array[Vector2i]:
	if route_cell!=cell:
		route_cell = cell
		route_cache = World.player_route(state,"hero_%d"%local_id,cell)
	return route_cache

func set_fog_mode(mode: int) -> void:
	fog_mode = mode if master else 0
	fog_start = Vector2i(-1,-1)
	_clear_entity_press()
	if fog_mode != 0:
		placement = ""
		chosen = ""
		hero_only = false
		set_camera_mode(false)
	_update_cursor()

func set_camera_mode(enabled: bool) -> void:
	camera_mode = enabled
	if enabled:
		player_move_mode = false
		fog_mode = 0
		fog_start = Vector2i(-1,-1)
		hero_only = false
		_clear_entity_press()
		grab_focus()
	_update_cursor()

func _update_cursor() -> void:
	mouse_default_cursor_shape = Control.CURSOR_DRAG if pan_active else (Control.CURSOR_MOVE if camera_mode else (Control.CURSOR_CROSS if fog_mode != 0 else Control.CURSOR_ARROW))

func _begin_pan(button_index: int,point: Vector2) -> void:
	if pan_active:
		return
	fog_start = Vector2i(-1,-1)
	pan_active = true
	pan_button = button_index
	pan_start = point
	pan_last = point
	pan_moved = false
	_clear_entity_press()
	grab_focus()
	_update_cursor()

func _continue_pan(point: Vector2) -> void:
	if not pan_moved:
		if point.distance_to(pan_start) < PAN_THRESHOLD:
			return
		pan_moved = true
	pan_camera(point-pan_last)
	pan_last = point

func _end_pan(cancel_click: bool = true) -> void:
	# A short right click still cancels placement; a right-button drag never does.
	if cancel_click and pan_button == MOUSE_BUTTON_RIGHT and not pan_moved:
		placement = ""
		_clear_entity_press()
	pan_active = false
	pan_button = 0
	_update_cursor()

func _keyboard_camera(delta: float) -> void:
	# Only the map owns these keys; a chat, a text box or dialog keeps its focus.
	if not has_focus() or not is_visible_in_tree() or pan_active or not dragging.is_empty():
		return
	var direction := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		direction.x -= 1
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		direction.x += 1
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		direction.y -= 1
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		direction.y += 1
	if direction != Vector2.ZERO:
		var speed := CAMERA_SPEED*(1.65 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)
		pan_camera(-direction.normalized()*speed*delta)

func _process(delta: float) -> void:
	clock = fmod(clock+delta,10000.0)
	# If the mouse was released outside the viewport, do not get stuck dragging.
	if pan_active and not Input.is_mouse_button_pressed(pan_button):
		_end_pan(false)
	if fog_start.x >= 0 and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		fog_start = Vector2i(-1,-1)
	if not pressed_entity.is_empty() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_clear_entity_press()
	_keyboard_camera(delta)
	var was_walking := not walking.is_empty()
	for id in walking.keys():
		var track: Dictionary=walking[id]
		track["elapsed"]=minf(float(track["duration"]),float(track["elapsed"])+delta)
		var p:=float(track["elapsed"])/float(track["duration"])
		var from: Vector2=track["from"]
		var points: Array = track.get("points",[])
		if points.is_empty():
			displayed[id]=from.lerp(Vector2(track["goal"]),smoothstep(0.0,1.0,p))
		else:
			var progress := p*points.size()
			var segment := mini(points.size()-1,floori(progress))
			var a: Vector2 = from if segment==0 else Vector2(points[segment-1])
			var b := Vector2(points[segment])
			displayed[id] = a.lerp(b,clampf(progress-segment,0.0,1.0))
		if p>=1.0:
			displayed[id]=track["goal"]
			walking.erase(id)
	if was_walking and not state.get("fog",{}).is_empty():
		fog_clock += delta
		if fog_clock>=0.045 or walking.is_empty():
			fog_clock = 0.0
			_refresh_fog_visual()
	if is_visible_in_tree():
		var pointer := get_local_mouse_position()
		hover_cell = _cell_at(pointer) if Rect2(Vector2.ZERO,size).has_point(pointer) and not pan_active and not camera_mode else Vector2i(-1,-1)
		if is_instance_valid(fog_marks):
			fog_marks.queue_redraw()
		queue_redraw()

func _ellipse(point: Vector2, width: float, color: Color, outline: bool = false) -> void:
	draw_set_transform(point,0,Vector2(1,0.36))
	if outline:
		draw_arc(Vector2.ZERO,width,0,TAU,36,color,2.0,true)
	else:
		draw_circle(Vector2.ZERO,width,color)
	draw_set_transform(Vector2.ZERO)

# Soft ambient/contact shadow on the ground; stays attached to the footprint
# under zoom, sprite scale and object rotation.
func ground_profile(asset: String) -> Array:
	if GROUND.has(asset):
		return GROUND[asset]
	var definition: Dictionary = World.CATALOG.get(asset,{})
	return definition.get("ground",[Vector2(0.5,0.88),Vector2(0.30,0.11)])

func sprite_rect(asset: String,feet: Vector2,extent: float,bob: float = 0.0) -> Rect2:
	var profile := ground_profile(asset)
	var anchor: Vector2 = profile[0]
	return Rect2(feet-anchor*extent-Vector2(0,bob),Vector2.ONE*extent)

# A soft cast shadow is projected from the real alpha silhouette. Its origin
# is the same ground point as the sprite and its light direction is map-wide.
func _sprite_transform(feet: Vector2,rotation: float,flipped: bool) -> Transform2D:
	var transform := Transform2D(rotation,feet)
	if flipped:
		transform.x *= -1.0
	return transform

func _transformed_bounds(local_rect: Rect2,transform: Transform2D) -> Rect2:
	var corners := [local_rect.position,Vector2(local_rect.end.x,local_rect.position.y),local_rect.end,Vector2(local_rect.position.x,local_rect.end.y)]
	var bounds := Rect2(transform * Vector2(corners[0]),Vector2.ZERO)
	for corner in corners:
		bounds = bounds.expand(transform * Vector2(corner))
	return bounds

func _cast_shadow(texture: Texture2D,feet: Vector2,local_rect: Rect2,opacity: float,rotation: float,flipped: bool,extent: float,creature: bool) -> void:
	if texture == null:
		return
	var projection := Transform2D(Vector2(0.92,0.03),Vector2(-0.54,-0.23),feet)
	var orientation := _sprite_transform(Vector2.ZERO,rotation,flipped)
	var transform := projection * orientation
	var blur := maxf(0.7,extent*0.022)
	# Small overlapping samples soften the silhouette without importing extra assets.
	for offset: Vector2 in [Vector2(-1,0),Vector2(1,0),Vector2(0,-1),Vector2(0,1)]:
		var sample := transform
		sample.origin += offset*blur
		draw_set_transform_matrix(sample)
		draw_texture_rect(texture,local_rect,false,Color(0.10,0.105,0.045,opacity*0.055))
	draw_set_transform_matrix(transform)
	draw_texture_rect(texture,local_rect,false,Color(0.065,0.07,0.035,opacity*(0.15 if creature else 0.22)))
	draw_set_transform(Vector2.ZERO)

func _soft_contact(center: Vector2,radii: Vector2,opacity: float,rotation: float,strength: float) -> void:
	for step in range(5,0,-1):
		var spread := 1.0+float(step)*0.12
		draw_set_transform(center,rotation,radii*spread)
		draw_circle(Vector2.ZERO,1.0,Color(0.075,0.08,0.035,opacity*strength*0.095))
	draw_set_transform(center,rotation,radii*0.85)
	draw_circle(Vector2.ZERO,1.0,Color(0.045,0.05,0.02,opacity*strength*0.42))
	draw_set_transform(Vector2.ZERO)

func _contact_shadows(asset: String,feet: Vector2,extent: float,opacity: float,rotation: float,flipped: bool) -> void:
	var profile := ground_profile(asset)
	var anchor: Vector2 = profile[0]
	var patches: Array = CONTACTS.get(asset,[])
	if patches.is_empty():
		var radii: Vector2 = profile[1]*extent
		_soft_contact(feet,radii,opacity,rotation,0.85)
		return
	for patch: Vector4 in patches:
		var relative := (Vector2(patch.x,patch.y)-anchor)*extent
		if flipped:
			relative.x *= -1.0
		var point := feet+relative.rotated(rotation)
		_soft_contact(point,Vector2(patch.z,patch.w)*extent,opacity,rotation,0.94)

func _paint_ground_shadows(order: Array,scale_value: float) -> void:
	# Two passes: no foreground shadow should paint over a character or a roof.
	for id in order:
		var e: Dictionary = state["entities"][id]
		var feet := _entity_feet(e,Vector2(displayed.get(id,Vector2(e["cell"]))))
		var creature: bool = e["kind"] == "creature"
		var extent := _visual_extent(e,scale_value)
		var flipped := int(e.get("facing",1)) < 0
		var rotation := deg_to_rad(float(e["rotation"])) if not creature else 0.0
		var opacity := 0.42 if bool(e["hidden"]) else 1.0
		var rect := sprite_rect(e["asset"],feet,extent)
		if not World.CATALOG[e["asset"]].get("flat",false):
			_cast_shadow(image_for(e["asset"]),feet,Rect2(rect.position-feet,rect.size),opacity,rotation,flipped,extent,creature)
	for id in order:
		var e: Dictionary = state["entities"][id]
		var feet := _entity_feet(e,Vector2(displayed.get(id,Vector2(e["cell"]))))
		var creature: bool = e["kind"] == "creature"
		var extent := _visual_extent(e,scale_value)
		var flipped := int(e.get("facing",1)) < 0
		var rotation := deg_to_rad(float(e["rotation"])) if not creature else 0.0
		var opacity := 0.42 if bool(e["hidden"]) else 1.0
		if not World.CATALOG[e["asset"]].get("flat",false):
			_contact_shadows(e["asset"],feet,extent,opacity,rotation,flipped)

func _concealed(e: Dictionary) -> bool:
	if master:
		return false
	if e.get("player",false):
		var owner := int(e.get("owner",0))
		if owner==local_id:
			return false
		var cell := Vector2i(Vector2(displayed.get("hero_%d"%owner,e["cell"])).round())
		return cloud_cells.has(cell) or cloud_cells.has(e["cell"])
	return cloud_cells.has(e["cell"])

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#101410"))
	var scale_value := _scale()
	var origin := _origin()
	var dims := World.dimensions(state)
	var bounds := Rect2(origin,Vector2(dims)*scale_value)
	if background != null:
		draw_texture_rect(background,bounds,false)
	else:
		draw_rect(bounds,Color("#394833"))
		for i in range(110):
			var p := origin+Vector2(float((i*73)%241)/10.0,float((i*47)%161)/10.0)*scale_value
			draw_circle(p,scale_value*(0.2+float(i%7)*0.07),Color(0.30,0.37,0.22,0.25))
	if grid_visible:
		var ink := Color(0.12,0.10,0.07,0.48)
		for x in range(dims.x+1):
			draw_line(origin+Vector2(x*scale_value,0),origin+Vector2(x*scale_value,bounds.size.y),ink,1)
		for y in range(dims.y+1):
			draw_line(origin+Vector2(0,y*scale_value),origin+Vector2(bounds.size.x,y*scale_value),ink,1)
	# Selection and placement show the real ground footprint, not the sprite outline.
	var selected_area := Rect2()
	var preview := Rect2()
	var preview_color := Color.TRANSPARENT
	var preview_cells := Vector2i.ZERO
	if state["entities"].has(chosen) and not _concealed(state["entities"][chosen]):
		var selected: Dictionary = state["entities"][chosen]
		selected_area = _screen_area(selected["cell"],World.footprint(selected))
		draw_rect(selected_area,Color(0.35,0.65,0.95,0.18) if master else Color(0.89,0.72,0.34,0.13))
		draw_rect(selected_area,Color("#91c8ff") if master else GOLD,false,2.0)
	if fog_mode == 0 and World.valid_cell(hover_cell,state) and (master or (not dragging.is_empty() and not player_move_mode)):
		var preview_size := Vector2i.ONE
		var preview_cell := hover_cell
		var allowed := true
		if master and not placement.is_empty() and World.CATALOG.has(placement):
			preview_size = World.default_footprint(placement)
			allowed = World.area_free(state,preview_cell,preview_size)
		elif not dragging.is_empty() and state["entities"].has(dragging):
			preview_size = World.footprint(state["entities"][dragging])
			preview_cell -= drag_offset
			allowed = World.area_free(state,preview_cell,preview_size,dragging)
		preview = _screen_area(preview_cell,preview_size)
		preview_color = Color("#a8d88c") if allowed else Color("#dc7568")
		preview_cells = preview_size
		draw_rect(preview,Color(preview_color.r,preview_color.g,preview_color.b,0.14))
	var order: Array = state["entities"].keys().filter(func(id): return not _concealed(state["entities"][id]))
	order.sort_custom(func(a,b):
		var ea: Dictionary = state["entities"][a]
		var eb: Dictionary = state["entities"][b]
		return _entity_feet(ea,Vector2(displayed.get(a,Vector2(ea["cell"])))).y < _entity_feet(eb,Vector2(displayed.get(b,Vector2(eb["cell"])))).y
	)
	_paint_ground_shadows(order,scale_value)
	rects.clear()
	for id in order:
		var e: Dictionary = state["entities"][id]
		var position_value: Vector2 = displayed.get(id,Vector2(e["cell"]))
		var feet := _entity_feet(e,position_value)
		var is_creature: bool = e["kind"] == "creature"
		var w := _visual_extent(e,scale_value)
		var moving := walking.has(id)
		var rect := sprite_rect(e["asset"],feet,w)
		var flipped := int(e.get("facing",1)) < 0
		var rotation := deg_to_rad(float(e["rotation"])) if not is_creature else 0.0
		var local_rect := Rect2(rect.position-feet,rect.size)
		var transform := _sprite_transform(feet,rotation,flipped)
		rects[id] = _transformed_bounds(local_rect,transform)
		var opacity := 0.42 if bool(e["hidden"]) else 1.0
		if is_creature:
			var team: Color = TEAMS.get(e["team"],GOLD)
			team.a = opacity
			_ellipse(feet,scale_value*0.39*maxi(World.footprint(e).x,World.footprint(e).y),team,true)
		if id == chosen:
			_ellipse(feet,scale_value*0.48*maxi(World.footprint(e).x,World.footprint(e).y),Color("#91c8ff") if master else GOLD,true)
		var texture := image_for(e["asset"])
		if texture != null:
			var tint := Color(1,1,1,opacity)
			if is_creature and w>=14.0:
				var mode := "dead" if int(e["hp"])<=0 else ("walk" if moving else "idle")
				var motion_time := float(walking[id]["elapsed"]) if moving else Motion.clock()
				if rig_pool.has(str(id)):
					var rig_flip := flipped
					if moving:
						var direction: Vector2 = walking[id]["goal"]-walking[id]["from"]
						if absf(direction.x)>0.01: rig_flip = direction.x<0.0
					rects[id]=rig_pool.paint(str(id),self,feet,w,rig_flip,tint,mode,motion_time,Motion.phase_for(str(id)))
				else:
					rects[id]=Motion.draw(self,texture,feet,w,ground_profile(e["asset"])[0],flipped,tint,e["asset"],mode,motion_time,Motion.phase_for(str(id)))
			else:
				draw_set_transform_matrix(transform)
				draw_texture_rect(texture,local_rect,false,tint)
				draw_set_transform(Vector2.ZERO)
		else:
			draw_circle(feet-Vector2(0,scale_value*0.28),scale_value*0.29,Color(0.32,0.25,0.16,opacity))
			draw_string(ThemeDB.fallback_font,feet-Vector2(scale_value*0.22,scale_value*0.21),str(e["name"]).left(1),HORIZONTAL_ALIGNMENT_LEFT,-1,16,GOLD)
		if is_creature and master:
			var hp := int(e["hp"])
			var max_hp := maxi(1,int(e["max_hp"]))
			var coverage := World.footprint(e)
			var bar_width := maxf(22,scale_value*0.85*coverage.x)
			var bar_pos := feet+Vector2(-bar_width*0.5,scale_value*(coverage.y*0.5-0.33))
			draw_rect(Rect2(bar_pos,Vector2(bar_width,5)),Color("#211c16"))
			draw_rect(Rect2(bar_pos,Vector2(bar_width*float(hp)/max_hp,5)),(Color("#c86559") if e["team"] == "enemy" else Color("#93b778")) if hp>0 else Color("#9b4e45"))
			if id == chosen:
				var caption := "%s  %d/%d" % [e["name"],hp,max_hp]
				var font := ThemeDB.fallback_font
				var width_value := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,13).x
				var point := feet+Vector2(-width_value*0.5,scale_value*(coverage.y*0.5+0.04))
				draw_rect(Rect2(point-Vector2(3,13),Vector2(width_value+6,17)),Color(0.07,0.08,0.07,0.85))
				draw_string(font,point,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,13,GOLD)

	# Outlines are drawn last, so a tall roof cannot hide the occupied cells.
	if selected_area.has_area() and master:
		draw_rect(selected_area,Color(0.57,0.78,1.0,0.72),false,1.5)
	if preview.has_area():
		draw_rect(preview,preview_color,false,2.0)
		var grid_color := Color(preview_color.r,preview_color.g,preview_color.b,0.55)
		for x in range(1,preview_cells.x):
			var gx := preview.position.x+x*scale_value
			draw_line(Vector2(gx,preview.position.y),Vector2(gx,preview.end.y),grid_color,1.0)
		for y in range(1,preview_cells.y):
			var gy := preview.position.y+y*scale_value
			draw_line(Vector2(preview.position.x,gy),Vector2(preview.end.x,gy),grid_color,1.0)

	if master and hero_only and gesture_dragged and state["entities"].has(dragging) and World.valid_cell(hover_cell,state):
		var hero: Dictionary = state["entities"][dragging]
		var texture := image_for(hero["asset"])
		if texture != null:
			var feet := _entity_feet(hero,Vector2(hover_cell-drag_offset))
			var ghost := sprite_rect(hero["asset"],feet,_visual_extent(hero,scale_value))
			draw_texture_rect(texture,ghost,false,Color(1.0,1.0,1.0,0.55))
	

func _draw_player_route(goal: Vector2i) -> void:
	var hero: Dictionary = state["entities"].get("hero_%d"%local_id,{})
	if hero.is_empty() or _concealed(hero) or not World.valid_cell(goal,state):
		return
	var route := _route_to(goal)
	var area := _screen_area(goal,World.footprint(hero))
	if route.is_empty():
		if goal!=hero["cell"]:
			fog_marks.draw_rect(area,Color("#ba5e53"),false,1.4)
		return
	var point := _point(Vector2(hero["cell"]))
	for cell in route:
		var next := _point(Vector2(cell))
		fog_marks.draw_line(point,next,Color(0.97,0.77,0.33,0.9),2.2,true)
		fog_marks.draw_circle(next,3.0,Color("#f8dda0"))
		point = next
	fog_marks.draw_rect(area,Color("#f5d485"),false,2.0)

func _draw_fog_marks() -> void:
	if master:
		var font := get_theme_default_font()
		for slot in state.get("spawns",{}):
			var cell: Vector2i = state["spawns"][slot]
			var area := _screen_area(cell,Vector2i.ONE)
			var point := area.get_center()
			var r := maxf(7.0,minf(area.size.x*0.43,17.0))
			fog_marks.draw_circle(point,r+2,Color("#1a2825"))
			fog_marks.draw_arc(point,r,0,TAU,24,Color("#9ad6b6"),2,true)
			var label := str(slot)
			var label_size := font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,13)
			fog_marks.draw_string(font,point+Vector2(-label_size.x/2,5),label,HORIZONTAL_ALIGNMENT_LEFT,-1,13,Color("#d2f3dd"))
		if spawn_slot>0 and World.valid_cell(hover_cell,state):
			var box := _screen_area(hover_cell,Vector2i.ONE)
			fog_marks.draw_rect(box,Color(0.5,0.8,0.65,0.25))
			fog_marks.draw_rect(box,Color("#9ad6b6"),false,2)
	if not master and (player_move_mode or not dragging.is_empty()) and World.valid_cell(hover_cell,state) and not camera_mode:
		_draw_player_route(hover_cell-drag_offset if not dragging.is_empty() else hover_cell)
	if master and fog_mode != 0 and World.valid_cell(hover_cell,state):
		var a := fog_start if World.valid_cell(fog_start,state) else hover_cell
		var b := hover_cell
		var lo := Vector2i(mini(a.x,b.x),mini(a.y,b.y))
		var hi := Vector2i(maxi(a.x,b.x),maxi(a.y,b.y))
		var area := _screen_area(lo,hi-lo+Vector2i.ONE)
		var color := Color("#af9cd5") if fog_mode == 1 else Color("#a5ce8b")
		fog_marks.draw_rect(area,Color(color.r,color.g,color.b,0.25))
		fog_marks.draw_rect(area,color,false,2.0)

func _hit(point: Vector2) -> String:
	# Prefer the closest anchor so tall trees do not swallow nearby creatures.
	var cell := _cell_at(point)
	if not master and cloud_cells.has(cell):
		return ""
	for id in state["entities"]:
		if hero_only and not state["entities"][id]["player"]:
			continue
		if _concealed(state["entities"][id]):
			continue
		if World.occupied_rect(state["entities"][id]).has_point(cell):
			return id
	var best := ""
	var distance := INF
	for id in rects:
		if state["entities"].has(id):
			if hero_only and not state["entities"][id]["player"]:
				continue
			if _concealed(state["entities"][id]):
				continue
		if state["entities"].has(id) and rects[id].has_point(point):
			var feet := _entity_feet(state["entities"][id],Vector2(displayed.get(id,Vector2(state["entities"][id]["cell"]))))
			var d := point.distance_to(feet)
			if d < distance:
				distance = d
				best = id
	return best

func _may_move(id: String) -> bool:
	var e: Dictionary = state["entities"].get(id,{})
	return not e.is_empty() and (master or (e["player"] and int(e["owner"]) == local_id and int(e["hp"])>0 and not _concealed(e)))

func _gui_input(event: InputEvent) -> void:
	if event is InputEventKey:
		# Consume camera movement keys while the map is focused so arrows do not
		# move GUI focus to buttons; key state itself drives smooth movement.
		if event.physical_keycode in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_SPACE]:
			accept_event()
		return
	if event is InputEventMouseMotion:
		if pan_active:
			_continue_pan(event.position)
			hover_cell = Vector2i(-1,-1)
			accept_event()
		else:
			hover_cell = _cell_at(event.position) if not camera_mode else Vector2i(-1,-1)
			if not pressed_entity.is_empty() and down_position.distance_to(event.position) > DRAG_THRESHOLD:
				gesture_dragged = true
		return
	if not event is InputEventMouseButton:
		return
	if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		grab_focus()
		set_zoom_at(zoom*1.12 if event.button_index == MOUSE_BUTTON_WHEEL_UP else zoom/1.12,event.position)
		accept_event()
		return
	if event.button_index in [MOUSE_BUTTON_MIDDLE,MOUSE_BUTTON_RIGHT]:
		if event.pressed:
			_begin_pan(event.button_index,event.position)
		elif pan_active and pan_button == event.button_index:
			_continue_pan(event.position)
			_end_pan()
		accept_event()
		return
	if event.button_index != MOUSE_BUTTON_LEFT:
		return
	if pan_active:
		if not event.pressed and pan_button == MOUSE_BUTTON_LEFT:
			_continue_pan(event.position)
			_end_pan()
		accept_event()
		return
	if event.pressed and (camera_mode or Input.is_physical_key_pressed(KEY_SPACE)):
		_begin_pan(MOUSE_BUTTON_LEFT,event.position)
		accept_event()
		return
	if camera_mode:
		accept_event()
		return
	var cell := _cell_at(event.position)
	if master and spawn_slot>0:
		if event.pressed and World.valid_cell(cell,state):
			spawn_requested.emit(spawn_slot,cell)
		accept_event()
		return
	if master and fog_mode != 0:
		if event.pressed:
			grab_focus()
			fog_start = cell if World.valid_cell(cell,state) else Vector2i(-1,-1)
		elif World.valid_cell(fog_start,state):
			var from := fog_start
			fog_start = Vector2i(-1,-1)
			if Rect2(Vector2.ZERO,size).has_point(event.position):
				fog_requested.emit(from,cell,fog_mode == 1)
		accept_event()
		return
	if event.pressed:
		grab_focus()
		_clear_entity_press()
		down_position = event.position
		if master and not placement.is_empty():
			if World.valid_cell(cell,state):
				place_requested.emit(placement,cell)
		else:
			var hit := _hit(event.position)
			if hit.is_empty() and not master and player_move_mode:
				var own := "hero_%d"%local_id
				if not _route_to(cell).is_empty():
					move_requested.emit(own,cell)
				accept_event()
				return
			if hit.is_empty():
				# A blank click only clears selection; it must never move a figure.
				chosen = ""
				selected.emit("")
			else:
				pressed_entity = hit
				pressed_was_selected = chosen == hit
				if not pressed_was_selected:
					chosen = hit
					selected.emit(hit)
				dragging = hit if _may_move(hit) else ""
				if not dragging.is_empty():
					var occupied := World.occupied_rect(state["entities"][hit])
					drag_offset = cell-occupied.position if occupied.has_point(cell) else Vector2i.ZERO
	elif not pressed_entity.is_empty():
		var was_drag := gesture_dragged or down_position.distance_to(event.position) > DRAG_THRESHOLD
		if was_drag:
			if _may_move(dragging) and Rect2(Vector2.ZERO,size).has_point(event.position):
				var target := cell-drag_offset
				if World.valid_cell(target,state) and target != state["entities"][dragging]["cell"] and (master or not _route_to(target).is_empty()):
					move_requested.emit(dragging,target)
		elif pressed_was_selected and chosen == pressed_entity:
			# Toggle on release, so dragging an already selected figure still works.
			chosen = ""
			selected.emit("")
		_clear_entity_press()
	accept_event()

func _can_drop_data(at_position: Vector2,data: Variant) -> bool:
	return master and fog_mode == 0 and not hero_only and not camera_mode and not pan_active and data is Dictionary and data.get("map_asset") is String and World.CATALOG.has(data["map_asset"]) and World.area_free(state,_cell_at(at_position),World.default_footprint(data["map_asset"]))

func _drop_data(at_position: Vector2,data: Variant) -> void:
	if _can_drop_data(at_position,data):
		place_requested.emit(data["map_asset"],_cell_at(at_position))
