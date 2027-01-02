extends Control
## Animated projected polyhedra; settles on the exact server-provided face.
signal finished
const Geometry=preload("res://ui/character_sheet/polyhedral_geometry.gd")
const DURATION:=1.85
const GOLD:=Color("#cba66a")
var elapsed:=0.0
var rolling:=false
var dice: Array=[]
var sides:=6
var values: Array=[]
var accent:=Color("#8fcaff")

func _ready()->void:
	custom_minimum_size=Vector2(420,250)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	clip_contents=true
	if is_instance_valid(InterfaceManager):
		accent=InterfaceManager.get_accent()
	resized.connect(queue_redraw)

func begin(die_sides: int,results: Array)->bool:
	if die_sides not in [4,6,8,10,12,20,100] or results.is_empty() or results.size()>10: return false
	for value in results:
		if int(value)<1 or int(value)>die_sides: return false
	dice.clear()
	sides=die_sides
	values=results.duplicate()
	for i in range(values.size()):
		var value:=int(values[i])
		if sides==100:
			# Percentile dice: 00 and 0 together represent 100.
			var digit:=value%100
			dice.append(_die(10,floori(digit/10.0)+1,i*2,"tens"))
			dice.append(_die(10,digit%10+1,i*2+1,"ones"))
		else: dice.append(_die(sides,value,i,"normal"))
	elapsed=0.0
	rolling=true
	show()
	queue_redraw()
	return true

func _die(shape: int,face: int,index: int,mode: String)->Dictionary:
	var geo: Dictionary=Geometry.SHAPES[shape]
	var ring: Array=geo["faces"][face-1]
	var a: Vector3=geo["vertices"][ring[0]]
	var b: Vector3=geo["vertices"][ring[1]]
	var c: Vector3=geo["vertices"][ring[2]]
	var normal: Vector3=(b-a).cross(c-a).normalized()
	if normal.dot(a)<0: normal=-normal
	var goal:=Quaternion(normal,Vector3.BACK)
	var axis:=Vector3(sin(index*2.7+.6),cos(index*1.7+.3),.75).normalized()
	return {"shape":shape,"face":face,"goal":goal,"axis":axis,"mode":mode,"index":index}

func _process(delta: float)->void:
	if not rolling: return
	elapsed+=delta
	if elapsed>=DURATION:
		elapsed=DURATION
		rolling=false
		finished.emit()
	queue_redraw()

func _project(p:Vector3,center:Vector2,radius:float)->Vector2:
	return center+Vector2(p.x,-p.y)*radius

func _orientation(d:Dictionary)->Basis:
	var t:=clampf(elapsed/DURATION,0,1)
	var spin:=Quaternion(d["axis"],TAU*(2.5+float(d["index"]%3)*.35)* (1.0-pow(1.0-t,1.8)))
	var rest: Quaternion=d["goal"]
	var mix:=smoothstep(.65,1.0,t)
	return Basis(spin.slerp(rest,mix))

func _draw_die(d:Dictionary,center:Vector2,radius:float)->void:
	var geo:Dictionary=Geometry.SHAPES[d["shape"]]
	var basis:=_orientation(d)
	var vertices: Array=[]
	for v in geo["vertices"]: vertices.append(basis*Vector3(v))
	var visible: Array=[]
	for i in range(geo["faces"].size()):
		var ring: Array=geo["faces"][i]
		var a:Vector3=vertices[ring[0]]
		var b:Vector3=vertices[ring[1]]
		var c:Vector3=vertices[ring[2]]
		var normal:Vector3=(b-a).cross(c-a).normalized()
		if normal.dot(a)<0: normal=-normal
		if normal.z<=.015: continue
		var mid:=Vector3.ZERO
		for k in ring: mid+=Vector3(vertices[k])
		mid/=float(ring.size())
		visible.append({"ring":ring,"normal":normal,"center":mid,"index":i})
	visible.sort_custom(func(a,b):return a["center"].z<b["center"].z)
	draw_set_transform(center+Vector2(0,radius*.65),0,Vector2(1,.24))
	for i in range(4,0,-1): draw_circle(Vector2.ZERO,radius*.72+i*2,Color(.02,.015,.01,.09))
	draw_set_transform(Vector2.ZERO)
	for face in visible:
		var points:=PackedVector2Array()
		for k in face["ring"]: points.append(_project(vertices[k],center,radius))
		var normal:Vector3=face["normal"]
		var light:=clampf(normal.dot(Vector3(-.4,.65,.65).normalized())*.55+.45,.15,1)
		var fill:=Color("#222726").lerp(accent.darkened(.65),light)
		if not rolling and int(face["index"])+1==int(d["face"]): fill=fill.lerp(accent,.24)
		draw_colored_polygon(points,fill)
		points.append(points[0])
		draw_polyline(points,GOLD.lerp(Color("#725634"),1-light),1.6,true)
		var mid:Vector2=_project(face["center"],center,radius)
		if normal.z<.25: continue
		var value:=int(face["index"])+1
		var caption:=str(value)
		if d["mode"]=="tens": caption="%02d"%((value-1)*10)
		elif d["mode"]=="ones": caption=str(value-1)
		if int(d["shape"])==6:
			_pips(face,vertices,value,center,radius)
		else:
			var font_size:=maxi(8,roundi(radius*.52*sqrt(normal.z)))
			var font:=ThemeDB.fallback_font
			var w:=font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
			draw_string_outline(font,mid+Vector2(-w*.5,font_size*.30),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,2,Color("#12100b"))
			draw_string(font,mid+Vector2(-w*.5,font_size*.30),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,Color("#f8dda0"))

func _pips(face:Dictionary,vertices:Array,value:int,center:Vector2,radius:float)->void:
	var ring:Array=face["ring"]
	var middle:Vector3=face["center"]
	var u:Vector3=(Vector3(vertices[ring[1]])-Vector3(vertices[ring[0]]))*.29
	var v:Vector3=(Vector3(vertices[ring[ring.size()-1]])-Vector3(vertices[ring[0]]))*.29
	var layout: Array=[Vector2.ZERO] if value==1 else [Vector2(-1,-1),Vector2(1,1)]
	if value==3 or value==5: layout.append(Vector2.ZERO)
	if value>=4: layout.append_array([Vector2(-1,1),Vector2(1,-1)])
	if value==6: layout.append_array([Vector2(-1,0),Vector2(1,0)])
	for p in layout:
		draw_circle(_project(middle+u*p.x+v*p.y,center,radius),maxf(1.7,radius*.09*sqrt(float(face["normal"].z))),Color("#f6deb1"),true,-1,true)

func _draw()->void:
	if dice.is_empty(): return
	var columns:=mini(5,values.size())
	var rows:=ceili(float(values.size())/columns)
	var cell:=Vector2(size.x/columns,size.y/rows)
	for i in range(dice.size()):
		var d:Dictionary=dice[i]
		var logical:=i/2 if sides==100 else i
		var col:=logical%columns
		var row:=logical/columns
		var center:=Vector2((col+.5)*cell.x,(row+.48)*cell.y)
		var r:=minf(cell.x*.36,cell.y*.37)
		if sides==100:
			r=minf(cell.x*.22,cell.y*.33)
			center.x+=(-1 if i%2==0 else 1)*cell.x*.24
		var t:=clampf(elapsed/DURATION,0,1)
		center.y-=sin(t*PI)*absf(sin(elapsed*8+i*1.6))*r*.30
		_draw_die(d,center,r)
