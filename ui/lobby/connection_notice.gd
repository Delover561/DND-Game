extends RefCounted
## The existing join/create scenes are not replaced; display detailed errors there.
const UI=preload("res://ui/components/inventory_skin.gd")
static func show_notice(tree: SceneTree,message: String) -> void:
	var scene:=tree.current_scene
	if scene==null or scene.scene_file_path not in ["res://ui/lobby/join_room.tscn","res://ui/lobby/create_room.tscn"]: return
	var old:=scene.get_node_or_null("ConnectionNotice")
	if is_instance_valid(old): old.queue_free()
	var dialog:=AcceptDialog.new()
	dialog.name="ConnectionNotice"
	dialog.title="Подключение"
	dialog.theme=UI.popup_theme(scene.theme if scene is Control else null)
	dialog.dialog_text=message
	dialog.get_label().autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	dialog.get_label().custom_minimum_size.x=420
	dialog.ok_button_text="Понятно"
	scene.add_child(dialog)
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	UI.present(dialog,Vector2i(530,200))
