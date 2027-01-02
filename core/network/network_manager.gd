extends Node

signal server_created
signal connection_succeeded
signal connection_failed
signal reconnect_status(message: String, can_retry: bool)
signal reconnected
signal connection_lost
signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal network_error(message: String)
signal network_metrics_changed
signal players_updated
signal session_started
signal npc_notice(actor: int,target: String)
signal npc_result(target: String,result: Dictionary)
signal chest_result(target: String,result: Dictionary,token: int)
signal rest_result(ok: bool,message: String)
signal inventory_result(ok: bool,message: String)
signal level_up_result(ok: bool,message: String)
signal magic_choice_result(ok: bool,message: String)
signal world_updated
signal session_music_changed

const Protocol = preload("res://core/network/connection_protocol.gd")
const Metrics = preload("res://core/network/connection_metrics.gd")
const NetworkNotice = preload("res://ui/lobby/connection_notice.gd")
const Reconnect = preload("res://core/session/reconnect_state.gd")
const Campaign = preload("res://core/saves/campaign_store.gd")
const PrepMenu = preload("res://ui/game_table/preparation_menu.gd")
const World = preload("res://core/session/world_model.gd")
const Magic = preload("res://core/characters/spellcasting.gd")
const Combat = preload("res://core/session/combat_model.gd")
const Rest = preload("res://core/session/rest_model.gd")
const Items = preload("res://core/characters/inventory_actions.gd")
const Store = preload("res://core/saves/character_store.gd")
const Progress = preload("res://core/characters/character_progress.gd")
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
var campaign_roster: Dictionary = {}
var campaign_id := ""
var campaign_name := ""
var campaign_error := ""
var players: Dictionary = {}
var connection_time: float = 0.0
var disconnect_message: String = ""
var connection_failure_reason := ""
var metrics: Node
var transport_connected := false
# Tokens never enter the synchronized players dictionary or the campaign save.
var reconnect_ticket := ""
var reconnect_tickets: Dictionary = {}
var reconnect_reserved: Dictionary = {}
var reconnecting := false
var reconnect_expired := false
var reconnect_deadline := 0
var reconnect_attempt_deadline := 0
var reconnect_next_attempt := 0
var reconnect_attempts := 0
const RECONNECT_LIMIT_MS := 90000
const RECONNECT_ATTEMPT_MS := 6000
const RECONNECT_DELAY_MS := 2000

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
	metrics=Metrics.new()
	metrics.name="ConnectionMetrics"
	metrics.manager=self
	add_child(metrics)
	metrics.changed.connect(func(): network_metrics_changed.emit())
	network_error.connect(_show_connection_error)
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
	if reconnecting:
		_pump_reconnect()
		return
	if is_connecting:
		connection_time += delta
		if connection_time >= 15.0:
			_on_connection_failed()


func host_game(port: int = DEFAULT_PORT, max_players: int = MAX_PLAYERS) -> Error:
	disconnect_game()
	connection_failure_reason=""
	if port<1 or port>65535:
		_report_network_error("Порт должен быть от 1 до 65535.")
		return ERR_INVALID_PARAMETER
	network_peer = ENetMultiplayerPeer.new()
	var error := network_peer.create_server(port, clampi(max_players, 1, MAX_PLAYERS))
	if error != OK:
		network_peer = null
		_report_network_error("Не удалось открыть сервер UDP %d. Проверьте, не занят ли порт другой запущенной игрой."%port)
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
	connection_failure_reason=""
	var endpoint:=Protocol.endpoint(address,port)
	nickname = nickname.strip_edges().left(24)
	if endpoint.is_empty() or nickname.is_empty():
		_report_network_error("Укажите имя и корректный IP/адрес:порт (порт 1–65535).")
		return ERR_INVALID_PARAMETER
	address=endpoint["address"]
	port=endpoint["port"]

	network_peer = ENetMultiplayerPeer.new()
	var error := network_peer.create_client(address, port)
	if error != OK:
		network_peer = null
		_report_network_error("Не удалось начать подключение. Проверьте IP, порт и доступность сети.")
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
	_last_xp_save.clear()
	transport_connected=false
	if is_instance_valid(metrics): metrics.reset()
	reconnecting=false
	reconnect_expired=false
	reconnect_ticket=""
	reconnect_tickets.clear()
	reconnect_reserved.clear()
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
	campaign_roster.clear()
	campaign_id = ""
	campaign_name = ""
	campaign_error = ""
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
	if network_peer == null or is_connecting or reconnecting:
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
			if ":" not in address and not address.begins_with("127.") and not address.begins_with("169.254.") and address != "0.0.0.0":
				if not addresses.has(address): addresses.append(address)
	return addresses


