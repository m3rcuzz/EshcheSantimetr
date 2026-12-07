extends Node
## Lobby state belongs to the host. A joining client acknowledges its world before
## the host makes any spawned match objects visible to that peer.

signal changed
signal match_started(level_id: int)
signal match_ended
signal failed(message: String)
signal peer_world_ready(peer_id: int)

const SERVER_ID := 1
const DEFAULT_PORT := 7777
const PROTOCOL_VERSION := 1
const JOIN_TIMEOUT_MS := 8500

class ENetTransport:
	func open_server(server_port: int) -> Dictionary:
		var peer := ENetMultiplayerPeer.new()
		return {"error": peer.create_server(server_port, 1, 2), "peer": peer}

	func open_client(ip: String, server_port: int) -> Dictionary:
		var peer := ENetMultiplayerPeer.new()
		return {"error": peer.create_client(ip, server_port, 2), "peer": peer}

	func latency(peer: MultiplayerPeer, peer_id: int) -> int:
		var enet := peer as ENetMultiplayerPeer
		if enet == null:
			return 0
		var connection := enet.get_peer(peer_id)
		if connection == null or not connection.is_active():
			return 0
		return maxi(0, roundi(connection.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)))

var players: Dictionary = {}
var level_id: int = 0
var address: String = ""
var port: int = DEFAULT_PORT
var in_match: bool = false
var hosted: bool = false
var connecting: bool = false
var can_reconnect: bool:
	get:
		return _previous_address != "" and not hosted and not connecting and players.is_empty()
var match_serial: int:
	get:
		return _match_serial

var _transport: Object = ENetTransport.new()
var _peer: MultiplayerPeer
var _previous_address := ""
var _previous_port := DEFAULT_PORT
var _join_deadline := 0
var _last_ping_check := 0
var _match_serial := 0
var _world_ready: Dictionary = {}
var _pending_clients: Dictionary = {}
var _match_actors: Dictionary = {}


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


## Future transports provide open_server, open_client and latency, with the
## same MultiplayerPeer contract. They can be selected while the room is closed.
func use_transport(transport: Object) -> bool:
	if _peer != null or transport == null:
		return false
	if not transport.has_method("open_server") or not transport.has_method("open_client"):
		return false
	if not transport.has_method("latency"):
		return false
	_transport = transport
	return true


func host(port_number: int = DEFAULT_PORT) -> Error:
	if _peer != null:
		return _report_error(ERR_ALREADY_IN_USE, "network_session_active")
	if not _validate_port(port_number):
		return ERR_INVALID_PARAMETER
	var result: Dictionary = _transport.open_server(port_number)
	var error: Error = result["error"]
	if error != OK:
		return _report_error(error, "network_host_failed")
	_peer = result["peer"]
	port = port_number
	address = _local_address()
	hosted = true
	players[SERVER_ID] = {"slot": 1, "ready": false, "ping": 0}
	multiplayer.multiplayer_peer = _peer
	changed.emit()
	return OK


func join(ip: String, port_number: int = DEFAULT_PORT) -> Error:
	if _peer != null:
		return _report_error(ERR_ALREADY_IN_USE, "network_session_active")
	if not _validate_port(port_number):
		return ERR_INVALID_PARAMETER
	var target := ip.strip_edges()
	if target.begins_with("[") and target.ends_with("]"):
		target = target.substr(1, target.length() - 2)
	if target.is_empty():
		return _report_error(ERR_INVALID_PARAMETER, "network_ip_required")
	_previous_address = target
	_previous_port = port_number
	var result: Dictionary = _transport.open_client(target, port_number)
	var error: Error = result["error"]
	if error != OK:
		return _report_error(error, "network_join_failed")
	_peer = result["peer"]
	address = target
	port = port_number
	connecting = true
	_join_deadline = Time.get_ticks_msec() + JOIN_TIMEOUT_MS
	multiplayer.multiplayer_peer = _peer
	changed.emit()
	return OK


func reconnect() -> Error:
	if _previous_address.is_empty():
		return _report_error(ERR_INVALID_PARAMETER, "network_ip_required")
	return join(_previous_address, _previous_port)


func close_room() -> void:
	_reset_room()


func kick_guest() -> void:
	if not hosted:
		return
	for peer_id: int in players:
		if peer_id != SERVER_ID:
			_receive_refusal.rpc_id(peer_id, "network_kicked")
			_disconnect_after_notice(peer_id, _peer)
			return


