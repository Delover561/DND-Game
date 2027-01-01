extends RefCounted
## Pure visual geometry: a rotating icosahedron with 20 numbered triangular sides.
## Never generates a combat roll. The final face is picked by the server's event.
const DURATION := 2.0
const SPIN := 1.25
const GOLD := Color("#e9c88d")
const LIGHT := Color("#f9e9c9")
const PHI := 1.61803398875
const VERTICES := [Vector3(-1,PHI,0),Vector3(1,PHI,0),Vector3(-1,-PHI,0),Vector3(1,-PHI,0),Vector3(0,-1,PHI),Vector3(0,1,PHI),Vector3(0,-1,-PHI),Vector3(0,1,-PHI),Vector3(PHI,0,-1),Vector3(PHI,0,1),Vector3(-PHI,0,-1),Vector3(-PHI,0,1)]
const FACES := [[0,11,5],[0,5,1],[0,1,7],[0,7,10],[0,10,11],[1,5,9],[5,11,4],[11,10,2],[10,7,6],[7,1,8],[3,9,4],[3,4,2],[3,2,6],[3,6,8],[3,8,9],[4,9,5],[2,4,11],[6,2,10],[8,6,7],[9,8,1]]

static func has_roll(event: Dictionary) -> bool:
	return event.get("kind","")=="attack" and int(event.get("roll",0))>=1 and int(event.get("roll",0))<=20

static func final_basis(roll: int) -> Basis:
	var f: Array=FACES[clampi(roll,1,20)-1]
	var normal: Vector3=(VERTICES[f[0]]+VERTICES[f[1]]+VERTICES[f[2]]).normalized()
	var basis := Basis(Quaternion(normal,Vector3(0,0,1)))
	var tip: Vector3=basis*VERTICES[f[0]]
	var angle := -PI*.5-atan2(tip.y,tip.x)
	return Basis(Vector3(0,0,1),angle)*basis

static func die_basis(roll: int,elapsed: float) -> Basis:
	var p := clampf(elapsed/SPIN,0,1)
	var spin := pow(1.0-p,2.1)*TAU
	return Basis.from_euler(Vector3(spin*2.35,spin*1.72,spin*.83))*final_basis(roll)

static func _text(c: CanvasItem,value: String,point: Vector2,font_size: int,color: Color) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var baseline := point+Vector2(-width*.5,(font.get_ascent(font_size)-font.get_descent(font_size))*.5)
	c.draw_string_outline(font,baseline,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,3,Color("#16120e"))
	c.draw_string(font,baseline,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

static func _fitted(c: CanvasItem,value: String,point: Vector2,max_width: float,font_size: int,color: Color) -> void:
	var font := ThemeDB.fallback_font
	while font_size>10 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>max_width: font_size-=1
	while value.length()>2 and font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>max_width: value=value.left(value.length()-2)+"…"
	_text(c,value,point,font_size,color)

static func _diamond(c: CanvasItem,p: Vector2,r: float,color: Color) -> void:
	c.draw_colored_polygon(PackedVector2Array([p+Vector2(0,-r),p+Vector2(r,0),p+Vector2(0,r),p+Vector2(-r,0)]),color)

static func _die(c: CanvasItem,center: Vector2,radius: float,roll: int,elapsed: float) -> void:
	var basis := die_basis(roll,elapsed)
	var points: Array[Vector3]=[]
	var screens: Array[Vector2]=[]
	for v in VERTICES:
		var p: Vector3=basis*v.normalized()
		points.append(p)
		screens.append(center+Vector2(p.x,p.y)*radius*(1.0+.10*p.z))
	var surfaces: Array[Dictionary]=[]
	for i in range(FACES.size()):
		var f: Array=FACES[i]
		var normal: Vector3=(points[f[0]]+points[f[1]]+points[f[2]]).normalized()
		if normal.z<=0.015: continue
		surfaces.append({"i":i,"normal":normal})
	surfaces.sort_custom(func(a,b):return a["normal"].z<b["normal"].z)
	for surface in surfaces:
		var i: int=surface["i"]
		var f: Array=FACES[i]
		var n: Vector3=surface["normal"]
		var poly:=PackedVector2Array([screens[f[0]],screens[f[1]],screens[f[2]]])
		var intensity:=clampf(n.dot(Vector3(-.35,-.65,.9).normalized())*.6+.40,.10,1.0)
		var face_color:=Color("#102e2a").lerp(Color("#5b9e8d"),intensity)
		if elapsed>=SPIN and i==roll-1: face_color=Color("#33665b")
		c.draw_colored_polygon(poly,face_color)
		c.draw_polyline(PackedVector2Array([poly[0],poly[1],poly[2],poly[0]]),GOLD,1.45,true)
		var area:=absf((poly[1]-poly[0]).cross(poly[2]-poly[0]))*.5
		if area<radius*radius*.055: continue
		var point: Vector2=(poly[0]+poly[1]+poly[2])/3.0
		var font_size:=clampi(roundi(radius*(.40 if n.z>.88 else .22)*sqrt(n.z)),9,35)
		_text(c,str(i+1),point,font_size,LIGHT)

static func draw(c: CanvasItem,space: Vector2,event: Dictionary,elapsed: float,actor: String) -> void:
	if not has_roll(event) or space.x<70 or space.y<100: return
	var roll:=int(event["roll"])
	var shadow:=StyleBoxFlat.new()
	shadow.bg_color=Color(.075,.064,.043,.94)
	shadow.border_color=Color("#b4935c")
	shadow.set_border_width_all(2)
	shadow.set_corner_radius_all(10)
	shadow.shadow_color=Color(0,0,0,.5)
	shadow.shadow_size=8
	var w:=minf(336.0,space.x-18)
	var h:=minf(260.0,space.y-18)
	var panel:=Rect2((space-Vector2(w,h))*.5,Vector2(w,h))
	c.draw_style_box(shadow,panel)
	c.draw_rect(panel.grow(-6),Color(.78,.62,.34,.25),false,1)
	for p in [panel.position+Vector2(9,9),panel.position+Vector2(w-9,9),panel.position+Vector2(9,h-9),panel.end-Vector2(9,9)]: _diamond(c,p,3.2,GOLD)
	var center:=panel.get_center()
	_fitted(c,actor+" · "+str(event.get("card_name","Атака")),Vector2(center.x,panel.position.y+16),w-32,14,GOLD)
	var die_center:=Vector2(center.x,panel.position.y+h*.45)
	var radius:=minf(66.0,minf(w*.24,h*.28))
	var bob:=absf(sin(elapsed*TAU*1.8))*maxf(0.0,1.0-elapsed/SPIN)*8.0
	for i in range(5,0,-1): c.draw_circle(die_center,radius+float(i)*3,Color(.65,.84,.64,.021))
	_die(c,die_center-Vector2(0,bob),radius,roll,elapsed)
	var result_y:=panel.end.y-38
	if elapsed<SPIN:
		_text(c,"Бросок D20…",Vector2(center.x,result_y),17,GOLD)
	else:
		var bonus:=int(event.get("bonus",0))
		var total:=int(event.get("total",roll+bonus))
		var sign_text:="+ %d" % bonus if bonus>=0 else "− %d" % absi(bonus)
		_fitted(c,"%d  %s  =  %d" % [roll,sign_text,total],Vector2(center.x,result_y-6),w-30,25,LIGHT)
		var note:="D20 · бонус карты · итог"
		if roll==20: note="Натуральная 20"
		elif roll==1: note="Натуральная 1"
		_text(c,note,Vector2(center.x,panel.end.y-15),12,GOLD)