func initialize_host() -> void:
	if not is_host:
		return
	master_name = player_name
	players[1] = {
		"name": master_name,
		"role": "master",
		"ready": true,
		"build":Protocol.BUILD
	}
	synchronize_players()


@rpc("any_peer", "call_remote", "reliable")
func register_player(nickname: String) -> void:
	if not is_host or network_peer == null:
		return

	var peer_id := multiplayer.get_remote_sender_id()
	if peer_id <= 1 or players.has(peer_id):
		return

	var hello:=Protocol.decode(nickname)
	if not hello.get("ok",false):
		if hello.get("legacy",false): network_peer.disconnect_peer(peer_id)
		else: _reject_join(peer_id,"Версии игры различаются. У мастера %s. Установите одинаковое обновление."%Protocol.BUILD)
		return
	if session_active or get_adventurer_count() >= room_max_players:
		_reject_join(peer_id,"Приключение уже началось." if session_active else "Комната заполнена.")
		return
	if not players.has(1):
		_reject_join(peer_id,"Мастер ещё не закончил создание комнаты. Повторите подключение.")
		return
	nickname = hello["name"]
	if nickname.is_empty():
		nickname = "Авантюрист"

	players[peer_id] = {
		"name": nickname,
		"role": "player",
		"ready": false,
		"character": {},
		"editing_character": false,
		"character_revision": 0,
		"build":Protocol.BUILD
	}
	var ticket:=Crypto.new().generate_random_bytes(32).hex_encode()
	reconnect_tickets[peer_id]=ticket
	_receive_reconnect_ticket.rpc_id(peer_id,ticket)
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
	if is_host or reconnecting:
		return
	var host: Dictionary=new_players.get(1,{})
	if is_connecting and (host.get("build","")!=Protocol.BUILD or host.has("join_error")):
		var reason:=str(host.get("join_error","У мастера другая версия игры. Установите одинаковое обновление (%s)."%Protocol.BUILD))
		_fail_join(reason)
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
		if is_instance_valid(metrics):
			metrics.values.erase(peer_id)
			network_metrics_changed.emit()
		var player: Dictionary=players.get(peer_id,{})
		var ticket: String=reconnect_tickets.get(peer_id,"")
		reconnect_tickets.erase(peer_id)
		players.erase(peer_id)
		if session_active and not player.is_empty():
			if not ticket.is_empty(): reconnect_reserved[ticket]={"peer":peer_id,"player":player.duplicate(true)}
			fog_walks.erase(Combat.hero_id(peer_id))
			Combat.disconnected(world_state,peer_id)
			world_state.get("npc_sessions",{}).erase(peer_id)
			World.append_log(world_state,"%s потерял соединение."%player.get("name","Авантюрист"))
		synchronize_players()
		if session_active and not player.is_empty(): _sync_world()
	player_disconnected.emit(peer_id)


func _on_connected_to_server() -> void:
	print("Connected to server")
	if reconnecting:
		_request_reconnect.rpc_id(1,reconnect_ticket)
	else:
		transport_connected=true
		register_player.rpc_id(1, Protocol.registration(player_name))


func _on_connection_failed() -> void:
	print("Connection failed")
	if reconnecting:
		_schedule_reconnect()
		return
	_fail_join("Сервер не подтвердил подключение. Проверьте, что у мастера та же версия игры (%s)."%Protocol.BUILD if transport_connected else "Нет ответа от мастера. Проверьте IP, UDP-порт, сеть/VPN и разрешение брандмауэра.")


func _on_server_disconnected() -> void:
	print("Server disconnected")
	if reconnecting:
		if not reconnect_expired: _schedule_reconnect()
		return
	if session_active and not is_host and not reconnect_ticket.is_empty() and not server_address.is_empty():
		_begin_reconnect()
		return
	var was_connecting := is_connecting
	if was_connecting:
		_fail_join("Сервер отклонил подключение: проверьте версию игры, свободные места и не началась ли партия.")
	else:
		disconnect_game()
		connection_lost.emit()

