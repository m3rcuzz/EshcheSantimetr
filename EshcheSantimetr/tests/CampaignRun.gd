extends SceneTree

var game: Node3D
var route_step := 0
var issued := -2.0
var opened: Dictionary
var _reported_at := 0.0
var _wall_start := Time.get_ticks_msec()
var _started := false
var _lower_at := -1.0
var _released_here := false
var _challenge_at := -1
var _result_wait := 0
var _completion := -1
var _two_carriers := false
var _max_height := 0.0
var _max_noise := 0.0

func _initialize() -> void:
	launch.call_deferred()

func launch() -> void:
	var manager := root.get_node("GameManager")
	game = load("res://scenes/multiplayer/MultiplayerTest.tscn").instantiate()
	root.add_child(game)
	# Install the campaign driver instead of the default garage QA driver.
	manager.options.qa = "campaign"
	physics_frame.connect(step)

func step() -> void:
	if Time.get_ticks_msec() - _wall_start > 53000:
		printerr("CAMPAIGN TIMEOUT")
		finish.call_deferred(2)
		return
	if _completion >= 0:
		_result_wait += 1
		if _result_wait >= 36:
			finish.call_deferred(_completion)
		return
	if game.world == null or game.local_player == null or game.players.size() != 2:
		return
	var player: PlayerFP = game.local_player
	var world: MoveLevel = game.world
	var sofa: CarrySofa = game.sofa
	var host: bool = game.multiplayer.is_server()
	_max_height = maxf(_max_height, sofa.global_position.y)
	_max_noise = maxf(_max_noise, game.noise)
	_two_carriers = _two_carriers or not sofa.held_by.has(0)
	if not _started:
		_started = true
		print("CAMPAIGN START level=", world.title_en, " slot=", player.character_slot)
	if game.result != 0:
		var passed: bool = game.result == 1 and _two_carriers and opened.size() == world._doors.size()
		passed = passed and (game.level_id != MoveLevel.ATTIC or _max_height > 3.75)
		passed = passed and (game.level_id != MoveLevel.CAT or _max_noise < 1.0)
		print("CAMPAIGN ", "PASS" if passed else "FAIL", " result=", game.result,
			" elapsed=", snappedf(game.elapsed, 0.01), " sofa=", sofa.global_position,
			" max_height=", snappedf(_max_height, 0.01), " damage=", snappedf(sofa.damage, 0.01),
			" noise=", snappedf(game.noise, 0.01), " max_noise=", snappedf(_max_noise, 0.01), " doors=", opened)
		_completion = 0 if passed else 1
		return
	var slot := player.character_slot - 1
	if host and game.elapsed >= _reported_at:
		_reported_at = game.elapsed + 1.25
		var tilt := acos(clampf(absf(sofa.global_basis.y.dot(Vector3.UP)), 0.0, 1.0))
		print("STATUS step=", route_step, " t=", snappedf(game.elapsed, 0.01),
			" sofa=", sofa.global_position, " grips=", sofa.held_by,
			" noise=", snappedf(game.noise, 0.01), " tilt=", snappedf(tilt, 0.01), " challenge=", game.challenge_state)
		for who: PlayerFP in game.players.values():
			print("  mover ", who.character_slot, ": ", who.global_position, " v=", who.velocity)
	for i in world._doors.size():
		if absf(world._doors[i].rotation.y) > 1.50 and not opened.has(i):
			opened[i] = true
			print("DOOR OPEN ", i, " slot=", player.character_slot, " at ", game.elapsed)
	var held := sofa.grip_for(player.owner_peer_id)
	var own_grip := sofa.world_grip(held if held >= 0 else slot)
	var outward: Vector3 = (own_grip - sofa.global_position).slide(Vector3.UP).normalized()
	if _released_here:
		steer(Vector3.ZERO, sofa.global_position)
		return
	if held < 0:
		var station := own_grip + outward * 0.79
		var travel := (station - player.global_position).slide(Vector3.UP)
		steer((travel * 2.4).limit_length(0.65), own_grip)
		if travel.length() < 1.0:
			action(&"grab")
		return
	if sofa.held_by.has(0):
		steer(Vector3.ZERO, own_grip)
		if world.in_goal(sofa.global_position) and route_step >= world.waypoints.size() - 1:
			action(&"release")
			_released_here = true
		return
	var center := sofa.global_position
	var route := world.waypoints
	while route_step < route.size() - 1 and (route[route_step] - center).slide(Vector3.UP).length() < 0.62:
		route_step += 1
		print("WAYPOINT ", route_step, " slot=", player.character_slot, " t=", game.elapsed)
	if world.in_goal(center) and route_step >= route.size() - 1:
		if _lower_at < 0:
			_lower_at = game.elapsed
			print("GOAL SETDOWN ", slot, " y=", center.y)
		steer(Vector3.ZERO, own_grip, false, true)
		if game.elapsed - _lower_at > 0.38:
			action(&"release")
			_released_here = true
		return
	_lower_at = -1.0
	var raw := (route[route_step] - center).slide(Vector3.UP)
	var progress := raw.normalized()
	var pace := 0.30 if game.level_id == 3 else 0.56
	var ask := find_door(world, center)
	var ask_index := int(ask[0])
	if ask_index >= 0:
		var leaf: Node3D = world._doors[ask_index]
		if center.z - leaf.global_position.z < 1.95:
			var ours: bool = ask[1] == slot
			var leaf_target: Vector3 = leaf.midpoint()
			var approach := Vector3.ZERO
			if ours and player.head.global_position.distance_to(leaf_target) > 2.15:
				approach = (leaf_target - player.global_position).slide(Vector3.UP).normalized() * 0.30
			steer(approach, leaf_target if ours else own_grip)
			if ours:
				action(&"interact")
			return
		pace = minf(pace, 0.39)
	var side := signf(outward.x)
	if is_zero_approx(side):
		side = -1.0 if slot == 0 else 1.0
	var x_difference := center.x + side * 1.57 - player.global_position.x
	var desired := progress * pace
	desired.x += clampf(x_difference * 1.25, -0.41, 0.41)
	desired.z += clampf((center.z - player.global_position.z) * 0.62, -0.07, 0.07)
	var raised: bool = game.level_id == 2 and center.z < 1.9 and center.z > -5.2
	var lowered := false
	var challenge := int(game.challenge_state[0])
	var remaining := float(game.challenge_state[1])
	if challenge >= 0 and challenge != _challenge_at:
		_challenge_at = challenge
		print("CHALLENGE ", challenge, " slot=", player.character_slot)
	if (challenge == 1 and absf(remaining - 1.65) < 0.18) or (challenge == 2 and int(game.challenge_state[3]) == player.character_slot and absf(remaining - 1.50) < 0.16):
		action(&"interact")
	if challenge == 3 or challenge == 4:
		raised = slot == 0
		lowered = slot == 1
	steer(desired.limit_length(), own_grip + Vector3.UP * 0.16, raised, lowered)

func find_door(world: MoveLevel, center: Vector3) -> Array:
	for i in world._doors.size():
		var leaf: Node3D = world._doors[i]
		if absf(leaf.global_position.x - center.x) > 2.65:
			continue
		if leaf.global_position.z < center.z + 0.10 and leaf.global_position.z > center.z - 2.3 and absf(leaf.rotation.y) < 0.98:
			return [i, 0 if leaf.global_position.x < center.x else 1]
	return [-1, -1]

func steer(world_input: Vector3, aim: Vector3, raised: bool = false, lowered: bool = false) -> void:
	var player: PlayerFP = game.local_player
	var forward := (aim - player.global_position).slide(Vector3.UP).normalized()
	var axis := Vector2(world_input.dot(forward.cross(Vector3.UP)), -world_input.dot(forward))
	player.set_automation(axis, aim, raised, lowered)

func action(command: StringName) -> void:
	if game.elapsed - issued < 0.3:
		return
	issued = game.elapsed
	game.local_player.request_action(command)


func finish(code: int) -> void:
	physics_frame.disconnect(step)
	root.get_node("NetworkManager").close_room()
	game.queue_free()
	await process_frame
	await process_frame
	quit(code)
