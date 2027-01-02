extends Button
## Square item slot used by both the chest and character sheet.
const GoldUI = preload("res://ui/components/inventory_skin.gd")
const GOLD_INK := Color("#dcb770")
var item: Dictionary = {}
var empty_kind := ""
var kind := "misc"

func setup(data: Dictionary = {},placeholder: String = "",cell_size: int = 66) -> void:
	item = data.duplicate(true)
	empty_kind = placeholder
	kind = str(item.get("kind",placeholder))
	custom_minimum_size = Vector2(cell_size,cell_size)
	size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	focus_mode = Control.FOCUS_ALL if not item.is_empty() else Control.FOCUS_NONE
	toggle_mode = true
	disabled = item.is_empty()
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if not item.is_empty() else Control.CURSOR_ARROW
	tooltip_text = "%s × %d"%[item.get("name","Предмет"),item.get("qty",1)] if not item.is_empty() else "Свободная ячейка"
	if not item.is_empty() and not str(item.get("source","")).is_empty():
		tooltip_text += "\n"+str(item["source"])
	add_theme_stylebox_override("normal",GoldUI.box(Color("#2c271d"),GoldUI.EDGE,0,3))
	add_theme_stylebox_override("hover",GoldUI.box(Color("#403323"),GoldUI.LIGHT,0,3))
	add_theme_stylebox_override("pressed",GoldUI.box(Color("#4b3923"),GoldUI.GOLD,0,3))
	add_theme_stylebox_override("disabled",GoldUI.box(Color("#1c1b15"),Color("#55462e"),0,3))
	add_theme_stylebox_override("focus",GoldUI.box(Color(0,0,0,0),GoldUI.GOLD,0,3))
	queue_redraw()

