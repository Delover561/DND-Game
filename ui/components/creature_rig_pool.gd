extends RefCounted
## One per canvas. Frame animators are visual-only and follow the authoritative world IDs.
const Rig = preload("res://ui/components/creature_frame_motion.gd")
var rigs: Dictionary = {}

func sync(owner: Node, entities: Dictionary) -> void:
	for id in rigs.keys():
		if not entities.has(id) or entities[id].get("asset") != rigs[id].asset:
			rigs[id].queue_free()
			rigs.erase(id)
	for id in entities:
		var asset: String = entities[id].get("asset", "")
		if asset not in Rig.ASSETS or rigs.has(id): continue
		var rig := Rig.new()
		rig.name = "VisualFrames_%s" % str(id).validate_node_name()
		owner.add_child(rig)
		rig.hide()
		rig.build(asset)
		rigs[id] = rig

func has(id: String) -> bool:
	return rigs.has(id) and is_instance_valid(rigs[id]) and rigs[id].valid

func paint(id: String, canvas: CanvasItem, feet: Vector2, extent: float, flipped: bool, tint: Color, mode: String, time: float, phase: float) -> Rect2:
	return rigs[id].paint(canvas,feet,extent,flipped,tint,mode,time,phase)
