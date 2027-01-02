extends RefCounted
## Deterministic, discrete 24-fps visual frames. Rendering never changes game rules.
const FPS := 24.0
const COLORS := {
	"fire":Color("#ff742b"),"frost":Color("#84e9ff"),"chill":Color("#ae91e9"),
	"shock":Color("#e9eaff"),"acid":Color("#a8e850"),"missiles":Color("#b69dff"),
	"sickness":Color("#76b24c"),"false_life":Color("#85e5ac"),"orb":Color("#e8a4ff"),
	"burning":Color("#ffae39"),"thunder":Color("#a8dcf3"),"scorch":Color("#ff6944"),
	"blind":Color("#c797e9"),"fireball":Color("#ff852e")
}

static func _alpha(c: Color,a: float) -> Color:
	return Color(c.r,c.g,c.b,clampf(a,0.0,1.0))

static func _glow(canvas: CanvasItem,p: Vector2,r: float,c: Color,a: float) -> void:
	for i in range(5,0,-1):
		canvas.draw_circle(p,r*(0.6+i*.32),_alpha(c,a*.065),true,-1,true)
	canvas.draw_circle(p,r*.66,_alpha(c,a*.82),true,-1,true)
	canvas.draw_circle(p,r*.30,_alpha(Color.WHITE,a*.85),true,-1,true)

static func _crystal(canvas: CanvasItem,p: Vector2,r: float,angle: float,c: Color,a: float) -> void:
	var axis:=Vector2.from_angle(angle)
	var side:=axis.orthogonal()
	canvas.draw_colored_polygon(PackedVector2Array([p+axis*r,p+side*r*.28,p-axis*r*.65,p-side*r*.28]),_alpha(c,a))
	canvas.draw_line(p-axis*r*.60,p+axis*r*.84,_alpha(Color.WHITE,a*.7),1.2,true)

static func _ring(canvas: CanvasItem,p: Vector2,r: float,c: Color,a: float,phase: float=0.0) -> void:
	canvas.draw_arc(p,r,0,TAU,48,_alpha(c,a),2,true)
	canvas.draw_arc(p,r*.84,phase,phase+PI*1.6,40,_alpha(c,a*.55),1,true)
	for j in range(8):
		var direction:=Vector2.from_angle(phase+j*TAU/8)
		canvas.draw_line(p+direction*r*.72,p+direction*r*.94,_alpha(c,a),1.4,true)

static func _bolt(canvas: CanvasItem,a: Vector2,b: Vector2,c: Color,frame: int,strength: float) -> void:
	var points:=PackedVector2Array([a])
	var norm:=(b-a).normalized().orthogonal()
	for k in range(1,9):
		var frac:=k/9.0
		points.append(a.lerp(b,frac)+norm*sin(k*7.9+frame*2.7)*11*strength)
	points.append(b)
	canvas.draw_polyline(points,_alpha(c,.25),8*strength,true)
	canvas.draw_polyline(points,_alpha(c,.95),2.6*strength,true)
	canvas.draw_polyline(points,Color(1,1,1,.8),1,true)

