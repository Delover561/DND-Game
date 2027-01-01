extends Node

signal server_created
signal connection_succeeded
signal connection_failed
signal connection_lost
signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal network_error(message: String)
signal players_updated
signal session_started
signal npc_notice(actor: int,target: String)
signal npc_result(target: String,result: Dictionary)
signal chest_result(target: String,result: Dictionary,token: int)
signal world_updated
signal session_music_changed

const PrepMenu = preload("res://ui/game_table/preparation_menu.gd")
const World = preload("res://core/session/world_model.gd")
const Combat = preload("res://core/session/combat_model.gd")
const Hero = preload("res://core/network/lobby_character.gd")

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 7
const MAX_PARTICIPANTS: int = 8

var network_peer: ENetMultiplayerPeer
var is_host: bool = false
var is_connecting: bool = false

var room_name: String = ""
var player_name: String = ""
var master_name: String = ""
var room_max_players: int = 7
var server_port: int = DEFAULT_PORT
var server_address: String = ""

var session_active: bool = false
var world_state: Dictionary = {}
var players: Dictionary = {}
var connection_time: float = 0.0
var disconnect_message: String = ""

const MUSIC_MAX_BYTES := 12 * 1024 * 1024
const MUSIC_CHUNK := 24576
var explore_last: Dictionary = {}
# In fog, walk one cell at a time on the host. This exposes nearby secrets
# only when each authoritative step arrives, instead of at the destination.
var fog_walks: Dictionary = {}
const FOG_STEP_SECONDS := 0.32
var music_info: Dictionary = {}
var music_bytes := PackedByteArray()
var music_revision := 0
var music_started_at := 0
var music_pending: Dictionary = {}
var music_incoming := PackedByteArray()
var music_expected := 0
var music_rx_info: Dictionary = {}
var music_rx_revision := -1


func _ready() -> void:
	get_tree().scene_changed.connect(_install_prep_menu)
	_install_prep_menu.call_deferred()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _install_prep_menu() -> void:
	var scene := get_tree().current_scene
	if scene!=null and scene.scene_file_path=="res://ui/main_menu/main_menu.tscn":
		PrepMenu.install(scene)

func _process(delta: float) -> void:
	_pump_music()
	_pump_fog_walks(delta)
	if is_connecting:
		connection_time += delta
		if connection_time >= 15.0:
			_on_connection_failed()


func host_game(port: int = DEFAULT_PORT, max_players: int = MAX_PLAYERS) -> Error:
	disconnect_game()
	network_peer = ENetMultiplayerPeer.new()
	var error := network_peer.create_server(port, clampi(max_players, 1, MAX_PLAYERS))
	if error != OK:
		network_peer = null
		network_error.emit("Не удалось создать сервер")
		return error

	multiplayer.multiplayer_peer = network_peer
	is_host = true
	server_port = port
	room_max_players = clampi(max_players, 1, MAX_PLAYERS)
	print("Server created on port: ", port)
	server_created.emit()
	return OK


func join_game(address: String, port: int = DEFAULT_PORT, nickname: String = "Авантюрист") -> Error:
	disconnect_game()
	address = address.strip_edges()
	nickname = nickname.strip_edges().left(24)
	if address.is_empty() or nickname.is_empty():
		network_error.emit("Заполните все поля")
		return ERR_INVALID_PARAMETER

	network_peer = ENetMultiplayerPeer.new()
	var error := network_peer.create_client(address, port)
	if error != OK:
		network_peer = null
		network_error.emit("Не удалось подключиться")
		return error

	player_name = nickname
	server_address = address
	server_port = port
	is_host = false
	is_connecting = true
	connection_time = 0.0
	multiplayer.multiplayer_peer = network_peer
	print("Connecting to: ", address, ":", port)
	return OK


func disconnect_game() -> void:
	is_host = false
	is_connecting = false
	connection_time = 0.0
	if network_peer != null:
		network_peer.close()
	multiplayer.multiplayer_peer = null
	network_peer = null
	players.clear()
	session_active = false
	world_state = {}
	explore_last.clear()
	fog_walks.clear()
	music_pending.clear()
	music_bytes.clear()
	music_info.clear()
	music_incoming.clear()
	music_rx_info.clear()
	music_rx_revision = -1
	music_expected = 0
	music_revision = 0
	session_music_changed.emit()
	room_name = ""
	player_name = ""
	master_name = ""
	server_address = ""


func get_local_player_id() -> int:
	if network_peer == null or is_connecting:
		return 0
	return multiplayer.get_unique_id()


