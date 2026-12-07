extends Node

var game: GameSession
var _qa := false
var _capture_dir := ""
var _issued_at := -5.0
var _wall_start := Time.get_ticks_msec()
var _checkpoints := {}
var _grip_height := 0.0
var _after_disconnect := false
var _roster_changed := false
var _capture_index := 0
var _next_capture := 1.0
var _route_index := 0
var _fps := PackedFloat32Array()
var _fps_clock := 0.0
var _result_wait := 0.0

func _ready() -> void:
	game = get_parent()
	_qa = GameManager.options.qa != ""
	_capture_dir = GameManager.options.capture
	if _capture_dir != "":
		DirAccess.make_dir_recursive_absolute(_capture_dir)

func _physics_process(delta: float) -> void:
	if Time.get_ticks_msec() - _wall_start > 64000:
		push_error("NET EXERCISE timed out. " + str(_checkpoints))
		_shutdown.call_deferred(2)
		set_physics_process(false)
		return
	if game.world == null or game.local_player == null:
		return
	if game.players.size() == 2:
		_mark("both_players", true)
		var cameras := 0
		for actor: PlayerFP in game.players.values():
			cameras += int(actor.camera.current)
		_mark("own_camera_only", cameras == 1 and game.local_player.camera.current)
	elif multiplayer.is_server() and _checkpoints.get("both_holding", false) and _qa and game.elapsed > 7.5:
		_roster_changed = true
		_mark("disconnect_cleanup", not game.sofa.held_by.has(_checkpoints.get("old_guest", -1)))
	if game.result != 0:
		_result_wait += delta
		# Give the guest time to log the reliable result before the host closes the room.
		var wait := 1.65 if multiplayer.is_server() else 0.70
		if _result_wait > wait:
			_finish()
		return
	if _capture_dir != "":
		_capture_and_sample(delta)
	if _qa and game.elapsed < 11.0:
		_exercise_controls()
	else:
		_deliver()

func _exercise_controls() -> void:
	var player := game.local_player
	var host := multiplayer.is_server()
	var time := game.elapsed
	var rest: Vector3 = game.world.spawns[player.character_slot - 1]
	if time < 2.7:
		var goal := rest + Vector3(0, 0, -0.95 if host and time > 0.95 and time < 1.85 else 0.0)
		_steer(goal, game.sofa.world_grip(player.character_slot - 1))
		if host and time > 1.55 and time < 1.83 and game.players.size() == 2:
			for actor: PlayerFP in game.players.values():
				if actor.character_slot == 2:
					_mark("independent_movement", player.global_position.z < rest.z - 0.58
						and absf(actor.global_position.z - game.world.spawns[1].z) < 0.08)
		return
	_steer(rest, game.sofa.world_grip(player.character_slot - 1))
	if time < 4.7 or (time >= 5.85 and time < 7.95):
		_grab_end()
		if _two_grips():
			_mark("both_holding", true)
			if not _checkpoints.has("old_guest"):
				_checkpoints.old_guest = game.sofa.held_by[1]
			_grip_height = maxf(_grip_height, game.sofa.global_position.y)
			_mark("lifted", _grip_height > game.world.cargo_spawn.origin.y + 0.28)
	elif time < 5.85:
		_release_end()
		_mark("dropped", not _two_grips() and game.sofa.global_position.y < _grip_height - 0.26)
	elif not host and not _after_disconnect:
		_after_disconnect = true
		NetworkManager.close_room()
		get_tree().create_timer(1.05).timeout.connect(func(): NetworkManager.reconnect())
	if (_roster_changed or _after_disconnect) and game.players.size() == 2 and time > 9.0:
		_mark("reconnected", not game.players.has(_checkpoints.old_guest))