func choose_level(id: int) -> void:
	if not hosted or in_match or id < 0 or id > 3 or id == level_id:
		return
	level_id = id
	_clear_ready()
	_publish_room()


func set_ready(value: bool) -> void:
	if _peer == null or connecting or in_match:
		return
	if hosted:
		_set_player_ready(SERVER_ID, value)
	else:
		_request_ready.rpc_id(SERVER_ID, value)


func start_match() -> bool:
	if not hosted or in_match or players.size() != 2:
		return false
	for record: Dictionary in players.values():
		if not record["ready"]:
			return false
	_match_serial += 1
	_world_ready.clear()
	_match_actors.clear()
	in_match = true
	_send_room()
	match_started.emit(level_id)
	changed.emit()
	return true


func end_match() -> void:
	if not hosted or not in_match:
		return
	in_match = false
	_world_ready.clear()
	_match_actors.clear()
	_clear_ready()
	_send_room()
	match_ended.emit()
	changed.emit()


func confirm_world_ready() -> void:
	if not in_match:
		return
	if hosted:
		_world_ready[SERVER_ID] = true
	else:
		_loaded_world.rpc_id(SERVER_ID, _match_serial)


func is_peer_world_ready(peer_id: int) -> bool:
	return _world_ready.has(peer_id)


func register_actor(peer_id: int, actor: Node) -> void:
	if hosted and in_match and players.has(peer_id):
		_match_actors[peer_id] = actor


func unregister_actor(peer_id: int, actor: Node) -> void:
	if _match_actors.get(peer_id) == actor:
		_match_actors.erase(peer_id)


func send_player_input(axis: Vector2, yaw: float, pitch: float, sprint: bool,
		crouch: bool, height: float, jump_serial: int) -> void:
	if in_match and not hosted and not connecting:
		_player_input.rpc_id(SERVER_ID, _match_serial, axis, yaw, pitch, sprint, crouch,
				height, jump_serial)


func send_player_action(action: StringName, yaw: float, pitch: float) -> void:
	if in_match and not hosted and not connecting:
		_player_action.rpc_id(SERVER_ID, _match_serial, action, yaw, pitch)


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if connecting and now >= _join_deadline:
		_fail_connection("network_join_timeout", _peer)
		return
	if not hosted or _peer == null:
		return
	for peer_id: int in _pending_clients.keys():
		if now >= int(_pending_clients[peer_id]):
			_pending_clients.erase(peer_id)
			_peer.disconnect_peer(peer_id)
	if now - _last_ping_check >= 1000:
		_last_ping_check = now
		_refresh_ping()


func _on_peer_connected(peer_id: int) -> void:
	if not hosted:
		return
	if players.size() >= 2:
		_receive_refusal.rpc_id(peer_id, "network_room_full")
		_disconnect_after_notice(peer_id, _peer)
		return
	_pending_clients[peer_id] = Time.get_ticks_msec() + JOIN_TIMEOUT_MS


func _on_peer_disconnected(peer_id: int) -> void:
	if not hosted:
		return
	_pending_clients.erase(peer_id)
	_world_ready.erase(peer_id)
	_match_actors.erase(peer_id)
	if not players.erase(peer_id):
		return
	_clear_ready()
	_publish_room()


func _on_connected() -> void:
	if connecting:
		_hello.rpc_id(SERVER_ID, PROTOCOL_VERSION)


func _on_connection_failed() -> void:
	if connecting:
		_fail_connection.call_deferred("network_join_failed", _peer)


func _on_server_disconnected() -> void:
	if not hosted and _peer != null:
		_fail_connection.call_deferred("network_server_disconnected", _peer)


@rpc("any_peer", "call_remote", "reliable")
func _hello(version: int) -> void:
	var peer_id := multiplayer.get_remote_sender_id()
	if not hosted or not _pending_clients.erase(peer_id):
		return
	if version != PROTOCOL_VERSION:
		_receive_refusal.rpc_id(peer_id, "network_version_mismatch")
		_disconnect_after_notice(peer_id, _peer)
		return
	players[peer_id] = {"slot": 2, "ready": in_match, "ping": 0}
	_publish_room()


@rpc("any_peer", "call_remote", "reliable")
func _request_ready(value: bool) -> void:
	if hosted:
		_set_player_ready(multiplayer.get_remote_sender_id(), value)


