extends Control
## A visual hand of original fantasy playing cards, clipped by the game viewport.
signal card_requested(card_id: String,target_id: String)
const GOLD := Color("#e5c181")
const BLUE := Color("#88c9dd")

class ActionCard extends Button:
	var data: Dictionary = {}
	var allowed := false
	var reason := ""
	var target_id := ""
	var base_x := 0.0
	var base_y := 0.0
	var lift_x := 0.0
	var base_angle := 0.0
	var illustration: Texture2D
	var lift_y := 0.0
	var raised := false
	var accent := Color("#e5c181")
	
	func _ready() -> void:
		text = ""
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if allowed else Control.CURSOR_ARROW
		focus_mode = Control.FOCUS_NONE
		for state in ["normal","hover","pressed","disabled","focus"]:
			add_theme_stylebox_override(state,StyleBoxEmpty.new())
		resized.connect(queue_redraw)
		tooltip_text = str(data["name"])+" — "+_description()+"\n"+reason

	func _raise(value: bool) -> void:
		raised = value
		z_index = 50 if value else 0
		queue_redraw()

	func _process(delta: float) -> void:
		var goal := Vector2(lift_x,lift_y) if raised else Vector2(base_x,base_y)
		var angle := 0.0 if raised else base_angle
		var weight := 1.0-exp(-19.0*delta)
		position=position.lerp(goal,weight)
		rotation=lerp_angle(rotation,angle,weight)
		if position.distance_to(goal)<0.6: position=goal
		if absf(rotation-angle)<0.003: rotation=angle
		queue_redraw()

	func contains_point(point: Vector2,resting: bool=false) -> bool:
		var origin := Vector2(base_x,base_y) if resting else position
		var angle := base_angle if resting else rotation
		var local := (point-origin-pivot_offset).rotated(-angle)+pivot_offset
		return Rect2(Vector2.ZERO,size).has_point(local)

	func _description() -> String:
		if data.has("description"): return data["description"]
		var amount := int(data["amount"])
		match str(data["kind"]):
			"guard": return "+2 КД до начала следующего хода."
			"self_heal": return "Восстанавливает %s ХП себе." % str(data.get("formula",amount))
			"heal": return "Восстанавливает %s ХП союзнику." % str(data.get("formula",amount))
			"force": return "Урон %s без проверки попадания." % str(data.get("formula",amount))
			_: return "При попадании: %s урона. D20 %+d против КД." % [str(data.get("formula",amount)),data["hit"]]

	func _wrapped(value: String,sz: int,width: float) -> Array[String]:
		var output: Array[String] = []
		var font := ThemeDB.fallback_font
		var current := ""
		for word in value.split(" "):
			var next := word if current.is_empty() else current+" "+word
			if not current.is_empty() and font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x > width:
				output.append(current)
				current=word
			else: current=next
		if not current.is_empty(): output.append(current)
		return output

	func _center(value: String,y: float,sz: int,color: Color) -> void:
		var font := ThemeDB.fallback_font
		draw_string(font,Vector2(5,y),value,HORIZONTAL_ALIGNMENT_CENTER,size.x-10,sz,color)

	func _ornament(p: Vector2,flip_x: float,flip_y: float,col: Color) -> void:
		var a := p+Vector2(13*flip_x,0)
		var b := p+Vector2(0,13*flip_y)
		draw_line(p,a,col,1.3,true)
		draw_line(p,b,col,1.3,true)
		var d := p+Vector2(5*flip_x,5*flip_y)
		draw_circle(d,1.6,col)

	func _glyph(center: Vector2,color: Color) -> void:
		draw_circle(center,23,Color(0.10,0.085,0.066,0.94))
		draw_arc(center,24,0,TAU,48,Color(color.r,color.g,color.b,0.75),1.2,true)
		draw_arc(center,19,0,TAU,48,Color(color.r,color.g,color.b,0.23),1,true)
		var kind: String = data["kind"]
		if kind == "guard":
			var points := PackedVector2Array([center+Vector2(-10,-12),center+Vector2(10,-12),center+Vector2(9,4),center+Vector2(0,14),center+Vector2(-9,4),center+Vector2(-10,-12)])
			draw_polyline(points,color,2.4,true)
			draw_line(center+Vector2(0,-10),center+Vector2(0,10),color,2,true)
		elif kind in ["heal","self_heal"]:
			draw_line(center-Vector2(0,10),center+Vector2(0,10),color,5,true)
			draw_line(center-Vector2(10,0),center+Vector2(10,0),color,5,true)
		elif kind == "force" or str(data["id"]) in ["fire","light","smite","missiles"]:
			for i in range(8):
				var angle := float(i)*TAU/8.0
				draw_line(center+Vector2.from_angle(angle)*5,center+Vector2.from_angle(angle)*15,color,2.2,true)
			draw_circle(center,5,color)
		else:
			draw_line(center+Vector2(-9,9),center+Vector2(10,-12),color,3.8,true)
			draw_line(center+Vector2(-13,0),center+Vector2(1,13),color,2.6,true)
			draw_line(center+Vector2(-10,10),center+Vector2(-14,14),color,2.7,true)

	func _draw() -> void:
		if data.is_empty() or size.x<20: return
		var border := accent if allowed else Color("#96846a")
		var bright := accent if allowed else Color("#b5a68e")
		var style := StyleBoxFlat.new()
		style.bg_color=Color("#241d17") if allowed else Color("#25231d")
		style.border_color=border
		style.set_border_width_all(3 if raised else 2)
		style.set_corner_radius_all(10)
		style.shadow_color=Color(0,0,0,0.75)
		style.shadow_size=9 if raised else 5
		style.shadow_offset=Vector2(0,3)
		draw_style_box(style,Rect2(Vector2(1,1),size-Vector2(2,2)))
		# Metallic double-line frame and dark enamel title panel.
		draw_rect(Rect2(Vector2(6,6),size-Vector2(12,12)),Color(border.r,border.g,border.b,0.36),false,1)
		draw_rect(Rect2(Vector2(10,10),size-Vector2(20,20)),Color(border.r,border.g,border.b,0.23),false,1)
		_ornament(Vector2(11,11),1,1,border)
		_ornament(Vector2(size.x-11,11),-1,1,border)
		_ornament(Vector2(11,size.y-11),1,-1,border)
		_ornament(Vector2(size.x-11,size.y-11),-1,-1,border)
		_center("БОНУСНОЕ" if data["slot"]=="bonus" else "ОСНОВНОЕ",23,10,bright)
		var title_lines := _wrapped(str(data["name"]),15,size.x-19)
		var y := 42.0
		for line in title_lines:
			_center(line,y,15,Color("#f5e1b5"))
			y+=16
		var art_rect:=Rect2(12,66,size.x-24,80)
		draw_rect(art_rect.grow(2),Color("#100e0b"))
		if illustration!=null:
			draw_texture_rect(illustration,art_rect,false,Color.WHITE if allowed else Color(0.63,0.61,0.57,0.9))
		else:
			draw_rect(art_rect,Color("#342a20"))
			_glyph(art_rect.get_center(),bright)
		draw_rect(art_rect.grow(1),Color(border.r,border.g,border.b,0.65),false,1.5)
		var amount:=int(data["amount"])
		var value := "+%d КД" % amount if data["kind"]=="guard" else ("+%d ХП" % amount if data["kind"] in ["heal","self_heal"] else "%d УРОНА" % amount)
		if data.has("formula") or data.has("spell"):
			value=str(data.get("formula","ЭФФЕКТ"))
		draw_rect(Rect2(12,126,size.x-24,20),Color(0.06,0.05,0.04,0.91))
		_center(value,141,12,bright)
		var desc_y := 163.0
		var desc_font := 11 if size.x<144 else 12
		var desc := _wrapped(_description(),desc_font,size.x-18)
		if desc.size()>4: desc_font=10; desc=_wrapped(_description(),desc_font,size.x-16)
		for line in desc:
			_center(line,desc_y,desc_font,Color("#ebd8b7"))
			desc_y+=12
		if data.has("spell"):
			_center("Заговор · бесплатно" if data["tier"]==0 else "Ячейка · круг %d"%data["tier"],217,11,bright)
		elif data["once"]:
			_center("МП %d · 1/бой" % int(data["mana_cost"]) if int(data.get("mana_cost",0))>0 else "1 раз за бой",217,11,bright)
		var text_color := Color("#b9d1a2") if allowed else Color("#b7a38b")
		draw_line(Vector2(19,224),Vector2(size.x-19,224),Color(border.r,border.g,border.b,0.37),1,true)
		_center(reason,237,11,text_color)

