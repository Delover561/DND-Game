extends RefCounted
## Non-destructive menu integration, so existing saved main-menu design is not overwritten.
static func install(menu: Node) -> void:
	if menu.find_child("PreparationButton",true,false)!=null:
		return
	var buttons := menu.find_children("*","Button",true,false)
	for child in buttons:
		var sample := child as Button
		var text := sample.text.to_lower()
		if ("создать" in text and ("игр" in text or "комнат" in text)) and sample.get_parent() is VBoxContainer:
			var button := sample.duplicate(0) as Button
			button.name = "PreparationButton"
			button.text = "Подготовка приключения"
			button.disabled = false
			button.pressed.connect(func(): menu.get_tree().change_scene_to_file("res://ui/game_table/preparation.tscn"))
			sample.get_parent().add_child(button)
			sample.get_parent().move_child(button,sample.get_index()+1)
			return
	var fallback := Button.new()
	fallback.name = "PreparationButton"
	fallback.text = "Подготовка приключения"
	fallback.add_theme_color_override("font_color",Color("#e5c181"))
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#30271c")
	style.border_color = Color("#937749")
	style.set_border_width_all(1)
	style.set_corner_radius_all(4)
	fallback.add_theme_stylebox_override("normal",style)
	fallback.pressed.connect(func(): menu.get_tree().change_scene_to_file("res://ui/game_table/preparation.tscn"))
	menu.add_child(fallback)
	fallback.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	fallback.offset_left = -258
	fallback.offset_right = -16
	fallback.offset_top = -76
	fallback.offset_bottom = -32
