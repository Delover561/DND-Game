extends Control
## Offline visual gallery, not connected to a session.
const Frame=preload("res://ui/components/creature_frame_motion.gd")
const FX=preload("res://ui/combat/spell_frames.gd")
const Magic=preload("res://core/characters/spellcasting.gd")
var mage:=Frame.new()
var goblin:=Frame.new()
var spell:="fire"
var elapsed:=0.0
var walking:=false
var background: Texture2D

func _ready()->void:
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(mage)
	add_child(goblin)
	mage.hide()
	goblin.hide()
	mage.build("mage")
	goblin.build("goblin")
	background=load("res://assets/world/combat/forest_arena.png")
	var panel:=PanelContainer.new()
	panel.position=Vector2(24,18)
	add_child(panel)
	var style:=StyleBoxFlat.new()
	style.bg_color=Color("#211c14")
	style.border_color=Color("#c1a06b")
	style.set_border_width_all(1)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel",style)
	var row:=HBoxContainer.new()
	panel.add_child(row)
	var title:=Label.new()
	title.text="Заклинания • предпросмотр"
	title.add_theme_color_override("font_color",Color("#e5c181"))
	row.add_child(title)
	var choices:=OptionButton.new()
	row.add_child(choices)
	for id in Magic.SPELLS:
		choices.add_item(Magic.SPELLS[id]["name"])
		choices.set_item_metadata(choices.item_count-1,id)
	choices.item_selected.connect(func(index:int):
		spell=str(choices.get_item_metadata(index))
		walking=false
		elapsed=0.0
	)
	var replay:=Button.new()
	replay.text="Повторить"
	row.add_child(replay)
	replay.pressed.connect(func(): walking=false; elapsed=0.0)
	var walk_button:=Button.new()
	walk_button.text="Ходьба"
	row.add_child(walk_button)
	walk_button.pressed.connect(func(): walking=true; elapsed=0.0)

func _process(delta:float)->void:
	elapsed+=delta
	queue_redraw()

func _draw()->void:
	if background!=null: draw_texture_rect(background,Rect2(Vector2.ZERO,size),false)
	var a:=Vector2(size.x*.30,size.y*.68)
	var b:=Vector2(size.x*.72,size.y*.68)
	var extent:=minf(size.y*.50,size.x*.28)
	if walking:
		a.x=lerpf(size.x*.18,size.x*.55,pingpong(elapsed*.35,1))
		mage.paint(self,a,extent,fmod(elapsed*.35,2)>1,Color.WHITE,"walk",elapsed,0)
		return
	if mage.valid and goblin.valid:
		var pose: String="cast_"+spell if elapsed<.88 else "idle"
		mage.paint(self,a,extent,false,Color.WHITE,pose,elapsed/.88 if elapsed<.88 else elapsed,0)
		goblin.paint(self,b,extent*.88,true,Color.WHITE,"hit" if elapsed>=.54 and elapsed<.82 and spell!="false_life" else "idle",clampf((elapsed-.54)/.28,0,1),0)
		var target:=a-Vector2(0,extent*.45) if spell=="false_life" else b-Vector2(0,extent*.4)
		FX.draw(self,spell,a-Vector2(0,extent*.69),target,extent,elapsed,true)