@rpc("authority","call_remote","reliable")
func _receive_reconnect_ticket(ticket: String) -> void:
	if not is_host and ticket.length()==64: reconnect_ticket=ticket

func _drop_reconnect_transport() -> void:
	var peer:=network_peer
	network_peer=null
	multiplayer.multiplayer_peer=null
	if peer!=null: peer.close()
	is_connecting=false

func _begin_reconnect() -> void:
	if is_host or not session_active or reconnect_ticket.is_empty(): return
	if reconnecting: return
	reconnecting=true
	if is_instance_valid(metrics): metrics.reset()
	reconnect_expired=false
	reconnect_attempts=0
	reconnect_deadline=Time.get_ticks_msec()+RECONNECT_LIMIT_MS
	_drop_reconnect_transport()
	music_bytes.clear()
	music_info.clear()
	music_incoming.clear()
	music_rx_revision=-1
	session_music_changed.emit()
	reconnect_next_attempt=Time.get_ticks_msec()+500
	reconnect_status.emit("Соединение потеряно. Возвращаемся в приключение…",false)

func _schedule_reconnect() -> void:
	if not reconnecting or reconnect_expired: return
	_drop_reconnect_transport()
	reconnect_next_attempt=Time.get_ticks_msec()+RECONNECT_DELAY_MS

func _pump_reconnect() -> void:
	if reconnect_expired: return
	var now:=Time.get_ticks_msec()
	if now>=reconnect_deadline:
		_finish_reconnect_failure("Не удалось восстановить связь. Мастер может быть недоступен.")
		return
	if network_peer!=null:
		if now>=reconnect_attempt_deadline: _schedule_reconnect()
		return
	if now<reconnect_next_attempt: return
	reconnect_attempts+=1
	reconnect_status.emit("Восстановление связи… Попытка %d"%reconnect_attempts,false)
	var peer:=ENetMultiplayerPeer.new()
	if peer.create_client(server_address,server_port)!=OK:
		reconnect_next_attempt=now+RECONNECT_DELAY_MS
		return
	network_peer=peer
	is_connecting=true
	reconnect_attempt_deadline=now+RECONNECT_ATTEMPT_MS
	multiplayer.multiplayer_peer=peer

func _finish_reconnect_failure(message: String) -> void:
	reconnect_expired=true
	_drop_reconnect_transport()
	reconnect_status.emit(message,true)

func retry_reconnect() -> void:
	if not reconnecting or not reconnect_expired: return
	reconnect_expired=false
	reconnect_attempts=0
	reconnect_deadline=Time.get_ticks_msec()+RECONNECT_LIMIT_MS
	reconnect_next_attempt=Time.get_ticks_msec()
	reconnect_status.emit("Повторное подключение…",false)

func cancel_reconnect() -> void:
	if not reconnecting: return
	disconnect_game()
	connection_lost.emit()

@rpc("any_peer","call_remote","reliable")
func _request_reconnect(ticket: String) -> void:
	if not is_host or network_peer==null: return
	var sender:=multiplayer.get_remote_sender_id()
	if sender<=1 or players.has(sender): return
	if not session_active or ticket.length()!=64:
		_reconnect_rejected.rpc_id(sender,"Сессия завершена или ключ восстановления недействителен.",false)
		return
	# The old connection may not yet have timed out at the master.
	if ticket in reconnect_tickets.values():
		_reconnect_rejected.rpc_id(sender,"Ожидаем завершения старого соединения.",true)
		return
	if not reconnect_reserved.has(ticket):
		_reconnect_rejected.rpc_id(sender,"Мастер не нашёл эту сессию. Вернитесь в лобби.",false)
		return
	var reservation: Dictionary=reconnect_reserved[ticket]
	var old_peer:=int(reservation["peer"])
	if not Reconnect.remap(world_state,campaign_roster,old_peer,sender):
		_reconnect_rejected.rpc_id(sender,"Не удалось восстановить героя.",false)
		return
	players[sender]=reservation["player"].duplicate(true)
	reconnect_reserved.erase(ticket)
	reconnect_tickets[sender]=ticket
	_resume_session.rpc_id(sender,players,World.visible_state(world_state,false,sender))
	synchronize_players()
	_sync_world()
	if not music_bytes.is_empty() and not music_info.is_empty():
		_music_begin.rpc_id(sender,music_revision,music_info,music_bytes.size())
		music_pending[sender]=0