func get_player_count() -> int:
	if network_peer == null:
		return 0
	return players.size()


func get_local_addresses() -> Array[String]:
	var addresses: Array[String] = []
	for address in IP.get_local_addresses():
		if address.is_valid_ip_address():
			if ":" not in address and address != "127.0.0.1":
				if address != "0.0.0.0":
					addresses.append(address)
	return addresses


func initialize_host() -> void:
	if not is_host:
		return
	master_name = player_name
	players[1] = {
		"name": master_name,
		"role": "master",
		"ready": true
	}
	synchronize_players()


@rpc("any_peer", "call_remote", "reliable")
func register_player(nickname: String) -> void:
	if not is_host or network_peer == null:
		return

	var peer_id := multiplayer.get_remote_sender_id()
	if peer_id <= 1 or players.has(peer_id):
		return

	if session_active or get_adventurer_count() >= room_max_players:
		network_peer.disconnect_peer(peer_id)
		return

	nickname = nickname.strip_edges().left(24)
	if nickname.is_empty():
		nickname = "Авантюрист"

	players[peer_id] = {
		"name": nickname,
		"role": "player",
		"ready": false,
		"character": {},
		"editing_character": false,
		"character_revision": 0
	}
	synchronize_players()


# Readiness is counted only among registered adventurers, excluding the master.
func get_adventurer_count() -> int:
	var count: int = 0
	for peer_id in players:
		var player: Dictionary = players[peer_id]
		if peer_id != 1 and player.get("role", "") == "player":
			count += 1
	return count


func get_ready_count() -> int:
	var count: int = 0
	for peer_id in players:
		var player: Dictionary = players[peer_id]
		if peer_id != 1 and player.get("role", "") == "player" and player.get("ready", false) and _can_ready(player):
			count += 1
	return count


func can_start_adventure() -> bool:
	var count := get_adventurer_count()
	return not session_active and count > 0 and get_ready_count() == count


func is_local_player_ready() -> bool:
	var local_id := get_local_player_id()
	var player: Dictionary = players.get(local_id, {})
	return bool(player.get("ready", false))


# A client requests its own state; it never edits the shared dictionary directly.
func set_local_ready(value: bool) -> Error:
	if is_host or is_connecting or network_peer == null:
		return ERR_UNAVAILABLE
	if network_peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return ERR_UNAVAILABLE
	var local_id := get_local_player_id()
	if local_id <= 1 or not players.has(local_id):
		return ERR_UNAVAILABLE
	if value and not _can_ready(players[local_id]):
		return ERR_UNAVAILABLE
	return rpc_id(1, "request_player_ready", value)


@rpc("any_peer", "call_remote", "reliable")
func request_player_ready(value: bool) -> void:
	if not is_host or network_peer == null or session_active:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1 or not players.has(sender_id):
		return
	var player: Dictionary = players[sender_id]
	if player.get("role", "") != "player":
		return

	# Never trust a client-supplied peer ID or allow it to change another player.
	player["ready"] = value and _can_ready(player)
	players[sender_id] = player
	synchronize_players()


func synchronize_players() -> void:
	if not is_host or network_peer == null:
		return
	for peer_id in players.keys():
		if peer_id != 1:
			receive_room_data.rpc_id(peer_id, room_name, master_name, room_max_players, players)
	players_updated.emit()


@rpc("authority", "call_remote", "reliable")
func receive_room_data(new_room_name: String, new_master_name: String, max_players: int, new_players: Dictionary) -> void:
	if is_host:
		return
	room_name = new_room_name
	master_name = new_master_name
	room_max_players = max_players
	players = new_players.duplicate(true)

	var was_connecting := is_connecting
	is_connecting = false
	connection_time = 0.0
	players_updated.emit()
	if was_connecting:
		connection_succeeded.emit()