var cards: Array[ActionCard] = []
const CARD_HEIGHT := 248.0
const VISIBLE_HEIGHT := 112.0
var hovered: ActionCard
var artwork: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = false
	resized.connect(_layout_cards)
	var path := "res://assets/world/combat/ability_art.png"
	if ResourceLoader.exists(path): artwork=load(path)

func _art_for(data: Dictionary) -> Texture2D:
	if artwork==null: return null
	var kind: String=data["kind"]
	var id: String=data["id"]
	var index:=0
	if kind=="guard": index=1
	elif kind in ["heal","self_heal"]: index=2
	elif kind=="force": index=3
	elif data.has("spell"): index=4 if data["kind"] not in ["temp_hp","blind"] else 7
	elif id in ["bow","mark"]: index=5
	elif id in ["strike","offhand"]: index=6
	elif id in ["light","smite"]: index=7
	var cell:=Vector2(artwork.get_width()/4.0,artwork.get_height()/2.0)
	var origin:=Vector2(index%4,index/4)*cell
	var region:=AtlasTexture.new()
	region.atlas=artwork
	# A landscape inset cropped from each original square illustration.
	region.region=Rect2(origin+Vector2(3,cell.y*0.20),Vector2(cell.x-6,cell.y*0.60))
	region.filter_clip=true
	return region

