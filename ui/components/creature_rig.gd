extends Node2D
## Articulated 2D rig. Independent bones, detachable texture parts and authored clips.
## The map and arena sample the AnimationPlayer and draw the textured bones in their
## own depth-sorted canvas, so roofs, selection rings and floating damage stay ordered.
const ASSETS := ["warrior", "goblin", "wolf"]
const UNIT := 256.0
const ART := "res://assets/world/rigs/"
const JOINT_ART := {"warrior":[[-37.0,-62.9,71.04,0],[-55.44,-54.32,107.52,0],[-27.7891,-5.1845,39.8173,-0.449156],[-23.4061,-5.0557,35.9518,-0.203045],[-28.2345,-5.8071,38.447,-0.463648],[-18.4847,-4.6614,30.8615,-0.099669],[-19.8339,-4.8375,46.4403,0.197396],[-25.3946,-5.8196,50.7892,0.036748],[-30.0899,-6.5743,48.5484,-0.290182],[-27.9776,-7.8337,53.717,-0.039979],[-63.1103,-109.2981,127.5493,-0.006993],[-48.96,-49.92,92.16,0]],"goblin":[[-41.73,-60.45,74.88,0],[-52.25,-56.1,105.6,0],[-30.391,-8.8541,45.9455,-0.473681],[-27.6585,-8.0952,43.1743,-0.103972],[-14.7774,-7.3887,42.9887,0.567302],[-11.4603,-5.4736,32.8413,0.401683],[-32.2164,-7.9853,52.8679,-0.255809],[-28.4574,-6.6959,53.5669,0.023252],[-25.1173,-7.7064,54.8014,0.045082],[-21.3119,-7.9236,52.46,0.220362],[-40.8452,-69.8907,87.1365,-0.055886],[-40.32,-40.32,80.64,0]],"wolf":[[-79.54,-84.46,157.44,0],[-31.5,-51.0,96.0,0],[-19.8,-43.2,69.12,0],[-87.45,-21.2,101.76,0],[-21.0159,-7.3664,41.5986,-0.008333],[-16.6887,-6.49,35.6025,0.129355],[-21.2055,-5.9455,38.0509,-0.223828],[-14.6586,-5.1217,33.9091,0.185348],[-17.8022,-6.3433,39.2876,0.031486],[-19.7223,-8.0862,37.8669,-0.103082],[-20.6716,-5.9335,36.7495,-0.200399],[-17.758,-6.2893,35.516,-0.194241]]}
var skeleton: Skeleton2D
var player: AnimationPlayer
var bones: Dictionary = {}
var pieces: Array[Dictionary] = []
var rest_positions: Dictionary = {}
var asset := ""
var current := ""
var valid := false
var joint_art: Array = []
static var _tile_cache: Dictionary = {}

func build(kind: String) -> void:
	asset = kind
	var path := ART + asset + ".png"
	if not ResourceLoader.exists(path): return
	var sheet: Texture2D = load(path)
	if sheet == null: return
	joint_art = JOINT_ART.get(asset,[])
	skeleton = Skeleton2D.new()
	skeleton.name = "Skeleton"
	add_child(skeleton)
	_bone("base", "", Vector2.ZERO)
	if asset == "wolf": _wolf(sheet)
	else: _humanoid(sheet)
	player = AnimationPlayer.new()
	player.name = "Clips"
	# Explicitly sampled by the renderer; no duplicate clock or networking.
	player.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	add_child(player)
	var library := AnimationLibrary.new()
	player.add_animation_library("", library)
	if asset == "wolf": _wolf_clips(library)
	else: _human_clips(library)
	valid = true

func _bone(key: String, parent_key: String, point: Vector2) -> void:
	var parent: Node2D = skeleton if parent_key.is_empty() else bones[parent_key]
	var bone := Bone2D.new()
	bone.name = key
	bone.set_autocalculate_length_and_angle(false)
	bone.set_length(16.0)
	bone.position = point
	bone.rest = bone.transform
	parent.add_child(bone)
	bones[key] = bone
	rest_positions[key] = point