func _on_peer_connected(peer_id: int) -> void:
	print("Player connected: ", peer_id)
	player_connected.emit(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	print("Player disconnected: ", peer_id)
	if is_host:
		music_pending.erase(peer_id)
		players.erase(peer_id)
		synchronize_players()
		if session_active:
			Combat.disconnected(world_state,peer_id)
			world_state.get("npc_sessions",{}).erase(peer_id)
			World.append_log(world_state,"Один из авантюристов отключился.")
			_sync_world()
	player_disconnected.emit(peer_id)


func _on_connected_to_server() -> void:
	print("Connected to server")
	register_player.rpc_id(1, player_name)


func _on_connection_failed() -> void:
	print("Connection failed")
	disconnect_game()
	connection_failed.emit()


func _on_server_disconnected() -> void:
	print("Server disconnected")
	var was_connecting := is_connecting
	disconnect_game()
	if was_connecting:
		connection_failed.emit()
	else:
		connection_lost.emit()

func _can_ready(player: Dictionary) -> bool:
	var character: Variant = player.get("character",{})
	return character is Dictionary and not character.is_empty() and not bool(player.get("editing_character",false))


func local_has_character() -> bool:
	var player: Dictionary = players.get(get_local_player_id(),{})
	return _can_ready(player)


func _client_registered() -> bool:
	return not is_host and not is_connecting and network_peer != null and network_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and get_local_player_id() > 1 and players.has(get_local_player_id())


func select_local_character(profile: Dictionary) -> Error:
	if not _client_registered():
		return ERR_UNAVAILABLE
	var clean := Hero.clean(profile)
	if clean.is_empty():
		return ERR_INVALID_DATA
	return rpc_id(1,"request_character_selection",clean)


func set_local_character_editing(value: bool) -> Error:
	if not _client_registered():
		return ERR_UNAVAILABLE
	return rpc_id(1,"request_character_editing",value)


@rpc("any_peer","call_remote","reliable")
func request_character_selection(profile: Dictionary) -> void:
	if not is_host or network_peer == null or session_active:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 1 or not players.has(sender):
		return
	var player: Dictionary = players[sender]
	if player.get("role","") != "player":
		return
	var clean := Hero.clean(profile)
	if clean.is_empty():
		return
	player["character"] = clean
	player["character_revision"] = int(player.get("character_revision",0)) + 1
	player["editing_character"] = false
	player["ready"] = false
	players[sender] = player
	synchronize_players()


@rpc("any_peer","call_remote","reliable")
func request_character_editing(value: bool) -> void:
	if not is_host or network_peer == null or session_active:
		return
	var sender := multiplayer.get_remote_sender_id()
	if sender <= 1 or not players.has(sender):
		return
	var player: Dictionary = players[sender]
	if player.get("role","") != "player":
		return
	player["editing_character"] = value
	if value:
		player["ready"] = false
	players[sender] = player
	synchronize_players()

# Game table: server owns the state; a client can move only its own hero.
func start_session(use_prepared: bool = false) -> Error:
	if not is_host or network_peer == null or not can_start_adventure():
		return ERR_UNAVAILABLE
	world_state = World.from_players(players)
	if use_prepared and not World.load_map(world_state,World.PREPARED_MAP_FILE,true):
		world_state = {}
		return ERR_CANT_OPEN
	session_active = true
	for peer_id in players:
		if int(peer_id) != 1:
			receive_session.rpc_id(peer_id,World.visible_state(world_state,false,int(peer_id)))
	session_started.emit()
	return OK


@rpc("authority","call_remote","reliable")
func receive_session(snapshot: Dictionary) -> void:
	if is_host or not _client_registered() or session_active:
		return
	world_state = snapshot.duplicate(true)
	session_active = true
	session_started.emit()


func _sync_world() -> void:
	if not is_host or not session_active:
		return
	for peer_id in players:
		if int(peer_id) != 1:
			receive_world.rpc_id(peer_id,World.visible_state(world_state,false,int(peer_id)))
	world_updated.emit()


@rpc("authority","call_remote","reliable")
func receive_world(snapshot: Dictionary) -> void:
	if is_host or not session_active:
		return
	world_state = snapshot.duplicate(true)
	world_updated.emit()


func move_world_entity(id: String, cell: Vector2i) -> Error:
	if Combat.active(world_state) or not session_active or network_peer == null:
		return ERR_UNAVAILABLE
	if is_host:
		fog_walks.erase(id)
		if not World.move(world_state,id,cell,1):
			return ERR_INVALID_PARAMETER
		_sync_world()
		return OK
	if not _client_registered():
		return ERR_UNAVAILABLE
	var e: Dictionary = world_state["entities"].get(id,{})
	if e.is_empty() or int(e["owner"]) != get_local_player_id() or e["hidden"]:
		return ERR_UNAUTHORIZED
	return rpc_id(1,"request_world_move",id,cell)


@rpc("any_peer","call_remote","reliable")
func request_world_move(id: String,cell: Vector2i) -> void:
	if Combat.active(world_state) or not is_host or not session_active:
		return
	var actor := multiplayer.get_remote_sender_id()
	if actor <= 1 or not players.has(actor):
		return
	var e: Dictionary = world_state["entities"].get(id,{})
	if e.is_empty() or not e.get("player",false) or int(e.get("owner",0))!=actor:
		return
	var route := World.player_route(world_state,id,cell)
	if route.is_empty():
		return
	fog_walks.erase(id)
	# If any cell of the route intersects painted fog, step through it rather
	# than reveal the final location before the figure gets there.
	var through_fog := World.fogged(world_state,e["cell"])
	for step in route:
		if World.fogged(world_state,step):
			through_fog = true
			break
	if through_fog:
		fog_walks[id] = {"actor":actor,"route":route,"wait":0.0}
	elif World.move(world_state,id,cell,actor):
		_sync_world()

func _pump_fog_walks(delta: float) -> void:
	if fog_walks.is_empty():
		return
	if not is_host or not session_active or Combat.active(world_state):
		fog_walks.clear()
		return
	var changed := false
	for id in fog_walks.keys():
		var walk: Dictionary = fog_walks[id]
		var actor := int(walk["actor"])
		if not players.has(actor) or not world_state["entities"].has(id):
			fog_walks.erase(id)
			continue
		walk["wait"] = float(walk["wait"])-delta
		if float(walk["wait"])>0.0:
			continue
		var route: Array = walk["route"]
		if route.is_empty():
			fog_walks.erase(id)
			continue
		var next: Vector2i = route.pop_front()
		var current: Vector2i = world_state["entities"][id]["cell"]
		if (next-current).abs().x+(next-current).abs().y!=1 or not World.move(world_state,id,next,actor):
			fog_walks.erase(id)
			continue
		changed = true
		if route.is_empty():
			fog_walks.erase(id)
		else:
			walk["wait"] = FOG_STEP_SECONDS
	if changed:
		_sync_world()


func spawn_world_entity(asset: String,cell: Vector2i) -> String:
	if Combat.active(world_state) or not is_host or not session_active:
		return ""
	var id := World.spawn(world_state,asset,cell)
	if not id.is_empty():
		_sync_world()
	return id


func update_world_entity(id: String,changes: Dictionary) -> bool:
	if Combat.active(world_state) or not is_host or not session_active or not World.update(world_state,id,changes):
		return false
	_sync_world()
	return true


func delete_world_entity(id: String) -> bool:
	if Combat.active(world_state) or not is_host or not session_active or not World.remove(world_state,id):
		return false
	_sync_world()
	return true


func duplicate_world_entity(id: String) -> String:
	if Combat.active(world_state) or not is_host or not session_active:
		return ""
	var new_id := World.duplicate_entity(world_state,id)
	if not new_id.is_empty():
		_sync_world()
	return new_id


func resize_world_map(width: int,height: int) -> bool:
	if Combat.active(world_state) or not is_host or not session_active or not World.resize_map(world_state,width,height):
		return false
	_sync_world()
	return true


func set_world_fog(a: Vector2i,b: Vector2i,dark: bool) -> bool:
	if not is_host or not session_active or Combat.active(world_state):
		return false
	World.fog_area(world_state,a,b,dark)
	_sync_world()
	return true

func save_world_map() -> Error:
	return World.save_map(world_state) if is_host and session_active else ERR_UNAVAILABLE


func load_world_map() -> bool:
	if Combat.active(world_state) or not is_host or not session_active or not World.load_map(world_state):
		return false
	fog_walks.clear()
	_sync_world()
	return true


func send_world_chat(text: String) -> Error:
	if not session_active or network_peer == null or text.strip_edges().is_empty():
		return ERR_UNAVAILABLE
	if is_host:
		World.append_log(world_state,"Мастер: "+text.left(240))
		_sync_world()
		return OK
	return rpc_id(1,"request_world_chat",text.left(240))


@rpc("any_peer","call_remote","reliable")
func request_world_chat(text: String) -> void:
	if not is_host or not session_active:
		return
	var actor := multiplayer.get_remote_sender_id()
	if actor <= 1 or not players.has(actor) or text.strip_edges().is_empty():
		return
	World.append_log(world_state,str(players[actor]["name"])+": "+text.left(240))
	_sync_world()

# Exploration does not grant loot or alter HP. The master resolves interactions.
func explore_command(op: String,target: String = "",sides: int = 20,count: int = 1,modifier: int = 0) -> Error:
	if is_host or not session_active or not _client_registered() or Combat.active(world_state):
		return ERR_UNAVAILABLE
	return rpc_id(1,"request_explore",op,target,sides,count,modifier)


@rpc("any_peer","call_remote","reliable")
func request_explore(op: String,target: String,sides: int,count: int,modifier: int) -> void:
	if not is_host or not session_active or Combat.active(world_state) or target.length()>96:
		return
	var actor := multiplayer.get_remote_sender_id()
	if actor<=1 or not players.has(actor):
		return
	var now := Time.get_ticks_msec()
	if now-int(explore_last.get(actor,-10000))<350:
		return
	var ok := false
	if op=="interact":
		ok = World.interaction(world_state,actor,target)
	elif op=="roll":
		ok = World.roll_exploration(world_state,actor,sides,count,modifier)
	if ok:
		explore_last[actor] = now
		_sync_world()

func edit_npc(target: String,config: Dictionary) -> bool:
	if not is_host or not session_active or Combat.active(world_state):
		return false
	if not World.edit_dialogue(world_state,target,config):
		return false
	_sync_world()
	return true

func request_npc(target: String,op: String,value: String = "") -> Error:
	if not session_active or not _client_registered():
		return ERR_UNAVAILABLE
	return rpc_id(1,"_npc_request",target,op,value)

@rpc("any_peer","call_remote","reliable")
func _npc_request(target: String,op: String,value: String) -> void:
	if not is_host or not session_active or target.length()>96 or value.length()>240:
		return
	var actor := multiplayer.get_remote_sender_id()
	if actor<=1 or not players.has(actor):
		return
	var now := Time.get_ticks_msec()
	if now-int(explore_last.get(actor,-10000))<75 and op!="end":
		_npc_response.rpc_id(actor,target,{"ok":false,"message":"Подождите немного."})
		return
	explore_last[actor] = now
	var result := World.npc_action(world_state,actor,target,op,value)
	if result.get("ok",false):
		_sync_world()
		if op!="end":
			npc_notice.emit(actor,target)
	if op!="end":
		_npc_response.rpc_id(actor,target,result)

func reply_npc(actor: int,target: String,line: String) -> bool:
	if not is_host or not session_active or not players.has(actor):
		return false
	var result := World.npc_reply(world_state,actor,target,line)
	if not result.get("ok",false):
		return false
	_npc_response.rpc_id(actor,target,result)
	world_updated.emit()
	return true

@rpc("authority","call_remote","reliable")
func _npc_response(target: String,result: Dictionary) -> void:
	if not is_host and session_active:
		npc_result.emit(target,result)

func edit_chest(target: String,op: String,args: Dictionary) -> Dictionary:
	if not is_host or not session_active:
		return {"ok":false,"message":"Только мастер может редактировать сундук."}
	var result := World.chest_command(world_state,1,target,op,args)
	if result.get("ok",false):
		_sync_world()
	return result

func request_chest(target: String,op: String,item: String = "",token: int = 0) -> Error:
	if not session_active or not _client_registered() or Combat.active(world_state):
		return ERR_UNAVAILABLE
	return rpc_id(1,"_chest_request",target,op,item,token)

@rpc("any_peer","call_remote","reliable")
func _chest_request(target: String,op: String,item: String,token: int) -> void:
	if not is_host or not session_active:
		return
	var actor := multiplayer.get_remote_sender_id()
	if actor<=1 or not players.has(actor):
		return
	var result := {"ok":false,"message":"Действие недоступно."}
	var now := Time.get_ticks_msec()
	if target.length()<=96 and item.length()<=64 and op in ["open","pick","take"] and now-int(explore_last.get(actor,-10000))>=350:
		explore_last[actor] = now
		result = World.chest_command(world_state,actor,target,op,{"item":item})
		if result.get("ok",false):
			_sync_world()
	_chest_response.rpc_id(actor,target,result,token)

@rpc("authority","call_remote","reliable")
func _chest_response(target: String,result: Dictionary,token: int) -> void:
	if not is_host and session_active:
		chest_result.emit(target,result,token)

func update_quests(op: String,id: String = "",title: String = "",description: String = "") -> bool:
	if not is_host or not session_active or not World.quest_command(world_state,op,id,title,description):
		return false
	_sync_world()
	return true


# Single server-owned command path; a stale card click cannot spend a later turn.
func combat_command(op: String,a: String = "",b: String = "") -> Error:
	if not session_active or network_peer == null:
		return ERR_UNAVAILABLE
	var c: Dictionary = world_state.get("combat",{})
	if is_host:
		if not Combat.command(world_state,1,op,a,b):
			return ERR_INVALID_PARAMETER
		_sync_world()
		return OK
	if not _client_registered():
		return ERR_UNAUTHORIZED
	return rpc_id(1,"request_combat_command",op,a,b,str(c.get("id","")),int(c.get("rev",-1)))

@rpc("any_peer","call_remote","reliable")
func request_combat_command(op: String,a: String,b: String,encounter: String,revision: int) -> void:
	if not is_host or not session_active or a.length()>96 or b.length()>96:
		return
	var actor := multiplayer.get_remote_sender_id()
	if actor <= 1 or not players.has(actor):
		return
	var c: Dictionary = world_state.get("combat",{})
	if encounter != c.get("id","") or revision != c.get("rev",-1):
		return
	if Combat.command(world_state,actor,op,a,b):
		_sync_world()


# Host-only music distribution. Small, throttled reliable chunks avoid placing
# the whole MP3 in every world snapshot. Only the server can send music RPCs.
func set_session_music(title: String,data: PackedByteArray,repeat: bool,level: float) -> bool:
	if not is_host or not session_active or data.is_empty() or data.size()>MUSIC_MAX_BYTES:
		return false
	var stream := AudioStreamMP3.load_from_buffer(data)
	if stream == null or stream.get_length() <= 0.0:
		return false
	music_revision += 1
	music_bytes = data
	music_info = {"title":title.left(80),"repeat":repeat,"level":clampf(level,0.0,1.0),"duration":stream.get_length(),"offset":0.0}
	music_started_at = Time.get_ticks_msec()
	music_pending.clear()
	for peer_id in players:
		if int(peer_id) != 1:
			_music_begin.rpc_id(peer_id,music_revision,music_info,data.size())
			music_pending[peer_id] = 0
	session_music_changed.emit()
	return true

func stop_session_music() -> void:
	if not is_host or not session_active:
		return
	music_revision += 1
	music_info.clear()
	music_bytes.clear()
	music_pending.clear()
	for peer_id in players:
		if int(peer_id) != 1:
			_music_begin.rpc_id(peer_id,music_revision,{},0)
	session_music_changed.emit()

func _pump_music() -> void:
	if not is_host or not session_active or music_pending.is_empty():
		return
	for peer_id in music_pending.keys():
		if not players.has(peer_id):
			music_pending.erase(peer_id)
			continue
		var offset := int(music_pending[peer_id])
		# Two chunks per idle frame, at most 48 KiB per peer.
		for _i in range(2):
			var end := mini(offset+MUSIC_CHUNK,music_bytes.size())
			if end > offset:
				_music_chunk.rpc_id(peer_id,music_revision,offset,music_bytes.slice(offset,end))
				offset = end
			if offset == music_bytes.size():
				var elapsed := float(Time.get_ticks_msec()-music_started_at)/1000.0
				_music_finish.rpc_id(peer_id,music_revision,elapsed)
				music_pending.erase(peer_id)
				break
		if music_pending.has(peer_id):
			music_pending[peer_id] = offset

@rpc("authority","call_remote","reliable")
func _music_begin(revision: int,info: Dictionary,total: int) -> void:
	if is_host or not session_active or total<0 or total>MUSIC_MAX_BYTES:
		return
	music_rx_revision = revision
	music_expected = total
	music_rx_info = info.duplicate()
	music_incoming.clear()
	music_info.clear()
	music_bytes.clear()
	session_music_changed.emit()

@rpc("authority","call_remote","reliable")
func _music_chunk(revision: int,offset: int,chunk: PackedByteArray) -> void:
	if is_host or not session_active or revision!=music_rx_revision or offset!=music_incoming.size():
		return
	if chunk.size()>MUSIC_CHUNK or offset+chunk.size()>music_expected:
		return
	music_incoming.append_array(chunk)

@rpc("authority","call_remote","reliable")
func _music_finish(revision: int,elapsed: float) -> void:
	if is_host or not session_active or revision!=music_rx_revision or music_expected<=0 or music_incoming.size()!=music_expected:
		return
	var stream := AudioStreamMP3.load_from_buffer(music_incoming)
	if stream == null or stream.get_length()<=0.0:
		music_incoming.clear()
		return
	music_bytes = music_incoming
	music_incoming = PackedByteArray()
	music_info = music_rx_info.duplicate()
	music_info["offset"] = maxf(0.0,elapsed)
	music_revision = revision
	session_music_changed.emit()
