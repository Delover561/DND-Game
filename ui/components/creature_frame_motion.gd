extends Node2D
## Whole-figure, frame-by-frame animation. No separate limbs, bones or meshes.
## Original atlas art is always used in the idle stance and on missing frames.
const Layout = preload("res://ui/components/creature_frame_layout.gd")
const ASSETS := ["warrior", "goblin", "wolf", "mage"]
const ORIGINAL := "res://assets/world/props_atlas.png"
const FRAME_DIR := "res://assets/world/frames/"
const BASE := {"warrior":[0,Vector2(.58,.96)],"goblin":[4,Vector2(.47,.93)],"wolf":[6,Vector2(.50,.87)],"mage":[1,Vector2(.51,.95)]}
const DURATION := {"idle":2.5,"walk":.55,"windup":.14,"attack":.55,"guard":.8,"hit":.32,"cast":.88,"dead":1.0}
static var cached: Dictionary = {}
var asset := ""
var valid := false
var frames: Array = []
var original: Dictionary = {}

func build(kind: String) -> void:
	asset = kind
	if not BASE.has(asset): return
	if cached.has(asset):
		original=cached[asset]["original"]
		frames=cached[asset]["frames"]
		valid=not original.is_empty()
		return
	if not ResourceLoader.exists(ORIGINAL): return
	var sheet: Texture2D=load(ORIGINAL)
	if sheet==null: return
	var source := sheet.get_image()
	if source==null or source.is_empty(): return
	if source.is_compressed(): source.decompress()
	var def: Array=BASE[asset]
	var index: int=def[0]
	var anchor: Vector2=def[1]
	var size := Vector2(source.get_size())/4.0
	var cell := Vector2(index%4,floori(float(index)/4.0))
	var start := Vector2i((cell*size).floor())
	var finish := Vector2i(((cell+Vector2.ONE)*size).floor())
	original={"texture":_tile(source,Rect2i(start,finish-start)),"rect":Rect2(-anchor,Vector2.ONE)}
	var path := FRAME_DIR+asset+".png"
	if ResourceLoader.exists(path) and Layout.FRAMES.has(asset):
		var atlas: Texture2D=load(path)
		if atlas!=null:
			var image := atlas.get_image()
			if image!=null and not image.is_empty():
				if image.is_compressed(): image.decompress()
				for m in Layout.FRAMES[asset]:
					var region := Rect2i(int(m[0]),int(m[1]),int(m[2]),int(m[3]))
					if region.size.x<1 or region.size.y<1 or not Rect2i(Vector2i.ZERO,image.get_size()).encloses(region):
						frames.append(original)
						continue
					frames.append({"texture":_tile(image,region),"rect":Rect2(float(m[4]),float(m[5]),float(m[6]),float(m[7]))})
	cached[asset]={"original":original,"frames":frames}
	valid=not original.is_empty()

func _tile(image: Image, region: Rect2i) -> ImageTexture:
	var tile := image.get_region(region)
	tile.generate_mipmaps()
	return ImageTexture.create_from_image(tile)

func clip_length(mode: String) -> float:
	return float(DURATION.get(mode,1.0))

# Indices refer to 4x4 complete-figure atlas. -1 is the exact original sprite.
func frame_index(mode: String, time: float, phase: float=0.0) -> int:
	var t := clampf(time,0.0,1.0)
	if asset=="mage":
		if mode.begins_with("cast"):
			if t<.16: return 4
			if t<.40: return 5
			if t<.71:
				match mode:
					"cast_fire","cast_fireball","cast_burning","cast_scorch": return 12
					"cast_frost": return 13
					"cast_shock","cast_thunder": return 14
					"cast_false_life": return 15
					_: return 6
			return 7 if t<.94 else -1
		if mode=="guard": return 9 if t>.2 else 8
		if mode=="hit": return 10 if t<.65 else 11
		if mode=="dead": return -1
	match mode:
		"walk": return posmod(floori((time+phase*.025)*8.0),4)
		"windup": return -1 if t<.35 else 4
		"attack":
			if t<.16:return 4
			if t<.43:return 5
			if t<.65:return 6
			if t<.80:return 7
			if t<.96:return 8
			return -1
		"guard": return -1 if t<.10 else (9 if t<.30 else 10)
		"hit": return 11 if t<.72 else -1
		"cast": return 13 if t<.72 else 8 if t<.9 else -1
		"dead": return 14 if t<.48 else 15
	return -1

func sample_frame(mode: String, time: float, phase: float=0.0) -> Dictionary:
	var index := frame_index(mode,time,phase)
	return frames[index] if index>=0 and index<frames.size() else original

func paint(canvas: CanvasItem, feet: Vector2, extent: float, flipped: bool, tint: Color, mode: String, time: float, phase: float) -> Rect2:
	if not valid: return Rect2(feet,Vector2.ZERO)
	var frame := sample_frame(mode,time,phase)
	var rect: Rect2=frame["rect"]
	# Very subtle breathing on the intact original image, grounded at the feet.
	# All action silhouettes are separate hand-painted full-figure frames.
	var breathing := 1.0+sin(time*2.35+phase)*.006 if mode=="idle" else 1.0
	var scale := Vector2(-extent if flipped else extent,extent*breathing)
	var transform := Transform2D(0.0,scale,0.0,feet)
	canvas.draw_set_transform_matrix(transform)
	canvas.draw_texture_rect(frame["texture"],rect,false,tint)
	canvas.draw_set_transform(Vector2.ZERO)
	var a := transform*rect.position
	var b := transform*rect.end
	return Rect2(a,b-a).abs()
