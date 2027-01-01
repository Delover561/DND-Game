extends Control
## Standalone animation workshop. Run this scene with F6; no game state is changed.
const Rig = preload("res://ui/components/creature_frame_motion.gd")
var rigs: Array = []
var elapsed := 0.0
var mode := "idle"
var selected := ""
var mode_buttons: Dictionary = {}
const GOLD := Color("#e5c181")

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	for asset in Rig.ASSETS:
		var rig := Rig.new()
		add_child(rig)
		rig.hide()
		rig.build(asset)
		rigs.append(rig)
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override("separation",8)
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	bar.offset_top = -76
	bar.offset_bottom = -18
	for pair in [["idle","Ожидание"],["walk","Ходьба"],["attack","Атака"],["guard","Блок"],["hit","Урон"],["cast","Магия"],["dead","Падение"]]:
		var button := Button.new()
		button.text=pair[1]
		button.custom_minimum_size=Vector2(100,42)
		button.add_theme_color_override("font_color",GOLD)
		button.pressed.connect(_switch.bind(pair[0]))
		bar.add_child(button)
		mode_buttons[pair[0]]=button
	_switch("idle")

func _switch(next: String) -> void:
	mode=next
	elapsed=0.0
	for key in mode_buttons:
		mode_buttons[key].modulate=Color.WHITE if key==mode else Color(0.82,0.82,0.82)
	queue_redraw()

func _process(delta: float) -> void:
	elapsed+=delta
	queue_redraw()

func _center_text(value: String,point: Vector2,font_size: int) -> void:
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x
	draw_string(font,point-Vector2(width/2.0,0),value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,GOLD)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#181710"))
	_center_text("МАСТЕРСКАЯ АНИМАЦИЙ",Vector2(size.x/2.0,42),25)
	var names := ["Воин","Гоблин","Волк"]
	var extent := minf(size.x/3.5,size.y*.67)
	for i in range(rigs.size()):
		var rig = rigs[i]
		var feet := Vector2(size.x*(i+.5)/3.0,size.y-135.0)
		draw_set_transform(feet,0.0,Vector2(1.0,0.18))
		draw_circle(Vector2.ZERO,extent*.25,Color(0,0,0,.40))
		draw_set_transform(Vector2.ZERO)
		if rig.valid:
			var clip_time := elapsed
			if mode not in ["idle","walk"]:
				var length: float = rig.clip_length(mode)
				clip_time = clampf(fposmod(elapsed,length+1.1)/length,0,1)
			rig.paint(self,feet,extent,false,Color.WHITE,mode,clip_time,float(i))
		else:
			_center_text("Нет атласа",feet-Vector2(0,100),16)
		_center_text(names[i],feet+Vector2(0,28),20)