func _piece(sheet: Texture2D, key: String, index: int, box: Vector2, pivot: Vector2, layer: int) -> void:
	var cell := Vector2(sheet.get_size()) / 4.0
	var region := Rect2(Vector2(index % 4, floori(float(index)/4.0))*cell, cell)
	var cache_key := asset + ":" + str(index)
	var source: Texture2D = _tile_cache.get(cache_key)
	if source == null:
		# Isolated mipmapped pieces avoid shimmering at miniature/map sizes.
		# Separate textures also prevent adjacent atlas parts bleeding into a joint.
		var image := sheet.get_image()
		if image != null and not image.is_empty():
			if image.is_compressed(): image.decompress()
			var from := Vector2i(region.position.round())
			var to := Vector2i(region.end.round())
			var tile := image.get_region(Rect2i(from,to-from))
			tile.generate_mipmaps()
			source = ImageTexture.create_from_image(tile)
		else:
			var fallback := AtlasTexture.new()
			fallback.atlas = sheet
			fallback.region = region
			fallback.filter_clip = true
			source = fallback
		_tile_cache[cache_key] = source
	# Generated atlas is normalized during packaging into equally sized cells.
	# Pivot coordinates are relative to the whole normalized tile.
	var rect := Rect2(-pivot*box, box)
	var correction := 0.0
	if index < joint_art.size():
		var m: Array = joint_art[index]
		rect = Rect2(float(m[0]),float(m[1]),float(m[2]),float(m[2]))
		correction = float(m[3])
	pieces.append({"bone":bones[key], "texture":source, "rect":rect, "layer":layer,"correction":correction,"region":region})

func _humanoid(sheet: Texture2D) -> void:
	# Wider shoulder and hip spacing. Goblins have a slightly shorter, stockier build.
	var goblin := asset == "goblin"
	var thigh := 32.0 if goblin else 38.0
	var hip_y := -67.0 if goblin else -78.0
	var arm := 29.0 if goblin else 32.0
	_bone("torso", "base", Vector2(-4,-91 if goblin else -109))
	_bone("head", "torso", Vector2(3,-32 if goblin else -36))
	_bone("far_arm", "torso", Vector2(28,-31 if goblin else -36))
	_bone("far_fore", "far_arm", Vector2(0,arm-2))
	_bone("shield", "far_fore", Vector2(1,21))
	_bone("near_arm", "torso", Vector2(-30,-31 if goblin else -35))
	_bone("near_fore", "near_arm", Vector2(0,arm))
	_bone("weapon", "near_fore", Vector2(0,23 if goblin else 26))
	_bone("far_thigh", "base", Vector2(23,hip_y))
	_bone("far_shin", "far_thigh", Vector2(1,thigh))
	_bone("near_thigh", "base", Vector2(-24,hip_y+2))
	_bone("near_shin", "near_thigh", Vector2(0,thigh-1))
	_piece(sheet,"far_thigh",8,Vector2(62,62),Vector2(.50,.22),0)
	_piece(sheet,"far_shin",9,Vector2(63,63),Vector2(.50,.22),1)
	_piece(sheet,"far_arm",4,Vector2(59,59),Vector2(.50,.22),2)
	_piece(sheet,"far_fore",5,Vector2(58,58),Vector2(.50,.22),3)
	_piece(sheet,"near_thigh",6,Vector2(65,65),Vector2(.50,.22),4)
	_piece(sheet,"near_shin",7,Vector2(65,65),Vector2(.50,.22),5)
	_piece(sheet,"torso",1,Vector2(116,116),Vector2(.50,.48),6)
	_piece(sheet,"head",0,Vector2(74,74),Vector2(.50,.74),7)
	_piece(sheet,"near_arm",2,Vector2(65,65),Vector2(.50,.24),8)
	_piece(sheet,"near_fore",3,Vector2(58,58),Vector2(.50,.24),9)
	_piece(sheet,"weapon",10,Vector2(123,123) if asset=="warrior" else Vector2(91,91),Vector2(.50,.79),10)
	_piece(sheet,"shield",11,Vector2(91,91) if asset=="warrior" else Vector2(65,65),Vector2(.50,.50),11)

