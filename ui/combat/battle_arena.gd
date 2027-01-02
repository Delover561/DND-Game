extends Control
## Visual-only 2.5D battle stage. Never changes combat state or rolls dice.
signal target_selected(id: String)
signal action_impact
signal action_finished
const SpellFrames = preload("res://ui/combat/spell_frames.gd")
const DamageDice = preload("res://core/session/dice_rules.gd")
const Dice = preload("res://ui/combat/d20_roll_visual.gd")
const Motion = preload("res://ui/components/creature_motion.gd")
const RigPool = preload("res://ui/components/creature_rig_pool.gd")
var rig_pool = RigPool.new()
const World = preload("res://core/session/world_model.gd")
const Combat = preload("res://core/session/combat_model.gd")
const GOLD := Color("#e5c181")
const GREEN := Color("#94c185")
const RED := Color("#dc8477")
var board: Control
var snapshot: Dictionary = {}
var target := ""
var hovered := ""
var bounds: Dictionary = {}
var positions: Dictionary = {}
var order: Array[String] = []
var clock := 0.0
var action: Dictionary = {}
var action_time := 2.0
const ACTION_LENGTH := 1.35
const IMPACT := 0.54
var hp_delta := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	resized.connect(queue_redraw)
	mouse_exited.connect(func(): hovered = ""; queue_redraw())

func configure(map_board: Control,world: Dictionary,selected: String) -> void:
	board = map_board
	snapshot = world
	var combat_entities := {}
	for id in world.get("combat",{}).get("fighters",{}):
		if world.get("entities",{}).has(id): combat_entities[id]=world["entities"][id]
	rig_pool.sync(self,combat_entities)
	target = selected
	queue_redraw()

func play_action(event: Dictionary,delta: int) -> void:
	action = event.duplicate(true)
	hp_delta = delta
	action_time = -Dice.DURATION if Dice.has_roll(action) else 0.0
	queue_redraw()

func is_playing() -> bool:
	return not action.is_empty() and action_time<ACTION_LENGTH

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	clock = fmod(clock+delta,100.0)
	var before := action_time
	action_time += delta
	if not action.is_empty():
		if before<IMPACT and action_time>=IMPACT: action_impact.emit()
		if before<ACTION_LENGTH and action_time>=ACTION_LENGTH: action_finished.emit()
	queue_redraw()

func _formation(side: String,ids: Array[String]) -> void:
	var count := ids.size()
	if count == 0: return
	var columns := mini(count,2) if count <= 4 else ceili(float(count)/3.0)
	var rows := ceili(float(count)/float(columns))
	var zone_width := size.x*0.43
	var span := minf(zone_width*0.83, float(columns-1)*minf(size.x*0.14,155.0))
	var center := size.x*(0.255 if side == "party" else 0.745)
	var base := minf(size.y*0.71,zone_width/float(columns)*0.94)
	if rows > 1: base = minf(base,size.y*(0.53 if rows == 2 else 0.39))
	var top := size.y*(0.77 if rows == 1 else 0.49)
	var bottom := size.y*0.91
	for i in range(count):
		var row := i/columns
		var col := i%columns
		var row_count := mini(columns,count-row*columns)
		var x := center + (float(col)-float(row_count-1)/2.0)*(span/maxf(1.0,float(columns-1)))
		var y := (top+bottom)*0.5 if rows == 1 else lerpf(top,bottom,float(row)/float(rows-1))
		# Offset neighboring ranks so back-row heads remain visible.
		if rows > 1 and columns > 1: x += (0.5 if row%2==1 else -0.5)*minf(size.x*0.025,25.0)
		var id := ids[i]
		var e: Dictionary = snapshot["entities"][id]
		var footprint := World.footprint(e)
		var scale_factor := clampf(1.0+0.22*float(maxi(footprint.x,footprint.y)-1),0.8,1.66)
		if e["asset"] == "goblin": scale_factor *= 0.77
		var depth := lerpf(0.82,1.04,clampf(y/maxf(1.0,size.y),0.0,1.0))
		var extent := clampf(base*scale_factor*depth,30.0,minf(size.y*0.78,zone_width*0.80))
		if count > 10: extent = minf(extent,zone_width/float(columns)*1.12)
		# Keep tall figures wholly visible.
		y = minf(size.y-15,maxf(y,extent+20.0))
		positions[id] = {"feet":Vector2(x,y),"extent":extent,"side":side}
		order.append(id)