@rpc("authority","call_remote","reliable")
func _reconnect_rejected(message: String,temporary: bool) -> void:
	if not reconnecting: return
	if temporary:
		_schedule_reconnect()
		reconnect_status.emit(message,false)
	else: _finish_reconnect_failure(message)

@rpc("authority","call_remote","reliable")
func _resume_session(new_players: Dictionary,snapshot: Dictionary) -> void:
	if is_host or not reconnecting or network_peer==null: return
	var actor:=multiplayer.get_unique_id()
	if not new_players.has(actor) or not snapshot.get("entities",{}).has(Combat.hero_id(actor)): return
	players=new_players.duplicate(true)
	world_state=snapshot.duplicate(true)
	is_connecting=false
	connection_time=0.0
	reconnecting=false
	reconnect_expired=false
	session_active=true
	_save_received_xp()
	reconnected.emit()
	players_updated.emit()
	world_updated.emit()

func _can_ready(player: Dictionary) -> bool:
	var character: Variant = player.get("character",{})
	return character is Dictionary and not character.is_empty() and not bool(player.get("editing_character",false))


func local_has_character() -> bool:
	var player: Dictionary = players.get(get_local_player_id(),{})
	return _can_ready(player)


func _client_registered() -> bool:
	return not is_host and not reconnecting and not is_connecting and network_peer != null and network_peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and get_local_player_id() > 1 and players.has(get_local_player_id())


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
func start_session(use_prepared: bool = false, saved_campaign: String = "") -> Error:
	campaign_error = ""
	if not is_host or network_peer == null or not can_start_adventure():
		return ERR_UNAVAILABLE
	var roster:=Campaign.members(players)
	if roster.is_empty():
		campaign_error="Каждый игрок должен выбрать своего отдельного персонажа."
		return ERR_INVALID_DATA
	var next: Dictionary
	if not saved_campaign.is_empty():
		var loaded:=Campaign.restore(saved_campaign,roster)
		if not loaded.get("ok",false):
			campaign_error=loaded.get("message","Не удалось загрузить кампанию.")
			return ERR_INVALID_DATA
		next=loaded["world"]
		campaign_id=loaded["id"]
		campaign_name=loaded["name"]
	else:
		next=World.from_players(players)
		for peer_id in players:
			var hero: Dictionary=next["entities"].get(Combat.hero_id(int(peer_id)),{})
			if not hero.is_empty(): Magic.restore_choice(hero,str(players[peer_id].get("character",{}).get("id","")))
		if use_prepared and not World.load_map(next,World.PREPARED_MAP_FILE,true):
			campaign_error="Не удалось загрузить подготовленную карту."
			return ERR_CANT_OPEN
		campaign_id=""
		campaign_name=room_name
	world_state=next
	for entity in world_state["entities"].values(): entity.erase("offline")
	campaign_roster=roster
	session_active = true
	for peer_id in players:
		if int(peer_id) != 1:
			receive_session.rpc_id(peer_id,World.visible_state(world_state,false,int(peer_id)))
	session_started.emit()
	return OK


func save_campaign(title: String,id: String="") -> Dictionary:
	if not is_host or not session_active: return Campaign.failure("Сохранение доступно только мастеру.")
	var result:=Campaign.save(world_state,campaign_roster,title,id)
	if result.get("ok",false):
		campaign_id=result["id"]
		campaign_name=result["name"]
	return result


@rpc("authority","call_remote","reliable")
func receive_session(snapshot: Dictionary) -> void:
	if is_host or not _client_registered() or session_active:
		return
	world_state = snapshot.duplicate(true)
	session_active = true
	_save_received_xp()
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
	if is_host or not session_active or reconnecting:
		return
	world_state = snapshot.duplicate(true)
	_save_received_xp()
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
	if e.is_empty() or not e.get("player",false) or int(e.get("owner",0))!=actor or Rest.active(e):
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


func prepare_spells(prepared: Array,cantrips: Array) -> Error:
	if not session_active or is_host or not _client_registered(): return ERR_UNAUTHORIZED
	var e: Dictionary=world_state["entities"].get(Combat.hero_id(get_local_player_id()),{})
	if e.is_empty() or Combat.active(world_state): return ERR_UNAVAILABLE
	return rpc_id(1,"_request_prepare_spells",prepared,cantrips)