func _wolf(sheet: Texture2D) -> void:
	_bone("torso","base",Vector2(-10,-68))
	_bone("head","torso",Vector2(56,-14))
	_bone("jaw","head",Vector2(12,13))
	_bone("tail","torso",Vector2(-64,-14))
	_bone("far_front","torso",Vector2(49,9))
	_bone("far_front_low","far_front",Vector2(0,26))
	_bone("far_hind","torso",Vector2(-39,9))
	_bone("far_hind_low","far_hind",Vector2(0,25))
	_bone("front","torso",Vector2(31,20))
	_bone("front_low","front",Vector2(0,26))
	_bone("hind","torso",Vector2(-55,20))
	_bone("hind_low","hind",Vector2(0,25))
	_piece(sheet,"tail",3,Vector2(82,82),Vector2(.76,.25),0)
	_piece(sheet,"far_front",8,Vector2(49,49),Vector2(.5,.2),1)
	_piece(sheet,"far_front_low",9,Vector2(49,49),Vector2(.5,.2),2)
	_piece(sheet,"far_hind",10,Vector2(55,55),Vector2(.5,.2),3)
	_piece(sheet,"far_hind_low",11,Vector2(49,49),Vector2(.5,.2),4)
	_piece(sheet,"torso",0,Vector2(165,165),Vector2(.5,.52),5)
	_piece(sheet,"hind",6,Vector2(59,59),Vector2(.5,.24),6)
	_piece(sheet,"hind_low",7,Vector2(50,50),Vector2(.5,.23),7)
	_piece(sheet,"front",4,Vector2(49,49),Vector2(.5,.2),8)
	_piece(sheet,"front_low",5,Vector2(48,48),Vector2(.5,.2),9)
	_piece(sheet,"jaw",2,Vector2(49,49),Vector2(.24,.45),10)
	_piece(sheet,"head",1,Vector2(87,87),Vector2(.33,.56),11)

# A pose maps bones to degrees and optionally to local offset (x,y).
# Every track includes every key, preventing a prior attack from leaking into idle.
func _clip(lib: AnimationLibrary, label: String, length: float, looped: bool, frames: Array) -> void:
	var anim := Animation.new()
	anim.length = length
	anim.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
	for key in bones:
		var path := str(get_path_to(bones[key]))
		# AnimationPlayer root is its parent (this rig).
		var rot := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(rot, NodePath(path+":rotation"))
		var pos := anim.add_track(Animation.TYPE_VALUE)
		anim.track_set_path(pos, NodePath(path+":position"))
		anim.track_set_interpolation_type(rot,Animation.INTERPOLATION_LINEAR)
		anim.track_set_interpolation_type(pos,Animation.INTERPOLATION_LINEAR)
		for frame in frames:
			var pose: Dictionary = frame[1]
			var values: Array = pose.get(key,[0.0,0.0,0.0])
			var time: float = float(frame[0])*length
			anim.track_insert_key(rot,time,deg_to_rad(float(values[0])))
			anim.track_insert_key(pos,time,rest_positions[key]+Vector2(float(values[1]) if values.size()>1 else 0.0,float(values[2]) if values.size()>2 else 0.0))
	lib.add_animation(label,anim)

func _human_pose(changes: Dictionary = {}) -> Dictionary:
	var pose := {"near_arm":[12],"near_fore":[-23],"weapon":[155],"far_arm":[-12],"far_fore":[-25],"shield":[37],"near_thigh":[9],"near_shin":[-8],"far_thigh":[-9],"far_shin":[8]}
	pose.merge(changes,true)
	return pose

