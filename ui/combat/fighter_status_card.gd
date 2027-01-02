extends Control
## Ornate original antique-gold combat dossier, with inset jewel-toned meters.
signal chosen(id: String)
const Magic = preload("res://core/characters/spellcasting.gd")
const GOLD := Color("#dcbf83")
const LIGHT := Color("#f3e5c4")
const MUTED := Color("#ac9a7c")
var entity_id := ""
var title := ""
var level := 0
var hp := 0
var max_hp := 0
var mana := Vector2i.ZERO
var wizard := false
var effects: Array=[]
var temp_hp := 0
var ac := 0
var initiative := 0
var state_text := ""
var portrait: Texture2D
var team_color := Color("#9fc68a")
var is_current := false
var is_target := false
var active := false
var hovered := false

func _ready() -> void:
	custom_minimum_size=Vector2(164,138 if not effects.is_empty() or temp_hp>0 else 112)
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND if active else Control.CURSOR_ARROW
	mouse_entered.connect(func(): hovered=true; queue_redraw())
	mouse_exited.connect(func(): hovered=false; queue_redraw())
	resized.connect(queue_redraw)

func _fitted(value: String,font_size: int,width: float) -> String:
	var font := ThemeDB.fallback_font
	if font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x <= width: return value
	var clipped := value
	while clipped.length()>1 and font.get_string_size(clipped+"…",HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>width:
		clipped=clipped.left(clipped.length()-1)
	return clipped+"…"

func _text(value: String,point: Vector2,font_size: int,color: Color,width: float=-1,align: HorizontalAlignment=HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := ThemeDB.fallback_font
	var text := _fitted(value,font_size,width) if width>0 else value
	draw_string_outline(font,point,text,align,width,font_size,3,Color(0.06,0.045,0.025,0.9))
	draw_string(font,point,text,align,width,font_size,color)

func _frame(rect: Rect2,fill: Color,border: Color,radius: int=5,line: int=1) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color=fill
	style.border_color=border
	style.set_corner_radius_all(radius)
	style.set_border_width_all(line)
	draw_style_box(style,rect)

func _diamond(center: Vector2,r: float,color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([center+Vector2(0,-r),center+Vector2(r,0),center+Vector2(0,r),center+Vector2(-r,0)]),color)

func _corner(point: Vector2,sx: float,sy: float,color: Color) -> void:
	var a:=point+Vector2(11*sx,0)
	var b:=point+Vector2(0,11*sy)
	draw_line(point,a,color,1.4,true)
	draw_line(point,b,color,1.4,true)
	draw_arc(point+Vector2(5*sx,5*sy),3.0,0,TAU,16,Color(color.r,color.g,color.b,0.6),1,true)
	_diamond(point+Vector2(1*sx,1*sy),2,color)

func _meter(y: float,caption: String,value: int,maximum: int,deep: Color,light: Color) -> void:
	var rect:=Rect2(Vector2(10,y),Vector2(size.x-20,18))
	_frame(rect,Color("#100e0d"),Color("#7e6745"),3,1)
	var inner:=rect.grow(-3)
	draw_rect(inner,Color("#2b251e"))
	if maximum>0:
		var ratio:=clampf(float(value)/float(maximum),0,1)
		var fill:=Rect2(inner.position,Vector2(inner.size.x*ratio,inner.size.y))
		if fill.size.x>0:
			draw_rect(fill,deep)
			draw_rect(Rect2(fill.position,Vector2(fill.size.x,fill.size.y*0.46)),light)
			draw_line(fill.position,fill.position+Vector2(fill.size.x,0),Color(1,1,1,0.24),1,true)
	for x in [0.25,0.5,0.75]:
		var px:=inner.position.x+inner.size.x*float(x)
		draw_line(Vector2(px,inner.position.y),Vector2(px,inner.end.y),Color(0.05,0.04,0.03,0.25),1)
	_diamond(Vector2(rect.position.x+2,rect.get_center().y),3,GOLD)
	_diamond(Vector2(rect.end.x-2,rect.get_center().y),3,GOLD)
	_text(caption,Vector2(rect.position.x+7,y+13),11,LIGHT,39)
	_text("%d / %d" % [value,maximum] if maximum>0 else "—",Vector2(rect.position.x+49,y+13),11,LIGHT,rect.size.x-56,HORIZONTAL_ALIGNMENT_RIGHT)

func _draw() -> void:
	if size.x<50: return
	var edge:=GOLD if is_current else (Color("#9dd9eb") if is_target else Color("#8d7048"))
	if hovered and active: edge=Color("#f4d8a1")
	var back:=Color("#35291d") if is_current else Color("#241f1a")
	if hovered and active: back=Color("#3e3022")
	_frame(Rect2(3,3,size.x-3,size.y-3),Color(0.04,0.035,0.025,0.58),Color(0,0,0,0),6)
	_frame(Rect2(1,1,size.x-3,size.y-3),back,edge,5,2)
	draw_rect(Rect2(5,5,size.x-11,size.y-11),Color(edge.r,edge.g,edge.b,0.29),false,1)
	for corner in [[Vector2(8,8),1,1],[Vector2(size.x-8,8),-1,1],[Vector2(8,size.y-8),1,-1],[Vector2(size.x-8,size.y-8),-1,-1]]:
		_corner(corner[0],corner[1],corner[2],edge)
	# Charcoal enamel nameplate, portrait medallion and level stamp.
	_frame(Rect2(9,8,size.x-18,33),Color("#151814"),Color("#665238"),3)
	_frame(Rect2(11,10,31,29),Color("#30271d"),edge,3)
	if portrait!=null:
		draw_texture_rect(portrait,Rect2(12,10,29,29),false,Color.WHITE if active else Color(0.58,0.58,0.58,0.7))
	var level_width:=34.0 if level>0 else 0.0
	_text(title,Vector2(46,23),13,Color("#f4deb2") if is_current else LIGHT,size.x-57-level_width)
	if level>0:
		_text("Ур.%d" % level,Vector2(size.x-44,22),10,GOLD,32,HORIZONTAL_ALIGNMENT_RIGHT)
	_text(state_text,Vector2(46,36),10,team_color if active else MUTED,size.x-58)
	_meter(44,"ХП",hp,max_hp,Color("#813a38"),Color("#d57665"))
	_meter(65,"ЯЧ" if wizard else "МП",mana.x,mana.y,Color("#33568a"),Color("#81b7e5"))
	var dx:=size.x*0.5
	_diamond(Vector2(dx,96),3.5,edge)
	_text("КД %d" % ac,Vector2(12,100),12,GOLD,dx-23,HORIZONTAL_ALIGNMENT_CENTER)
	_text("ИН %d" % initiative,Vector2(dx+10,100),12,LIGHT,dx-22,HORIZONTAL_ALIGNMENT_CENTER)
	var pos:=Vector2(17,121)
	for key in effects:
		if not Magic.CONDITIONS.has(key): continue
		var d: Dictionary=Magic.CONDITIONS[key]
		var color:=Color(d["color"])
		_frame(Rect2(pos-Vector2(10,11),Vector2(20,21)),Color("#181611"),color,4)
		_text(d["icon"],pos+Vector2(-7,5),14,color)
		pos.x+=23
	if temp_hp>0: _text("+%d ХП"%temp_hp,pos+Vector2(-8,5),11,Color("#90c5df"))
	if is_current:
		_diamond(Vector2(size.x-9,8),4.0,Color("#ffe2a1"))

func _gui_input(event: InputEvent) -> void:
	if active and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		accept_event()
		chosen.emit(entity_id)