@rpc("any_peer","call_remote","reliable")
func _request_prepare_spells(prepared: Array,cantrips: Array) -> void:
	if not is_host or not session_active or prepared.size()>25 or cantrips.size()>5: return
	var actor := multiplayer.get_remote_sender_id()
	if actor<=1 or not players.has(actor): return
	var hero: Dictionary=world_state["entities"].get(Combat.hero_id(actor),{})
	if hero.is_empty(): return
	var before: Dictionary=Magic.state(hero).duplicate(true)
	var ok:=Combat.prepare_magic(world_state,actor,prepared,cantrips)
	var message: String="Гримуар запечатан." if ok else "Выбор отклонён: проверьте лимиты и состояние гримуара."
	if ok:
		if Magic.save_choice(hero,str(players[actor].get("character",{}).get("id","")))!=OK:
			hero["magic"]=before
			Magic.restore_choice(hero,str(players[actor].get("character",{}).get("id","")))
			ok=false
			message="Не удалось записать выбор на сервере."
		_sync_world()
	_magic_choice_response.rpc_id(actor,ok,message)

@rpc("authority","call_remote","reliable")
func _magic_choice_response(ok: bool,message: String) -> void:
	magic_choice_result.emit(ok,message)

func long_rest() -> bool:
	if not is_host or not session_active: return false
	if not Combat.long_rest(world_state,1): return false
	_sync_world()
	return true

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


func award_experience(id: String,amount: int) -> bool:
	if not is_host or not session_active: return false
	if not World.award_xp(world_state,id,amount): return false
	_sync_world()
	return true

var _last_xp_save: Dictionary = {}
func _save_received_xp() -> void:
	var actor:=get_local_player_id()
	var e: Dictionary=world_state.get("entities",{}).get(Combat.hero_id(actor),{})
	var id:=str(players.get(actor,{}).get("character",{}).get("id",""))
	if is_host or not Store.valid_id(id) or e.is_empty() or not e.has("xp"): return
	var xp:=int(e["xp"])
	var a:=Progress.advance(e,Progress.level_for(xp))
	var inv: Dictionary=e.get("inventory",{})
	var persisted:=Items.persistent(inv) if not inv.is_empty() else {}
	var recovery:=Rest.saved_resources(e)
	var signature:=str(xp)+str(a)+str(persisted)+str(e["hp"])+str(recovery)
	if _last_xp_save.get(id,"")==signature: return
	var saved:=Store.load_character(id)
	if saved.is_empty(): return
	var old_inventory:=Store.inventory_for(saved)
	var inventory:=persisted if not persisted.is_empty() else old_inventory
	var progress:=Progress.adapted(saved.get("progress",{}),int(old_inventory["hp"]))
	if xp<int(progress["xp"]) or int(a["level"])<Progress.actual(progress): return
	var next: Dictionary={"hp":clampi(int(e["hp"]),0,int(inventory["hp"])+int(a["hp_bonus"])),"xp":xp,"advance":a,"recovery":recovery}
	if next==progress and (persisted.is_empty() or inventory==old_inventory):
		_last_xp_save[id]=signature
		return
	if Store.update_inventory(id,inventory,next)==OK: _last_xp_save[id]=signature
	else: network_error.emit("Не удалось сохранить инвентарь или прогресс персонажа.")

func request_level_up(op: String,args: Dictionary) -> Error:
	if not session_active or is_host or not _client_registered(): return ERR_UNAUTHORIZED
	return rpc_id(1,"_level_up",op,args)

@rpc("any_peer","call_remote","reliable")
func _level_up(op: String,args: Dictionary) -> void:
	if not is_host or not session_active or args.size()>5: return
	var actor:=multiplayer.get_remote_sender_id()
	if actor<=1 or not players.has(actor): return
	var key:=Combat.hero_id(actor)
	var hero: Dictionary=world_state.get("entities",{}).get(key,{})
	if hero.is_empty(): return
	var before:=hero.duplicate(true)
	var journal_before: Array=world_state["journal"].duplicate()
	var ok:=World.level_up(world_state,actor,op,args)
	var message: String="Изменения приняты." if ok else "Повышение отклонено: проверьте выбор и наличие опыта."
	if ok and op=="confirm" and Magic.is_wizard(hero) and Magic.state(hero).get("sealed",false):
		if Magic.save_choice(hero,str(players[actor].get("character",{}).get("id","")),true)!=OK:
			world_state["entities"][key]=before
			world_state["journal"]=journal_before
			ok=false
			message="Не удалось сохранить гримуар на сервере."
	if ok: _sync_world()
	_level_up_response.rpc_id(actor,ok,message)