func _layout() -> void:
	positions.clear()
	order.clear()
	if snapshot.is_empty(): return
	var c: Dictionary = snapshot.get("combat",{})
	var party: Array[String] = []
	var enemy: Array[String] = []
	for id in c.get("fighters",{}):
		var f: Dictionary = c["fighters"][id]
		if f["status"] not in ["active","defeated"] or not snapshot["entities"].has(id): continue
		if f["side"] == "party": party.append(id)
		else: enemy.append(id)
	_formation("party",party)
	_formation("enemy",enemy)
	order.sort_custom(func(a,b): return positions[a]["feet"].y < positions[b]["feet"].y)

func _ellipse(point: Vector2,rx: float,ry: float,color: Color,outline: bool = false,width: float = 1.0) -> void:
	draw_set_transform(point,0,Vector2(1.0,ry/maxf(rx,1.0)))
	if outline: draw_arc(Vector2.ZERO,rx,0.0,TAU,48,color,width,true)
	else: draw_circle(Vector2.ZERO,rx,color)
	draw_set_transform(Vector2.ZERO)

func _caption(value: String,center: Vector2,font_size: int,color: Color) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	var point := center-Vector2(w*0.5,0)
	draw_string_outline(font,point,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,4,Color(0.08,0.07,0.05,0.94))
	draw_string(font,point,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,color)

func _is_ranged() -> bool:
	if SpellFrames.COLORS.has(action.get("spell","")): return true
	var kind: String=action.get("kind","")
	var card: String=action.get("card","")
	if kind in ["force","heal","self_heal"]: return true
	if card in ["fire","light","bow","mark","missiles"]: return true
	var e: Dictionary=snapshot.get("entities",{}).get(action.get("actor",""),{})
	return kind=="attack" and e.get("asset")=="boss_dragon"

func _travel_progress(t: float) -> float:
	if t<0.14: return 0.0
	if t<0.43: return smoothstep(0.14,0.43,t)
	if t<0.68: return 1.0
	if t<1.17: return 1.0-smoothstep(0.68,1.17,t)
	return 0.0

func _animated_feet(id: String) -> Vector2:
	var feet: Vector2=positions[id]["feet"]
	if action_time<0.0 or action_time>=ACTION_LENGTH or not positions.has(action.get("target")): return feet
	if id==action.get("target") and action.get("hit",false) and action.get("kind") in ["attack","force"] and id!=action.get("actor") and action_time>=IMPACT and action_time<=0.82:
		var source: Vector2=positions.get(action.get("actor"),{}).get("feet",feet)
		var recoil:=sin(clampf((action_time-IMPACT)/(0.82-IMPACT),0,1)*PI)
		return feet+(feet-source).normalized()*float(positions[id]["extent"])*0.065*recoil
	if id!=action.get("actor") or id==action.get("target") or action.get("kind")!="attack" or _is_ranged(): return feet
	var other: Vector2=positions[action["target"]]["feet"]
	var aim:=other-feet
	var near_distance: float=(float(positions[id]["extent"])+float(positions[action["target"]]["extent"]))*0.29
	var travel:=minf(aim.length()*0.76,maxf(0,aim.length()-near_distance))
	return feet+aim.normalized()*travel*_travel_progress(action_time)