func add_card(data: Dictionary,allowed: bool,reason: String,target_id: String) -> void:
	var card := ActionCard.new()
	card.data = data.duplicate(true)
	card.allowed = allowed
	card.reason = reason
	card.target_id = target_id
	card.accent = Color("#a6cde7") if data.has("spell") else (BLUE if data["slot"]=="bonus" else GOLD)
	card.illustration=_art_for(data)
	add_child(card)
	card.pressed.connect(func():
		if card.allowed: card_requested.emit(str(card.data["id"]),card.target_id))
	cards.append(card)
	_layout_cards()

func _layout_cards() -> void:
	if cards.is_empty() or size.x<=1 or size.y<=1: return
	var n:=cards.size()
	var available:=maxf(260.0,size.x-386.0)
	var width:=minf(158.0,maxf(118.0,available*0.42))
	var max_angle:=deg_to_rad(minf(23.0,6.0*float(n-1)))
	var outer_shift:=CARD_HEIGHT*sin(max_angle)
	var step:=minf(width*0.72,maxf(15.0,(available-width-2.0*outer_shift)/maxf(1.0,float(n-1))))
	var total:=width+float(n-1)*step
	var start:=(size.x-total)*0.5
	for i in range(n):
		var card:=cards[i]
		var offset:=float(i)-float(n-1)*0.5
		var norm:=offset/maxf(1.0,float(n-1)*0.5)
		card.size=Vector2(width,CARD_HEIGHT)
		card.pivot_offset=Vector2(width*0.5,CARD_HEIGHT)
		card.base_x=start+float(i)*step
		card.base_angle=norm*max_angle
		card.base_y=size.y-VISIBLE_HEIGHT+pow(absf(norm),1.5)*minf(24,7.0*float(n-1))
		card.lift_y=size.y-CARD_HEIGHT+3.0
		card.lift_x=clampf(card.base_x+sin(card.base_angle)*CARD_HEIGHT*0.50,0.0,size.x-width)
		card.position=Vector2(card.lift_x,card.lift_y) if card.raised else Vector2(card.base_x,card.base_y)
		card.rotation=0.0 if card.raised else card.base_angle

func _hover_at(point: Vector2) -> void:
	# Sticky rest/raised geometry keeps the card stable as it rotates and rises.
	if is_instance_valid(hovered) and (hovered.contains_point(point) or hovered.contains_point(point,true)):
		return
	if is_instance_valid(hovered):
		hovered._raise(false)
		for j in range(cards.size()): move_child(cards[j],j)
	hovered=null
	for i in range(cards.size()-1,-1,-1):
		var card:=cards[i]
		if card.contains_point(point) or card.contains_point(point,true):
			hovered=card
			card._raise(true)
			# Control input priority follows tree order, not z_index alone.
			move_child(card,get_child_count()-1)
			break

func _process(_delta: float) -> void:
	if not is_visible_in_tree() or cards.is_empty(): return
	_hover_at(get_local_mouse_position())