@rpc("authority","call_remote","reliable")
func _level_up_response(ok: bool,message: String) -> void:
	level_up_result.emit(ok,message)


func request_inventory(op: String,args: Dictionary) -> Error:
	if not session_active or is_host or not _client_registered(): return ERR_UNAUTHORIZED
	var c: Dictionary=world_state.get("combat",{})
	return rpc_id(1,"_inventory_request",op,args,str(c.get("id","")),int(c.get("rev",-1)))

@rpc("any_peer","call_remote","reliable")
func _inventory_request(op: String,args: Dictionary,encounter: String,revision: int) -> void:
	if not is_host or not session_active or args.size()>3: return
	var actor:=multiplayer.get_remote_sender_id()
	if actor<=1 or not players.has(actor): return
	var result: Dictionary
	if Combat.active(world_state):
		var c: Dictionary=world_state["combat"]
		var key: Variant=args.get("key")
		var ok:=false
		if op=="use" and key is String and key.length()<=80 and encounter==c.get("id","") and revision==int(c.get("rev",-1)):
			ok=Combat.command(world_state,actor,"card","potion:"+key,Combat.hero_id(actor))
		result={"ok":ok,"message":"Зелье применено." if ok else "В бою зелье можно выпить только в свой ход при свободном бонусном действии."}
	else:
		result=World.inventory_command(world_state,actor,op,args)
	if result.get("ok",false): _sync_world()
	_inventory_response.rpc_id(actor,bool(result.get("ok",false)),str(result.get("message","Действие недоступно.")))

@rpc("authority","call_remote","reliable")
func _inventory_response(ok: bool,message: String) -> void:
	inventory_result.emit(ok,message)

func rest_command(op: String,args: Dictionary) -> Dictionary:
	if not session_active: return {"ok":false,"message":"Сессия не открыта."}
	if is_host:
		var result:=Rest.command(world_state,1,op,args)
		if result.get("ok",false): _sync_world()
		return result
	if not _client_registered(): return {"ok":false,"message":"Нет подключения."}
	var ok:=rpc_id(1,"_rest_request",op,args)==OK
	return {"ok":ok,"pending":ok,"message":"Ожидание мастера…" if ok else "Не удалось отправить запрос."}

@rpc("any_peer","call_remote","reliable")
func _rest_request(op: String,args: Dictionary) -> void:
	if not is_host or not session_active or args.size()>3: return
	var actor:=multiplayer.get_remote_sender_id()
	if actor<=1 or not players.has(actor): return
	var result:=Rest.command(world_state,actor,op,args)
	if result.get("ok",false): _sync_world()
	_rest_response.rpc_id(actor,bool(result.get("ok",false)),str(result.get("message","Действие недоступно.")))

@rpc("authority","call_remote","reliable")
func _rest_response(ok: bool,message: String) -> void:
	rest_result.emit(ok,message)


func _reject_join(peer_id: int,message: String) -> void:
	# Reuse the pre-existing RPC signature to give compatible clients an explanation.
	receive_room_data.rpc_id(peer_id,room_name,master_name,room_max_players,{1:{"build":Protocol.BUILD,"join_error":message}})
	# Rejected peers disconnect themselves. Close silent peers after the reply had time to arrive.
	var peer:=network_peer
	get_tree().create_timer(1.0).timeout.connect(func():
		if network_peer==peer and not players.has(peer_id) and multiplayer.get_peers().has(peer_id): peer.disconnect_peer(peer_id)
	)

func _report_network_error(message: String) -> void:
	connection_failure_reason=message
	network_error.emit(message)

func _fail_join(message: String) -> void:
	if not is_connecting: return
	disconnect_game()
	_report_network_error(message)
	connection_failed.emit()

func _show_connection_error(message: String) -> void:
	NetworkNotice.show_notice.call_deferred(get_tree(),message)

func ping_for(peer_id: int) -> int:
	return metrics.ping(peer_id) if is_instance_valid(metrics) else -1
