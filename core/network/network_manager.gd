extends Node

signal server_created
signal connection_succeeded
signal connection_failed
signal connection_lost
signal player_connected(peer_id: int)
signal player_disconnected(peer_id: int)
signal network_error(message: String)

const DEFAULT_PORT: int = 7777
const MAX_PLAYERS: int = 7
const MAX_PARTICIPANTS: int = 8

var network_peer: ENetMultiplayerPeer
var is_host: bool = false
var is_connecting: bool = false
var room_name: String = ""
var player_name: String = ""
var room_max_players: int = 7
var server_port: int = DEFAULT_PORT


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


func host_game(port: int = DEFAULT_PORT, max_players: int = MAX_PLAYERS) -> Error:
	disconnect_game()

	network_peer = ENetMultiplayerPeer.new()

	var error := network_peer.create_server(
		port,
		clampi(max_players, 1, MAX_PLAYERS)
	)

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


func join_game(
	address: String,
	port: int = DEFAULT_PORT
) -> Error:

	disconnect_game()

	address = address.strip_edges()

	if address.is_empty():
		network_error.emit("Введите IP-адрес сервера")
		return ERR_INVALID_PARAMETER

	network_peer = ENetMultiplayerPeer.new()

	var error := network_peer.create_client(
		address,
		port
	)

	if error != OK:
		network_peer = null
		network_error.emit("Не удалось подключиться")
		return error

	multiplayer.multiplayer_peer = network_peer

	is_host = false
	is_connecting = true

	print("Connecting to: ", address, ":", port)

	return OK


func disconnect_game() -> void:
	if network_peer != null:
		network_peer.close()

	multiplayer.multiplayer_peer = null

	network_peer = null
	is_host = false
	is_connecting = false


func get_local_player_id() -> int:
	if network_peer == null or is_connecting:
		return 0

	return multiplayer.get_unique_id()


func get_player_count() -> int:
	if network_peer == null or is_connecting:
		return 0

	return multiplayer.get_peers().size() + 1


func get_local_addresses() -> Array[String]:
	var addresses: Array[String] = []

	for address in IP.get_local_addresses():
		if address.is_valid_ip_address():
			if ":" not in address and address != "127.0.0.1":
				if address != "0.0.0.0":
					addresses.append(address)

	return addresses


func _on_peer_connected(peer_id: int) -> void:
	print("Player connected: ", peer_id)
	player_connected.emit(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	print("Player disconnected: ", peer_id)
	player_disconnected.emit(peer_id)


func _on_connected_to_server() -> void:
	is_connecting = false

	print("Connected to server")

	connection_succeeded.emit()


func _on_connection_failed() -> void:
	print("Connection failed")

	disconnect_game()

	connection_failed.emit()


func _on_server_disconnected() -> void:
	print("Server disconnected")

	disconnect_game()

	connection_lost.emit()