static func draw(canvas: CanvasItem,id: String,source: Vector2,target: Vector2,extent: float,time: float,hit: bool) -> void:
	if not COLORS.has(id) or time<0 or time>=1.35: return
	var frame:=floori(time*FPS)
	var t:=frame/FPS
	var c: Color=COLORS[id]
	var direction:=(target-source).normalized()
	if direction==Vector2.ZERO: direction=Vector2.RIGHT
	var side:=direction.orthogonal()
	var scale:=clampf(extent/160.0,.65,1.6)
	var aim:=target if hit or id=="false_life" else target+side*extent*.38
	var travel:=clampf((t-.12)/.40,0,1)
	var impact:=clampf((t-.54)/.73,0,1)
	var alpha:=1.0-impact
	# Anticipation sigil under the staff or casting hand.
	if t<.24:
		var charge:=clampf(t/.24,0,1)
		_ring(canvas,source,scale*(9+14*charge),c,.7,frame*.19)
		_glow(canvas,source,(4+6*charge)*scale,c,.7)
	if id=="false_life":
		_ring(canvas,target,scale*(26+20*sin(t*PI)),c,alpha*.8,frame*.13)
		for j in range(10):
			var angle:=j*TAU/10+frame*.16
			var p:=target+Vector2(cos(angle)*33,sin(angle)*20-t*24)*scale
			_crystal(canvas,p,5*scale,angle,c,alpha)
		return
	if t>=.12 and t<.54:
		var p:=source.lerp(aim,travel)
		match id:
			"fire","fireball":
				var r: float=(13.0 if id=="fireball" else 7.0)*scale
				for j in range(7):
					var q:=p-direction*j*r*.68+side*sin(j*2.4+frame*.8)*r*.58
					_glow(canvas,q,r*(1-j*.10),c,.85-j*.08)
			"frost":
				for j in range(6):
					var q:=p-direction*j*8*scale+side*sin(j*3.1+frame)*6*scale
					_crystal(canvas,q,(8-j*.7)*scale,direction.angle(),c,.95-j*.10)
				_glow(canvas,p,5*scale,c,.9)
			"shock":
				_bolt(canvas,source,p,c,frame,scale)
			"chill":
				for j in range(5):
					var q:=p-direction*j*7*scale+side*sin(j+frame*.55)*8*scale
					_glow(canvas,q,6*scale,c,.6)
				canvas.draw_arc(p,13*scale,frame*.25,frame*.25+PI*1.5,20,c,2,true)
			"acid","sickness":
				for j in range(8):
					var q:=p-direction*j*6*scale+side*sin(j*4+frame*.5)*9*scale
					_glow(canvas,q,(4+sin(j*3.0)*2)*scale,c,.65)
			"missiles":
				for j in range(3):
					var curve:=sin(travel*PI)*(j-1)*25*scale
					var q:=p+side*curve
					for k in range(5): _glow(canvas,q-direction*k*7*scale,4*scale,c,.8-k*.12)
			"scorch":
				for j in range(3):
					var offset:=side*(j-1)*9*scale
					canvas.draw_line(source+offset*.3,p+offset,c,5*scale,true)
					canvas.draw_line(source+offset*.3,p+offset,Color("#fff2bd"),1.5*scale,true)
			"orb":
				_glow(canvas,p,11*scale,c,.9)
				for j in range(5):
					var a:=frame*.32+j*TAU/5
					_crystal(canvas,p+Vector2.from_angle(a)*13*scale,5*scale,a,Color.from_hsv(j/5.0,.65,1),.85)
			"burning":
				for j in range(9):
					var ray:=direction.rotated((j-4)*.085)
					var q:=source+ray*(p-source).length()
					_glow(canvas,q,6*scale,c,.75)
			"thunder":
				for j in range(3):
					canvas.draw_arc(p-direction*j*17*scale,(14+j*6)*scale,direction.angle()-1.0,direction.angle()+1.0,20,_alpha(c,.85-j*.2),3,true)
			"blind":
				_ring(canvas,p,14*scale,c,.8,frame*.23)
				_glow(canvas,p,6*scale,c,.8)
	if t<.54: return
	# Even misses have a harmless dissipating trail, but no impact on the victim.
	if not hit:
		_glow(canvas,aim,(6+impact*8)*scale,c,alpha*.45)
		return
	var radius: float=(16.0+impact*(48 if id=="fireball" else 30))*scale
	match id:
		"frost":
			for j in range(9):
				var angle:=j*TAU/9
				var q:=target+Vector2.from_angle(angle)*radius*.6
				_crystal(canvas,q,(12-impact*6)*scale,angle,c,alpha)
			_ring(canvas,target,radius,c,alpha*.6)
		"shock":
			for j in range(6):
				_bolt(canvas,target,target+Vector2.from_angle(j*TAU/6+frame*.11)*radius,c,frame,scale*alpha)
		"blind":
			_ring(canvas,target,radius*.7,c,alpha,frame*.15)
			canvas.draw_circle(target,12*scale,_alpha(Color("#211328"),alpha*.8))
			canvas.draw_arc(target,13*scale,0,TAU,32,_alpha(c,alpha),2,true)
			canvas.draw_line(target+Vector2(-16,-11)*scale,target+Vector2(16,11)*scale,_alpha(c,alpha),3,true)
		"thunder":
			for j in range(3):
				_ring(canvas,target,maxf(3,radius-j*9*scale),c,alpha*(.8-j*.18))
		"acid","sickness":
			for j in range(12):
				var q:=target+Vector2.from_angle(j*2.4+frame*.05)*radius*.65+Vector2(0,-impact*15)
				_glow(canvas,q,(5+sin(j*3)*2)*scale,c,alpha*.7)
		"chill":
			_ring(canvas,target,radius*.7,c,alpha,frame*.18)
			for j in range(5):
				_crystal(canvas,target+Vector2.from_angle(j*TAU/5-frame*.12)*radius*.5,8*scale,j*TAU/5,c,alpha)
		_:
			_ring(canvas,target,radius,c,alpha*.7)
			for j in range(14 if id=="fireball" else 9):
				var q:=target+Vector2.from_angle(j*2.4)*radius*(.5+.4*sin(j*2.1))
				var col:=Color.from_hsv(j/9.0,.65,1) if id=="orb" else c
				_glow(canvas,q,(7-impact*4)*scale,col,alpha)
