extends RefCounted
## Procedural 2.5D sprite rig. Deforms the existing atlas art using an indexed
## mesh; no physics, network state, imported skeletons or combat rules change.
const COLS := 8
const ROWS := 9
const QUADRUPED := ["wolf","bear","boar","giant_spider","boss_spider_queen","boss_hydra","boss_dragon"]
const HEAVY := ["troll","boss_ogre","boss_colossus","boss_tree_guardian","boss_minotaur","boss_dragon","boss_hydra"]
static var _cache: Dictionary = {}
static var _indices := PackedInt32Array()

static func clock() -> float:
	return float(Time.get_ticks_msec())/1000.0

static func phase_for(id: String) -> float:
	return float(abs(id.hash())%1000)/1000.0*TAU

static func _smooth(a: float,b: float,t: float) -> float:
	var p:=clampf((t-a)/maxf(0.001,b-a),0,1)
	return p*p*(3.0-2.0*p)

# Returns normalized displacement relative to the original sprite square.
# Feet in an idle pose stay fixed; motion is weighted toward legs or torso.
static func offset(n: Vector2,anchor: Vector2,asset: String,mode: String,t: float,phase: float=0.0) -> Vector2:
	var h:=clampf((anchor.y-n.y)/maxf(anchor.y,0.1),0.0,1.0)
	var quadruped:=asset in QUADRUPED
	var heavy:=asset in HEAVY
	var breath:=sin(t*(1.9 if heavy else 2.8)+phase)
	var sway:=sin(t*(1.15 if heavy else 1.65)+phase*1.1)
	var torso:=_smooth(0.16,0.76,h)
	var bend:=n.x-anchor.x
	var result:=Vector2(sway*0.009*torso+breath*bend*0.009*torso,-breath*0.008*torso)
	if mode=="dead":
		return Vector2.ZERO
	if mode=="walk":
		var gait:=t*TAU*(1.55 if heavy else (2.5 if quadruped else 2.1))+phase
		# Alternating leg pairs, with a restrained lift instead of sliding the whole image.
		var lower: float=1.0-_smooth(0.06,0.39 if quadruped else 0.48,h)
		var side:=clampf((n.x-anchor.x)*5.0,-1.0,1.0)
		var step:=sin(gait)*side
		result.x+=step*lower*(0.044 if quadruped else 0.052)
		result.y-=maxf(0.0,step)*lower*0.024
		result.x+=0.019*torso+sin(gait+PI*0.5)*0.012*torso
		result.y-=absf(sin(gait))*0.018*torso
		if quadruped:
			# Forequarters and hindquarters counterbalance during the gait.
			result.y+=sin(gait)*bend*0.020*_smooth(0.1,0.6,h)
		return result
	if mode=="windup":
		var weight:=_smooth(0.0,1.0,t)
		result.x-=weight*0.042*torso
		result.y+=weight*0.025*torso
	elif mode=="attack":
		# Wind back, swing through, then release the upper-body twist.
		var strike:=sin(clampf(t,0.0,1.0)*PI)
		var twist:=sin(clampf(t,0.0,1.0)*TAU)
		result.x+=strike*(0.095 if heavy else 0.082)*torso
		result.y+=twist*0.024*torso
		result.x+=bend*strike*0.048*torso
		result.y-=strike*0.016*maxf(0.0,bend)*2.0
	elif mode=="cast":
		var lift:=sin(clampf(t,0.0,1.0)*PI)
		result.x+=lift*0.028*torso
		result.y-=lift*0.035*torso
		result.x+=bend*lift*0.05*torso
	elif mode=="hit":
		var recoil:=sin(clampf(t,0.0,1.0)*PI)
		result.x-=recoil*0.06*torso
		result.y+=recoil*0.028*torso
	elif mode=="guard":
		var brace:=sin(clampf(t,0.0,1.0)*PI)
		result.x-=brace*0.022*torso
		result.y+=brace*0.033*torso
	return result

static func _grid(texture: Texture2D) -> Dictionary:
	var key:=texture.get_instance_id()
	if _cache.has(key): return _cache[key]
	var source: Texture2D=texture
	var region:=Rect2(Vector2.ZERO,texture.get_size())
	var virtual_size:=Vector2(texture.get_size())
	var margin:=Vector2.ZERO
	if texture is AtlasTexture:
		source=texture.atlas
		region=texture.region
		margin=texture.margin.position
	if source==null or region.size.x<=1 or region.size.y<=1: return {}
	if _indices.is_empty():
		for y in range(ROWS):
			for x in range(COLS):
				var i:=y*(COLS+1)+x
				_indices.append_array(PackedInt32Array([i,i+1,i+COLS+1,i+1,i+COLS+2,i+COLS+1]))
	var normals:=PackedVector2Array()
	var uvs:=PackedVector2Array()
	var atlas_size:=Vector2(source.get_size())
	for y in range(ROWS+1):
		for x in range(COLS+1):
			var frac:=Vector2(float(x)/COLS,float(y)/ROWS)
			normals.append((margin+frac*region.size)/virtual_size)
			# Sample half a texel inward to prevent borrowing adjacent atlas cells.
			uvs.append((region.position+Vector2(0.5,0.5)+frac*(region.size-Vector2.ONE))/atlas_size)
	var result: Dictionary={"normals":normals,"uvs":uvs,"source":source,"texture":texture}
	_cache[key]=result
	return result

static func draw(canvas: CanvasItem,texture: Texture2D,feet: Vector2,extent: float,anchor: Vector2,flipped: bool,tint: Color,asset: String,mode: String,t: float,phase: float=0.0) -> Rect2:
	if texture==null: return Rect2(feet,Vector2.ZERO)
	var grid:=_grid(texture)
	if grid.is_empty(): return Rect2(feet,Vector2.ZERO)
	var points:=PackedVector2Array()
	var normals: PackedVector2Array=grid["normals"]
	points.resize(normals.size())
	var bounds:=Rect2()
	for i in range(normals.size()):
		var n:=normals[i]
		var local: Vector2=(n-anchor+offset(n,anchor,asset,mode,t,phase))*extent
		if flipped: local.x=-local.x
		var point:=feet+local
		points[i]=point
		bounds=Rect2(point,Vector2.ZERO) if i==0 else bounds.expand(point)
	var source: Texture2D=grid["source"]
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),_indices,points,PackedColorArray([tint]),grid["uvs"],PackedInt32Array(),PackedFloat32Array(),source.get_rid())
	return bounds