func _pose(id: String,defeated: bool) -> Array:
	var t:=action_time
	if t>=0.0 and t<ACTION_LENGTH:
		if defeated and rig_pool.has(id) and id==action.get("target") and action.get("hit",false) and t>=0.76:
			return ["dead",clampf((t-0.76)/0.38,0,1)]
		if id==action.get("target") and id!=action.get("actor") and action.get("hit",false) and action.get("kind") in ["attack","force"] and t>=IMPACT and t<0.82:
			return ["hit",(t-IMPACT)/(0.82-IMPACT)]
		if id==action.get("actor"):
			if SpellFrames.COLORS.has(action.get("spell","")): return ["cast_"+str(action["spell"]),clampf(t/0.88,0,1)]
			if action.get("kind")=="guard": return ["guard",clampf(t/0.8,0,1)]
			if _is_ranged(): return ["cast",clampf(t/0.88,0,1)]
			if action.get("kind")=="attack":
				if rig_pool.has(id) and t>=0.33 and t<0.72: return ["attack",(t-0.33)/0.39]
				if t<0.14: return ["windup",t/0.14]
				if t<0.43 or (t>=0.68 and t<1.17): return ["walk",t*1.4]
				if t<0.68: return ["attack",(t-0.43)/0.25]
	if not defeated and rig_pool.has(id) and snapshot.get("combat",{}).get("fighters",{}).get(id,{}).get("guard",false):
		return ["guard",1.0]
	return ["dead" if defeated else "idle",Motion.clock()]

func _draw() -> void:
	if snapshot.is_empty() or not is_instance_valid(board): return
	_layout()
	bounds.clear()
	var c: Dictionary = snapshot["combat"]
	var turn := Combat.current(snapshot)
	for id in order:
		var location: Dictionary = positions[id]
		var extent: float = location["extent"]
		var feet := _animated_feet(id)
		var e: Dictionary = snapshot["entities"][id]
		var profile: Array = board.ground_profile(e["asset"])
		var shadow: Vector2 = profile[1]
		var rx := maxf(extent*shadow.x,extent*0.17)
		var ry := maxf(extent*shadow.y*0.73,extent*0.055)
		# Layered soft shadow, anchored to painted ground.
		for layer in range(7,0,-1):
			var factor := 1.0+float(layer)*0.105
			_ellipse(feet,rx*factor,ry*factor,Color(0.06,0.05,0.035,0.045))
		_ellipse(feet,rx*0.86,ry*0.68,Color(0.04,0.035,0.02,0.28))
		if id == turn or id == target or id == hovered:
			var color := GOLD if id == turn else (RED if location["side"] == "enemy" else GREEN)
			if id == target: color = Color("#a7e1ff")
			_ellipse(feet,rx*1.35,ry*1.55,Color(color.r,color.g,color.b,0.14))
			_ellipse(feet,rx*1.35,ry*1.55,color,true,2.4)
	for id in order:
		var loc: Dictionary = positions[id]
		var e: Dictionary = snapshot["entities"][id]
		var f: Dictionary = c["fighters"][id]
		var extent: float = loc["extent"]
		var feet := _animated_feet(id)
		var anchor: Vector2 = board.ground_profile(e["asset"])[0]
		var flipped: bool = loc["side"] == "enemy"
		if flipped: anchor.x = 1.0-anchor.x
		var rect := Rect2(feet-anchor*extent,Vector2.ONE*extent)
		var sprite: Texture2D = board.image_for(e["asset"])
		var defeated: bool = f["status"] == "defeated"
		# The server has settled damage already, but the victim stays standing until impact.
		if id==action.get("target") and action_time<IMPACT: defeated=false
		var recent_hit: bool=id==action.get("target") and action_time<0.82
		var tint := Color(0.57,0.56,0.54,0.45) if defeated and not recent_hit else Color.WHITE
		if id == action.get("target") and action.get("hit",false) and action_time > IMPACT and action_time < 0.74:
			tint = Color("#ffb59c") if action.get("kind") in ["attack","force"] else Color("#bcf3b1")
		if sprite != null:
			var pose:=_pose(id,defeated)
			if rig_pool.has(id):
				bounds[id]=rig_pool.paint(id,self,feet,extent,flipped,tint,pose[0],pose[1],Motion.phase_for(str(id)))
			else:
				bounds[id]=Motion.draw(self,sprite,feet,extent,board.ground_profile(e["asset"])[0],flipped,tint,e["asset"],pose[0],pose[1],Motion.phase_for(str(id)))
		else:
			draw_circle(feet-Vector2(0,extent*0.35),extent*0.22,tint)
			bounds[id]=rect
	# All persistent names, health and status live in the side rosters.
	# Floating damage/healing numbers remain part of the attack animation.
	_draw_action()