func _draw() -> void:
	var c := size*0.5
	if item.is_empty() and empty_kind.is_empty():
		# recessed empty slot, a tiny guide mark instead of filler text
		draw_line(c-Vector2(4,0),c+Vector2(4,0),Color("#3d3426"),1)
		draw_line(c-Vector2(0,4),c+Vector2(0,4),Color("#3d3426"),1)
		return
	if item.is_empty():
		var ink := Color("#6a5a3c")
		match empty_kind:
			"head":
				draw_arc(c+Vector2(0,-2),13,PI,TAU,24,ink,1.5,true)
				draw_polyline(PackedVector2Array([c+Vector2(-13,-2),c+Vector2(-13,10),c+Vector2(-5,10),c+Vector2(-5,3),c+Vector2(5,3),c+Vector2(5,10),c+Vector2(13,10),c+Vector2(13,-2)]),ink,1.5,true)
			"armor":
				draw_polyline(PackedVector2Array([c+Vector2(-7,-12),c+Vector2(-16,-7),c+Vector2(-10,1),c+Vector2(-7,-2),c+Vector2(-7,13),c+Vector2(7,13),c+Vector2(7,-2),c+Vector2(10,1),c+Vector2(16,-7),c+Vector2(7,-12),c+Vector2(0,-8),c+Vector2(-7,-12)]),ink,1.5,true)
			"weapon":
				draw_polyline(PackedVector2Array([c+Vector2(-9,6),c+Vector2(8,-13),c+Vector2(14,-15),c+Vector2(12,-8),c+Vector2(-4,11)]),ink,1.5,true)
				draw_line(c+Vector2(-14,4),c+Vector2(2,17),ink,1.5,true)
				draw_line(c+Vector2(-7,11),c+Vector2(-12,17),ink,2,true)
			"shield":
				draw_polyline(PackedVector2Array([c+Vector2(-13,-11),c+Vector2(0,-15),c+Vector2(13,-11),c+Vector2(10,5),c+Vector2(0,15),c+Vector2(-10,5),c+Vector2(-13,-11)]),ink,1.5,true)
			"feet":
				for x in [-8,6]:
					draw_polyline(PackedVector2Array([c+Vector2(x-5,-12),c+Vector2(x+4,-12),c+Vector2(x+4,4),c+Vector2(x+10,7),c+Vector2(x+10,12),c+Vector2(x-5,12),c+Vector2(x-5,-12)]),ink,1.3,true)
			"amulet":
				draw_arc(c+Vector2(0,-5),12,0,TAU,32,ink,1.5,true)
				draw_polyline(PackedVector2Array([c+Vector2(0,6),c+Vector2(6,12),c+Vector2(0,18),c+Vector2(-6,12),c+Vector2(0,6)]),ink,1.5,true)
		return
	c.y -= 3
	match kind:
		"gold":
			for p in [Vector2(-9,6),Vector2(7,6),Vector2(0,-6)]:
				draw_circle(c+p,10,Color("#8e632b"))
				draw_circle(c+p,8,GOLD_INK)
				draw_arc(c+p,6,0,TAU,32,Color("#674921"),1.4,true)
		"potion":
			draw_rect(Rect2(c+Vector2(-6,-19),Vector2(12,9)),Color("#c5a071"))
			draw_circle(c+Vector2(0,5),14,Color("#662f39"))
			draw_circle(c+Vector2(0,5),12,Color("#b75063"))
			draw_arc(c+Vector2(0,5),14,0,TAU,32,GOLD_INK,1.5,true)
			draw_rect(Rect2(c+Vector2(-4,-10),Vector2(8,7)),Color("#a96c57"))
			draw_circle(c+Vector2(-5,1),2,Color("#f2c7bd"))
		"weapon":
			draw_colored_polygon(PackedVector2Array([c+Vector2(-9,5),c+Vector2(9,-17),c+Vector2(15,-18),c+Vector2(14,-11),c+Vector2(-4,10)]),Color("#c6d0d0"))
			draw_line(c+Vector2(-15,2),c+Vector2(0,16),GOLD_INK,3,true)
			draw_line(c+Vector2(-10,10),c+Vector2(-18,18),Color("#a4784b"),5,true)
		"armor":
			draw_colored_polygon(PackedVector2Array([c+Vector2(-15,-12),c+Vector2(0,-17),c+Vector2(15,-12),c+Vector2(12,8),c+Vector2(0,18),c+Vector2(-12,8)]),Color("#65747a"))
			draw_polyline(PackedVector2Array([c+Vector2(-15,-12),c+Vector2(0,-17),c+Vector2(15,-12),c+Vector2(12,8),c+Vector2(0,18),c+Vector2(-12,8),c+Vector2(-15,-12)]),GOLD_INK,2,true)
			draw_line(c+Vector2(0,-11),c+Vector2(0,10),GOLD_INK,2,true)
		"scroll":
			draw_rect(Rect2(c+Vector2(-10,-16),Vector2(20,32)),Color("#d3b480"))
			draw_rect(Rect2(c+Vector2(-13,-18),Vector2(26,5)),Color("#947345"))
			draw_rect(Rect2(c+Vector2(-13,13),Vector2(26,5)),Color("#947345"))
			for y in [-7,0,7]:
				draw_line(c+Vector2(-6,y),c+Vector2(6,y),Color("#805a37"),1.4,true)
		"shield":
			var poly := PackedVector2Array([c+Vector2(-16,-13),c+Vector2(0,-18),c+Vector2(16,-13),c+Vector2(12,9),c+Vector2(0,19),c+Vector2(-12,9)])
			draw_colored_polygon(poly,Color("#6b4737"))
			poly.append(poly[0])
			draw_polyline(poly,GOLD_INK,2.4,true)
			draw_circle(c,5,GOLD_INK)
		"head":
			draw_circle(c+Vector2(0,-3),15,Color("#88949a"))
			draw_rect(Rect2(c+Vector2(-14,-4),Vector2(28,15)),Color("#566168"))
			draw_rect(Rect2(c+Vector2(-12,1),Vector2(24,5)),Color("#201d19"))
			draw_line(c+Vector2(0,-17),c+Vector2(0,12),GOLD_INK,2,true)
		"feet":
			for x in [-9,7]:
				draw_rect(Rect2(c+Vector2(x-5,-14),Vector2(10,25)),Color("#8d6340"))
				draw_rect(Rect2(c+Vector2(x-5,6),Vector2(17,9)),Color("#a77d49"))
				draw_line(c+Vector2(x-4,-8),c+Vector2(x+4,-8),GOLD_INK,2)
		"amulet":
			draw_arc(c+Vector2(0,-7),15,0,TAU,32,GOLD_INK,2,true)
			draw_colored_polygon(PackedVector2Array([c+Vector2(0,4),c+Vector2(8,12),c+Vector2(0,21),c+Vector2(-8,12)]),Color("#8c6ba7"))
			draw_arc(c+Vector2(0,12),8,0,TAU,32,GOLD_INK,1.3,true)
		"bag":
			draw_rect(Rect2(c+Vector2(-13,-12),Vector2(26,30)),Color("#896344"))
			draw_rect(Rect2(c+Vector2(-13,-12),Vector2(26,13)),Color("#ae8456"))
			draw_arc(c+Vector2(0,-12),6,PI,TAU,20,GOLD_INK,2,true)
			draw_rect(Rect2(c+Vector2(-3,0),Vector2(6,7)),GOLD_INK)
		"arrow":
			for x in [-7,6]:
				draw_line(c+Vector2(x-7,17),c+Vector2(x+6,-16),Color("#a9804c"),3,true)
				draw_colored_polygon(PackedVector2Array([c+Vector2(x+6,-18),c+Vector2(x-2,-10),c+Vector2(x+9,-8)]),Color("#bbc5c7"))
		"key":
			draw_arc(c+Vector2(-8,-8),8,0,TAU,32,GOLD_INK,3,true)
			draw_line(c+Vector2(-2,-2),c+Vector2(14,14),GOLD_INK,3,true)
			draw_line(c+Vector2(8,9),c+Vector2(15,2),GOLD_INK,3,true)
		_ :
			draw_colored_polygon(PackedVector2Array([c+Vector2(0,-16),c+Vector2(13,0),c+Vector2(0,16),c+Vector2(-13,0)]),Color("#8b789d"))
			draw_polyline(PackedVector2Array([c+Vector2(0,-16),c+Vector2(13,0),c+Vector2(0,16),c+Vector2(-13,0),c+Vector2(0,-16)]),GOLD_INK,2,true)
	if str(item.get("source","")).begins_with("Добыча"):
		draw_circle(Vector2(7,7),2.7,GoldUI.GOLD)
	var n := int(item.get("qty",1))
	if n>1:
		var font := get_theme_default_font()
		var caption := str(n)
		var w := font.get_string_size(caption,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x
		draw_style_box(GoldUI.box(Color("#15140f"),GoldUI.EDGE,0,2),Rect2(size.x-w-10,size.y-19,w+8,17))
		draw_string(font,Vector2(size.x-w-6,size.y-6),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,12,GoldUI.GOLD)

var drag_payload: Dictionary={}
var drop_cell: Dictionary={}
var accepts_drop: Callable
var handle_drop: Callable

func drag_setup(payload: Dictionary,target: Dictionary,accept: Callable,drop: Callable) -> void:
	drag_payload=payload.duplicate()
	drop_cell=target.duplicate()
	accepts_drop=accept
	handle_drop=drop
	if not target.is_empty() and item.is_empty():
		# Empty cells are drop targets, but still look like recessed empty slots.
		disabled=false
		focus_mode=Control.FOCUS_NONE
		toggle_mode=false
		add_theme_stylebox_override("normal",GoldUI.box(Color("#1c1b15"),Color("#55462e"),0,3))
		add_theme_stylebox_override("pressed",GoldUI.box(Color("#28251a"),GoldUI.EDGE,0,3))

func _get_drag_data(_position: Vector2) -> Variant:
	if drag_payload.is_empty() or item.is_empty(): return null
	var ghost:=PanelContainer.new()
	ghost.mouse_filter=Control.MOUSE_FILTER_IGNORE
	ghost.add_theme_stylebox_override("panel",GoldUI.box(Color("#392d20"),GoldUI.GOLD,7))
	var label:=GoldUI.label(ghost,str(item.get("name","Предмет")),14)
	label.mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_drag_preview(ghost)
	return drag_payload.duplicate()

func _can_drop_data(_position: Vector2,data: Variant) -> bool:
	return not drop_cell.is_empty() and accepts_drop.is_valid() and bool(accepts_drop.call(data,drop_cell))

func _drop_data(_position: Vector2,data: Variant) -> void:
	if _can_drop_data(_position,data) and handle_drop.is_valid(): handle_drop.call(data,drop_cell)