@rpc("any_peer", "call_remote", "reliable")
func _loaded_world(serial: int) -> void:
	var peer_id := multiplayer.get_remote_sender_id()
	if not hosted or not in_match or serial != _match_serial:
		return
	if players.has(peer_id) and not _world_ready.has(peer_id):
		_world_ready[peer_id] = true
		peer_world_ready.emit(peer_id)


@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _player_input(serial: int, axis: Vector2, yaw: float, pitch: float, sprint: bool,
		crouch: bool, height: float, jump_serial: int) -> void:
	var actor := _remote_actor(serial)
	if actor != null:
		actor.call(&"receive_peer_input", axis, yaw, pitch, sprint, crouch, height, jump_serial)


@rpc("any_peer", "call_remote", "reliable")
func _player_action(serial: int, action: StringName, yaw: float, pitch: float) -> void:
	var actor := _remote_actor(serial)
	if actor != null:
		actor.call(&"receive_peer_action", action, yaw, pitch)


func _remote_actor(serial: int) -> Node:
	if not hosted or not in_match or serial != _match_serial:
		return null
	var peer_id := multiplayer.get_remote_sender_id()
	if not _world_ready.has(peer_id):
		return null
	var actor := _match_actors.get(peer_id) as Node
	if is_instance_valid(actor) and actor.is_inside_tree():
		return actor
	return null


@rpc("authority", "call_remote", "reliable")
func _receive_room(roster: Dictionary, selected_level: int, active_match: bool, serial: int) -> void:
	if _peer == null or hosted or not roster.has(multiplayer.get_unique_id()):
		return
	var was_in_match := in_match
	var previous_serial := _match_serial
	players = roster
	level_id = selected_level
	in_match = active_match
	_match_serial = serial
	connecting = false
	if was_in_match and (not in_match or previous_serial != serial):
		match_ended.emit()
	if in_match and (not was_in_match or previous_serial != serial):
		match_started.emit(level_id)
	changed.emit()


@rpc("authority", "call_remote", "reliable")
func _receive_refusal(reason: String) -> void:
	if not hosted and _peer != null:
		_fail_connection.call_deferred(reason, _peer)


func _set_player_ready(peer_id: int, value: bool) -> void:
	if not in_match and players.has(peer_id) and players[peer_id]["ready"] != value:
		players[peer_id]["ready"] = value
		_publish_room()


func _clear_ready() -> void:
	for record: Dictionary in players.values():
		record["ready"] = false


func _refresh_ping() -> void:
	for peer_id: int in players:
		if peer_id != SERVER_ID:
			var ping: int = _transport.latency(_peer, peer_id)
			if players[peer_id]["ping"] != ping:
				players[peer_id]["ping"] = ping
				_publish_room()
			return


func _publish_room() -> void:
	_send_room()
	changed.emit()


func _send_room() -> void:
	for peer_id: int in players:
		if peer_id != SERVER_ID:
			_receive_room.rpc_id(peer_id, players, level_id, in_match, _match_serial)


func _disconnect_after_notice(peer_id: int, transport_peer: MultiplayerPeer) -> void:
	await get_tree().create_timer(0.25).timeout
	if _peer == transport_peer and peer_id in multiplayer.get_peers():
		transport_peer.disconnect_peer(peer_id)


func _fail_connection(reason: String, transport_peer: MultiplayerPeer) -> void:
	if _peer != transport_peer or _peer == null:
		return
	_reset_room()
	failed.emit(reason)


func _reset_room() -> void:
	var was_in_match := in_match
	var previous_peer := _peer
	_peer = null
	hosted = false
	connecting = false
	in_match = false
	players.clear()
	_pending_clients.clear()
	_world_ready.clear()
	_match_actors.clear()
	address = ""
	if previous_peer != null:
		previous_peer.close()
		multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if was_in_match:
		match_ended.emit()
	changed.emit()


func _validate_port(port_number: int) -> bool:
	if port_number > 0 and port_number <= 65535:
		return true
	failed.emit("network_invalid_port")
	return false


func _report_error(error: Error, reason: String) -> Error:
	failed.emit(reason)
	return error


func _local_address() -> String:
	var available := IP.get_local_addresses()
	for candidate: String in available:
		if "." in candidate and ":" not in candidate and not candidate.begins_with("127.") \
				and not candidate.begins_with("169.254."):
			return candidate
	return "127.0.0.1"