func _draw_action() -> void:
	if action_time<0.0:
		var acting: Dictionary=snapshot.get("entities",{}).get(action.get("actor",""),{})
		Dice.draw(self,size,action,action_time+Dice.DURATION,str(acting.get("name","Атака")))
		return
	if action_time >= ACTION_LENGTH or not positions.has(action.get("target")): return
	var target_point: Vector2 = _animated_feet(action["target"])-Vector2(0,positions[action["target"]]["extent"]*0.45)
	var progress := clampf((action_time-0.17)/(IMPACT-0.17),0.0,1.0)
	var kind: String = action.get("kind","")
	if SpellFrames.COLORS.has(action.get("spell","")) and positions.has(action.get("actor")):
		var source := _animated_feet(action["actor"])-Vector2(0,positions[action["actor"]]["extent"]*.69)
		SpellFrames.draw(self,action["spell"],source,target_point,float(positions[action["actor"]]["extent"]),action_time,bool(action.get("hit",false)))
	elif _is_ranged() and kind in ["attack","force","heal","self_heal"] and positions.has(action.get("actor")) and progress > 0 and progress < 1:
		var source := _animated_feet(action["actor"])-Vector2(0,positions[action["actor"]]["extent"]*0.5)
		var orb := source.lerp(target_point,progress)
		var col:=Color("#a4eea0") if kind in ["heal","self_heal"] else (Color("#ffa361") if action.get("card","")=="fire" or snapshot["entities"][action["actor"]]["asset"]=="boss_dragon" else Color("#a3d8ff"))
		for i in range(5,0,-1): draw_circle(orb,3.0+float(i)*3.0,Color(col.r,col.g,col.b,0.075))
		draw_circle(orb,5,col)
	if action_time > IMPACT and action_time < 0.84 and kind == "attack" and not _is_ranged() and action.get("hit",false):
		var fade := 1.0-clampf((action_time-IMPACT)/0.30,0.0,1.0)
		draw_arc(target_point,positions[action["target"]]["extent"]*0.25,-1.2,1.3,30,Color(1.0,0.82,0.55,fade),5.0,true)
	if action_time > IMPACT:
		var label := "Промах!" if not action.get("hit",false) else ("Попадание!" if kind in ["attack","force"] else "")
		if int(action.get("roll",0))==20 and action.get("hit",false): label="Попадание! · 20"
		var damage := "+%d" % hp_delta if hp_delta>0 else str(hp_delta) if hp_delta<0 else ""
		var lift := (action_time-IMPACT)*37.0
		if not label.is_empty():
			var point:=target_point-Vector2(0,lift+35)
			point.x=clampf(point.x, minf(size.x*.5,105.0),maxf(size.x*.5,size.x-105.0))
			_caption(label,point,20,Color("#a8e7a0") if action.get("hit",false) else Color("#e9b9a2"))
		if not damage.is_empty(): _caption(damage,target_point-Vector2(0,lift+10),24,GREEN if hp_delta>0 else Color("#ffd2ad"))
		var groups: Array=action.get("damage_rolls",[])
		if not groups.is_empty():
			var detail:=DamageDice.describe(groups)
			if detail.length()>80: detail="Бросок костей: %d"%int(action.get("rolled_amount",0))
			_caption(detail,Vector2(size.x*.5,maxf(20,size.y-22)),14,GOLD)

func _hit(point: Vector2) -> String:
	# Prefer visible frontmost sprite, then the ground contact point.
	for i in range(order.size()-1,-1,-1):
		var id := order[i]
		if snapshot["combat"]["fighters"][id]["status"] == "active" and bounds.get(id,Rect2()).has_point(point):
			return id
	return ""

func _gui_input(event: InputEvent) -> void:
	if is_playing():
		if event is InputEventMouseButton: accept_event()
		return
	if event is InputEventMouseMotion:
		hovered = _hit(event.position)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not hovered.is_empty() else Control.CURSOR_ARROW
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		target_selected.emit(_hit(event.position))
		accept_event()
