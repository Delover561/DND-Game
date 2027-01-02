extends RefCounted
## Relink an existing hero to the new ENet peer without reconstructing the hero.
const Combat = preload("res://core/session/combat_model.gd")
const World = preload("res://core/session/world_model.gd")

static func remap(world: Dictionary,roster: Dictionary,old_peer: int,new_peer: int) -> bool:
	var old_id:=Combat.hero_id(old_peer)
	var new_id:=Combat.hero_id(new_peer)
	var entities: Dictionary=world.get("entities",{})
	if not roster.has(old_peer) or not entities.has(old_id) or (old_peer!=new_peer and (entities.has(new_id) or roster.has(new_peer))): return false
	var e: Dictionary=entities[old_id]
	if not e.get("player",false) or int(e.get("owner",0))!=old_peer: return false
	if old_peer!=new_peer:
		entities.erase(old_id)
		entities[new_id]=e
		roster[new_peer]=roster[old_peer]
		roster.erase(old_peer)
		e["owner"]=new_peer
		for item in entities.values():
			if item.has("chest"):
				var attempts: Dictionary=item["chest"].get("attempted",{})
				if attempts.has(old_peer):
					attempts[new_peer]=attempts[old_peer]
					attempts.erase(old_peer)
		var c: Dictionary=world.get("combat",{})
		var fighters: Dictionary=c.get("fighters",{})
		if fighters.has(old_id):
			fighters[new_id]=fighters[old_id]
			fighters.erase(old_id)
		var order: Array=c.get("order",[])
		for i in range(order.size()):
			if order[i]==old_id: order[i]=new_id
		for key in ["initiator","anchor"]:
			if c.get(key)==old_id: c[key]=new_id
		for f in fighters.values():
			for effect in f.get("effects",{}).values():
				if effect.get("source")==old_id: effect["source"]=new_id
		var last: Dictionary=c.get("last_action",{})
		for key in ["actor","target"]:
			if last.get(key)==old_id: last[key]=new_id
		if world.get("last_roll",{}).get("actor")==old_peer: world["last_roll"]["actor"]=new_peer
	e.erase("offline")
	e.erase("route")
	e.erase("route_start")
	World.append_log(world,"%s вернулся в приключение."%e["name"])
	if Combat.active(world):
		world["combat"]["rev"]+=1
		world["combat"]["message"]="%s вернулся в бой."%e["name"]
	return true
