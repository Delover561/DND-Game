extends Node

signal server_created
signal connection_succeeded
signal connection_failed
signal connection_lost
signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal network_error(message: String)
signal players_updated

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

var players: Dictionary = {}
var connection_time: float = 0.0
var disconnect_message: String = ""


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func _process(delta: float) -> void:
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

	if get_adventurer_count() >= room_max_players:
		network_peer.disconnect_peer(peer_id)
		return

	nickname = nickname.strip_edges().left(24)
	if nickname.is_empty():
		nickname = "Авантюрист"

	players[peer_id] = {
		"name": nickname,
		"role": "player",
		"ready": false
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
		if peer_id != 1 and player.get("role", "") == "player" and player.get("ready", false):
			count += 1
	return count


func can_start_adventure() -> bool:
	var count := get_adventurer_count()
	return count > 0 and get_ready_count() == count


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
	return rpc_id(1, "request_player_ready", value)


@rpc("any_peer", "call_remote", "reliable")
func request_player_ready(value: bool) -> void:
	if not is_host or network_peer == null:
		return
	var sender_id := multiplayer.get_remote_sender_id()
	if sender_id <= 1 or not players.has(sender_id):
		return
	var player: Dictionary = players[sender_id]
	if player.get("role", "") != "player":
		return

	# Never trust a client-supplied peer ID or allow it to change another player.
	player["ready"] = value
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
		players.erase(peer_id)
		synchronize_players()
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