func _human_clips(lib: AnimationLibrary) -> void:
	var idle := _human_pose()
	_clip(lib,"idle",2.5,true,[[0,idle],[.5,_human_pose({"torso":[-1,0,-2],"head":[3],"near_arm":[15],"far_arm":[-15]})],[1,idle]])
	var a := _human_pose({"near_thigh":[-29],"near_shin":[13],"far_thigh":[26],"far_shin":[-32],"near_arm":[31],"far_arm":[-31],"torso":[-3,0,-2]})
	var b := _human_pose({"near_thigh":[26],"near_shin":[-32],"far_thigh":[-29],"far_shin":[13],"near_arm":[-19],"far_arm":[10],"torso":[2,0,-2]})
	_clip(lib,"walk",.58,true,[[0,a],[.25,_human_pose({"near_shin":[-34],"torso":[0,0,-4]})],[.5,b],[.75,_human_pose({"far_shin":[-34],"torso":[0,0,-4]})],[1,a]])
	var wind := _human_pose({"torso":[-12,-6,2],"head":[8],"near_arm":[104],"near_fore":[-86],"weapon":[-30],"far_arm":[-28],"far_fore":[-40],"shield":[65],"near_thigh":[17],"near_shin":[-15]})
	var slash := _human_pose({"torso":[17,9,0],"head":[-9],"near_arm":[-103],"near_fore":[-16],"weapon":[185],"far_arm":[5],"near_thigh":[-13],"near_shin":[10]})
	_clip(lib,"attack",.55,false,[[0,idle],[.23,wind],[.38,wind],[.54,slash],[.72,slash],[1,idle]])
	_clip(lib,"windup",.14,false,[[0,idle],[1,_human_pose({"torso":[-6,-3,1],"near_arm":[28],"near_fore":[-42]})]])
	var block := _human_pose({"torso":[-9,-3,8],"head":[5],"far_arm":[-83],"far_fore":[-48],"shield":[131],"near_arm":[-30],"near_fore":[-40],"weapon":[110],"near_thigh":[16],"near_shin":[-27],"far_thigh":[-15],"far_shin":[25]})
	_clip(lib,"guard",.8,false,[[0,idle],[.25,block],[.78,block],[1,block]])
	_clip(lib,"hit",.32,false,[[0,idle],[.3,_human_pose({"torso":[-18,-9,4],"head":[-13],"near_arm":[28],"far_arm":[-40],"near_thigh":[15],"near_shin":[-15]})],[1,idle]])
	_clip(lib,"cast",.88,false,[[0,idle],[.4,_human_pose({"near_arm":[-115],"near_fore":[-50],"weapon":[155],"head":[-8],"far_arm":[-72],"far_fore":[-35]})],[.7,_human_pose({"near_arm":[-85],"near_fore":[4],"weapon":[80]})],[1,idle]])
	_clip(lib,"dead",1.0,false,[[0,_human_pose({"base":[-82,-20,-12]})],[1,_human_pose({"base":[-82,-20,-12]})]])