func _deliver() -> void:
	if game.players.size() != 2:
		return
	var sofa := game.sofa
	var player := game.local_player
	var index := player.character_slot - 1
	var grip_id := sofa.grip_for(player.owner_peer_id)
	if _roster_changed or _after_disconnect:
		_mark("reconnected", not game.players.has(_checkpoints.old_guest))
	if grip_id < 0:
		if game.world.in_goal(sofa.global_position) and _checkpoints.get("carried", false):
			_steer(player.global_position, sofa.global_position)
			return
		var grip_point := sofa.world_grip(index)
		var outward := (grip_point - sofa.global_position).slide(Vector3.UP).normalized()
		_steer(grip_point + outward * 0.81, grip_point)
		_grab_end()
		return
	if not _two_grips():
		_steer(player.global_position, sofa.world_grip(grip_id))
		if game.world.in_goal(sofa.global_position):
			_release_end()
		return
	_mark("both_holding", true)
	var aim := sofa.world_grip(grip_id) + Vector3(0, 0.25, 0)
	var route := game.world.waypoints
	var center := sofa.global_position
	if _route_index < route.size() - 1 and _flat(route[_route_index] - center).length() < 0.8:
		_route_index += 1
	var direction := _flat(route[_route_index] - center)
	_mark("carried", center.distance_to(game.world.cargo_spawn.origin) > 2.2)
	if _checkpoints.get("carried", false) and game.world.in_goal(center):
		_steer(player.global_position, center + Vector3(0, 0.44, 0))
		_release_end()
		return
	if not multiplayer.is_server():
		_mark("replica_moved", center.distance_to(game.world.cargo_spawn.origin) > 3.0)
	var desired := direction.normalized() * (0.65 if _capture_dir != "" else 0.83)
	var own_grip := sofa.world_grip(grip_id)
	var outward := _flat(own_grip - center).normalized()
	var radial := _flat(own_grip + outward * 0.81 - player.global_position)
	desired += outward * clampf(radial.dot(outward) * 1.2, -0.55, 0.55)
	_steer(player.global_position + desired, aim, game.level_id == 2 and direction.length() > 0.3)

func _steer(goal: Vector3, aim: Vector3, raised := false) -> void:
	var player := game.local_player
	var travel := _flat(goal - player.global_position)
	var forward := _flat(aim - player.global_position).normalized()
	if forward.length_squared() < 0.01:
		forward = _flat(player.looking_direction()).normalized()
	var velocity := travel.limit_length()
	var axis := Vector2(velocity.dot(forward.cross(Vector3.UP)), -velocity.dot(forward))
	player.set_automation(axis, aim, raised)

func _grab_end() -> void:
	if game.sofa.grip_for(game.local_player.owner_peer_id) < 0 and _can_issue():
		game.local_player.request_action(&"grab")

func _release_end() -> void:
	if game.sofa.grip_for(game.local_player.owner_peer_id) >= 0 and _can_issue():
		game.local_player.request_action(&"release")

func _can_issue() -> bool:
	if game.elapsed - _issued_at < 0.34:
		return false
	_issued_at = game.elapsed
	return true

func _two_grips() -> bool:
	return game.sofa.held_by[0] != 0 and game.sofa.held_by[1] != 0

func _flat(value: Vector3) -> Vector3:
	return Vector3(value.x, 0, value.z)

func _mark(key: String, ok: bool) -> void:
	if ok and not _checkpoints.get(key, false):
		_checkpoints[key] = true
		print("NET PASS ", key, " elapsed=", snappedf(game.elapsed, 0.01))

func _capture_and_sample(delta: float) -> void:
	_fps_clock += delta
	if _fps_clock >= 1.0:
		_fps_clock = 0.0
		_fps.append(Engine.get_frames_per_second())
	if _capture_index < 10 and game.elapsed >= _next_capture:
		_capture_index += 1
		_next_capture += 0.82
		_capture.call_deferred(_capture_index)

func _capture(index: int) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	if game.local_player == null:
		return
	var image := get_viewport().get_texture().get_image()
	var file := _capture_dir.path_join("level-%d-slot-%d-%02d.png" % [game.level_id, game.local_player.character_slot, index])
	image.save_png(file)

func _finish() -> void:
	if _capture_dir != "":
		print("RENDER FPS ", _fps, " result=", game.result)
	var required := ["both_players", "own_camera_only", "both_holding", "carried"]
	if _qa:
		required.append_array(["lifted", "dropped", "reconnected"])
		if multiplayer.is_server():
			required.append_array(["independent_movement", "disconnect_cleanup"])
		else:
			required.append("replica_moved")
	var missing := []
	for checkpoint in required:
		if not _checkpoints.get(checkpoint, false):
			missing.append(checkpoint)
	var passed := game.result == 1 and missing.is_empty()
	print("NET EXERCISE ", "PASS" if passed else "FAIL", " result=", game.result, " missing=", missing, " sofa=", game.sofa.global_position)
	set_physics_process(false)
	_shutdown.call_deferred(0 if passed else 1)

func _shutdown(exit_code: int) -> void:
	NetworkManager.close_room()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit(exit_code)
