extends RefCounted
## Shared Ancient Gold popup and inventory styling.
const GOLD := Color("#e5c181")
const MUTED := Color("#a99472")
const DARK := Color("#171711")
const PANEL := Color("#241f17")
const EDGE := Color("#79613d")
const LIGHT := Color("#b8995b")

static func box(bg: Color,border: Color = EDGE,margin: float = 6.0,radius: int = 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s

static func popup_theme(base: Theme) -> Theme:
	var t: Theme = base.duplicate() if base != null else Theme.new()
	t.default_font_size = 14
	var frame := box(DARK,LIGHT,10,5)
	frame.expand_margin_top = 30
	t.set_stylebox("embedded_border","Window",frame)
	var unfocused: StyleBoxFlat = frame.duplicate()
	unfocused.border_color = EDGE
	t.set_stylebox("embedded_unfocused_border","Window",unfocused)
	t.set_color("title_color","Window",GOLD)
	t.set_constant("title_height","Window",30)
	t.set_stylebox("panel","AcceptDialog",box(DARK,LIGHT,13,5))
	t.set_stylebox("panel","PopupPanel",box(DARK,EDGE,10))
	t.set_stylebox("panel","PanelContainer",box(PANEL,EDGE,8))
	t.set_constant("buttons_separation","AcceptDialog",10)
	for kind in ["Button","OptionButton","LineEdit","CheckBox"]:
		t.set_color("font_color",kind,GOLD)
		t.set_color("font_hover_color",kind,Color("#ffe3a3"))
		t.set_color("font_pressed_color",kind,GOLD)
		t.set_color("font_disabled_color",kind,Color("#817966"))
		t.set_stylebox("normal",kind,box(Color("#2e261b"),EDGE,6))
		t.set_stylebox("hover",kind,box(Color("#3a3020"),LIGHT,6))
		t.set_stylebox("pressed",kind,box(Color("#493820"),GOLD,6))
		t.set_stylebox("disabled",kind,box(Color("#1e1d17"),Color("#494333"),6))
		t.set_stylebox("focus",kind,box(Color(0,0,0,0),GOLD,0))
	t.set_stylebox("panel","TabContainer",box(DARK,EDGE,10))
	t.set_stylebox("tabbar_background","TabContainer",box(DARK,Color("#363021"),0))
	t.set_stylebox("tab_selected","TabContainer",box(Color("#35291c"),LIGHT,10))
	t.set_stylebox("tab_unselected","TabContainer",box(Color("#1f1d17"),EDGE,10))
	t.set_stylebox("tab_hovered","TabContainer",box(PANEL,LIGHT,10))
	t.set_color("font_selected_color","TabContainer",GOLD)
	t.set_color("font_unselected_color","TabContainer",MUTED)
	t.set_color("font_hovered_color","TabContainer",GOLD)
	t.set_stylebox("scroll","VScrollBar",box(Color("#171610"),Color("#4b402d"),2))
	t.set_stylebox("grabber","VScrollBar",box(Color("#645134"),EDGE,3))
	t.set_stylebox("grabber_highlight","VScrollBar",box(Color("#8c7146"),GOLD,3))
	t.set_stylebox("grabber_pressed","VScrollBar",box(Color("#9e7d47"),GOLD,3))
	return t

static func label(parent: Node,value: String,font_size: int = 14,color: Color = GOLD) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size",font_size)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l

static func panel(parent: Node,bg: Color = PANEL,outline: Color = EDGE,margin: float = 8.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel",box(bg,outline,margin))
	parent.add_child(p)
	return p

static func column(parent: Node,gap: int = 5) -> VBoxContainer:
	var c := VBoxContainer.new()
	c.add_theme_constant_override("separation",gap)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	return c

static func row(parent: Node,gap: int = 7) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation",gap)
	parent.add_child(r)
	return r

static func kind_for(title: String,slot: String = "") -> String:
	var name_value := title.to_lower()
	if "зель" in name_value or "эликсир" in name_value: return "potion"
	if "монет" in name_value or "золото" in name_value: return "gold"
	if "свиток" in name_value: return "scroll"
	if slot=="head": return "head"
	if slot=="feet": return "feet"
	if slot=="amulet": return "amulet"
	if slot=="armor": return "armor"
	if "щит" in name_value: return "shield"
	if slot in ["main_hand","off_hand"]: return "weapon"
	if "стрел" in name_value: return "arrow"
	if "рюкзак" in name_value or "сумка" in name_value: return "bag"
	if "отмыч" in name_value: return "key"
	return "misc"

static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

static func present(window: Window,preferred: Vector2i) -> void:
	window.popup_centered(preferred)
	# Wrapped text can briefly report an oversized minimum while width is zero.
	# Refit after the containers have computed their real widths.
	var ref: WeakRef = weakref(window)
	window.get_tree().process_frame.connect(func():
		var popup := ref.get_ref() as Window
		if not is_instance_valid(popup) or not popup.visible:
			return
		popup.size = preferred
		var host: Window = popup.get_parent().get_window()
		if host != null and popup.is_embedded():
			var center := (host.size-popup.size)/2
			popup.position = Vector2i(maxi(0,center.x),maxi(30,center.y))
	,CONNECT_ONE_SHOT)