func _wolf_clips(lib: AnimationLibrary) -> void:
	var idle := {"head":[-3],"tail":[-7],"hind":[12],"hind_low":[-16],"far_hind":[10],"far_hind_low":[-12]}
	var breathe := idle.duplicate(true)
	breathe.merge({"head":[1,0,-1],"tail":[7],"torso":[0,0,-2],"front_low":[0,0,2],"hind_low":[-16,0,2]},true)
	_clip(lib,"idle",2.2,true,[[0,idle],[.5,breathe],[1,idle]])
	var a := {"front":[-30],"front_low":[18],"far_front":[30],"far_front_low":[-28],"hind":[24],"hind_low":[-34],"far_hind":[-24],"far_hind_low":[20],"tail":[-10],"torso":[-2,0,-2]}
	var b := {"front":[30],"front_low":[-28],"far_front":[-30],"far_front_low":[18],"hind":[-24],"hind_low":[20],"far_hind":[24],"far_hind_low":[-34],"tail":[10],"torso":[2,0,-2]}
	_clip(lib,"walk",.48,true,[[0,a],[.25,idle],[.5,b],[.75,idle],[1,a]])
	var crouch := {"torso":[-7,-7,11],"head":[-10],"jaw":[12],"front":[22],"front_low":[-30],"hind":[30],"hind_low":[-40],"tail":[-15]}
	var bite := {"torso":[8,13,-12],"head":[8,8,2],"jaw":[31],"front":[-53],"front_low":[-18],"far_front":[-40],"hind":[28],"hind_low":[-5],"tail":[-25]}
	var snap := bite.duplicate(true)
	snap["jaw"]=[0]
	_clip(lib,"windup",.14,false,[[0,idle],[1,crouch]])
	_clip(lib,"attack",.55,false,[[0,idle],[.25,crouch],[.44,bite],[.54,snap],[1,idle]])
	_clip(lib,"guard",.8,false,[[0,idle],[.28,crouch],[1,crouch]])
	_clip(lib,"hit",.32,false,[[0,idle],[.3,{"torso":[-13,-9,5],"head":[-15],"jaw":[16],"front":[20],"hind":[-15],"tail":[24]}],[1,idle]])
	_clip(lib,"cast",.88,false,[[0,idle],[.4,bite],[.7,snap],[1,idle]])
	_clip(lib,"dead",1.0,false,[[0,{"base":[-72,-18,-12]}],[1,{"base":[-72,-18,-12]}]])

func sample(mode: String, time: float, phase: float=0.0) -> void:
	if not valid: return
	if not player.has_animation(mode): mode = "idle"
	var clip := player.get_animation(mode)
	if current != mode:
		player.play(mode)
		current = mode
	var t := clampf(time,0.0,1.0)*clip.length
	if clip.loop_mode != Animation.LOOP_NONE:
		t = fposmod(time+phase*.11,clip.length)
	player.seek(t,true)

func art_transform(part: Dictionary) -> Transform2D:
	var key := str(part["bone"].name)
	var shape := Vector2.ONE
	if asset == "wolf":
		if "front" in key or "hind" in key:
			shape.x = 1.65 if "low" in key else 1.30
		elif key == "torso": shape = Vector2(1.0,0.94)
	else:
		var goblin := asset == "goblin"
		if key == "torso": shape = Vector2(1.27 if goblin else 1.20,0.88 if goblin else 1.03)
		elif key == "head": shape = Vector2(1.08,1.04)
		elif "arm" in key: shape = Vector2(1.42 if goblin else 1.33,0.91 if goblin else 1.0)
		elif "fore" in key: shape = Vector2(1.42 if goblin else 1.35,0.92 if goblin else 1.0)
		elif "thigh" in key: shape = Vector2(1.53 if goblin else 1.48,0.86 if goblin else 1.0)
		elif "shin" in key: shape = Vector2(1.52 if goblin else 1.45,0.84 if goblin else 1.0)
	return Transform2D(0.0,shape,0.0,Vector2.ZERO)*Transform2D(float(part["correction"]),Vector2.ZERO)

func paint(canvas: CanvasItem, feet: Vector2, extent: float, flipped: bool, tint: Color, mode: String, time: float, phase: float) -> Rect2:
	sample(mode,time,phase)
	var factor := extent/UNIT * (1.09 if asset == "warrior" else 1.15 if asset == "goblin" else 1.0)
	# Wolf art is wider than tall; preserve existing low silhouette.
	var transform := Transform2D(0.0,Vector2(-factor if flipped else factor,factor),0.0,feet)
	var result := Rect2()
	var first := true
	for part in pieces:
		var bone: Bone2D = part["bone"]
		var local := global_transform.affine_inverse()*bone.global_transform
		var combined := transform*local*art_transform(part)
		canvas.draw_set_transform_matrix(combined)
		var rect: Rect2=part["rect"]
		canvas.draw_texture_rect(part["texture"],rect,false,tint)
		for corner in [rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)]:
			var point: Vector2=combined*corner
			result=Rect2(point,Vector2.ZERO) if first else result.expand(point)
			first=false
	canvas.draw_set_transform(Vector2.ZERO)
	return result
