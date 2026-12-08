class_name GameSession
extends Node3D

const SNAPSHOT_INTERVAL := 0.05
const INFO_INTERVAL := 0.15
const LIFT_SOUND := preload("res://audio/lift.wav")
const CLEAR_SOUND := preload("res://audio/clear.wav")
const CLINK_SOUND := preload("res://audio/clink.wav")
const BUMP_SOUND := preload("res://audio/bump.wav")
const SCARE_SOUND := preload("res://audio/scare.wav")
const MEOW_SOUND := preload("res://audio/meow.wav")
const CONTACT_SHADOW := preload("res://scripts/graphics/ContactShadow.gd")

signal level_changed
signal result_changed

var world: MoveLevel
var sofa: CarrySofa
var players: Dictionary
var local_player: PlayerFP
var bot: CarryBot
var presentation_muted := false
var level_id := -1
var result := 0
var noise := 0.0
var challenge_state: Array = [-1, 0.0, 0.0, 1, 0.0]
var notice := ""
var notice_time := 0.0
var elapsed := 0.0
var _inc := CriticalInch.new()
var _snapshot_clock := 0.0
var _info_clock := 0.0
var _goal_time := 0.0
var _actions: Dictionary
var _last_action_time: Dictionary
var _paused := false
var _sound: AudioStreamPlayer
var _was_two := false
var _ready_peers: Dictionary
var _cargo_center := Vector3.ZERO
var _serial := 0
var _visual_damage := 0.0

@onready var actors: Node3D = $Players
@onready var spawner: MultiplayerSpawner = $PlayerSpawner

func _ready() -> void:
	spawner.spawn_function = _new_player
	actors.child_entered_tree.connect(_actor_entered)
	actors.child_exiting_tree.connect(_actor_exiting)
	NetworkManager.match_started.connect(_load_level)
	NetworkManager.match_ended.connect(_clear_level)
	NetworkManager.peer_world_ready.connect(_attach_guest)
	NetworkManager.changed.connect(_room_changed)
	SettingsManager.changed.connect(_apply_player_settings)
	_sound = AudioStreamPlayer.new()
	add_child(_sound)
	if DisplayServer.get_name() != "headless":
		var overlay := CanvasLayer.new()
		overlay.set_script(load("res://scripts/ui/Overlay.gd"))
		add_child(overlay)
	if GameManager.options.qa != "" or GameManager.options.capture != "":
		var automation := Node.new()
		automation.set_script(load("res://tests/NetworkExercise.gd"))
		add_child(automation)
	_launch_from_args.call_deferred()

func _launch_from_args() -> void:
	var args := GameManager.options
	if args.host:
		if NetworkManager.host(args.port) == OK:
			NetworkManager.choose_level(args.level)
			if args.with_bot:
				GameManager.start_bot(args.port)
	elif args.join != "":
		NetworkManager.join(args.join, args.port)

func _room_changed() -> void:
	if NetworkManager.players.has(multiplayer.get_unique_id()) and not NetworkManager.in_match:
		var automatic: bool = (GameManager.options.qa != "" or GameManager.options.capture != ""
			or GameManager.options.auto_start)
		if automatic or GameManager.options.bot:
			if not NetworkManager.players[multiplayer.get_unique_id()].ready:
				NetworkManager.set_ready(true)
				return
		if NetworkManager.hosted and automatic:
			NetworkManager.start_match()
	if world == null or not multiplayer.is_server():
		return
	for peer_id: int in players.keys():
		if NetworkManager.players.has(peer_id):
			continue
		_ready_peers.erase(peer_id)
		sofa.release_peer(peer_id)
		_actions.erase(peer_id)
		_last_action_time.erase(peer_id)
		_remove(players[peer_id])

func _load_level(id: int) -> void:
	_clear_level()
	level_id = id
	_serial = NetworkManager.match_serial
	_inc = CriticalInch.new()
	_inc.setup(level_id)
	world = MoveLevel.new()
	world.name = "World"
	add_child(world)
	world.build(id, SettingsManager.quality, SettingsManager.reduced)
	world.noise_event.connect(_raise_noise)
	world.set_language(SettingsManager.language)
	sofa = CarrySofa.new()
	sofa.name = "Sofa"
	sofa.transform = world.cargo_spawn
	sofa.setup(multiplayer.is_server())
	add_child(sofa)
	if DisplayServer.get_name() != "headless":
		var shade := CONTACT_SHADOW.new()
		shade.target = sofa
		world.add_child(shade)
	_cargo_center = sofa.center_of_mass
	sofa.grips_changed.connect(_send_grips)
	sofa.impact.connect(_on_impact)
	if multiplayer.is_server():
		spawner.spawn([1, 1, world.spawns[0]])
	NetworkManager.confirm_world_ready()
	level_changed.emit()

func _attach_guest(peer_id: int) -> void:
	if world == null or not multiplayer.is_server() or not NetworkManager.players.has(peer_id):
		return
	_ready_peers[peer_id] = true
	if not players.has(peer_id):
		spawner.spawn([peer_id, 2, world.spawns[1]])
	for player: PlayerFP in players.values():
		player.set_replication_peer(peer_id, true)
	_receive_grips.rpc_id(peer_id, _serial, sofa.held_by)
	_receive_details.rpc_id(peer_id, _serial, world.world_snapshot(), noise, _challenge_for(2), elapsed)
	if result != 0:
		_receive_result.rpc_id(peer_id, _serial, result)

func _new_player(data: Array) -> Node:
	var player := PlayerFP.new()
	var peer_id: int = data[0]
	player.name = "Mover_%d" % peer_id
	player.position = data[2]
	player.rotation.y = -PI / 2.0 if int(data[1]) == 1 else PI / 2.0
	player.configure(peer_id, data[1], peer_id == multiplayer.get_unique_id()
		and (GameManager.options.bot or GameManager.options.qa != "" or GameManager.options.capture != ""))
	return player

func _actor_entered(node: Node) -> void:
	var player := node as PlayerFP
	if player == null:
		return
	players[player.owner_peer_id] = player
	if player.owner_peer_id == multiplayer.get_unique_id():
		local_player = player
	if multiplayer.is_server():
		player.action_requested.connect(_queue_action)
	_apply_player_settings.call_deferred()
	_bind_bot.call_deferred()

func _actor_exiting(node: Node) -> void:
	var player := node as PlayerFP
	if player == null:
		return
	if players.get(player.owner_peer_id) == player:
		players.erase(player.owner_peer_id)
	if player == local_player:
		local_player = null
	bot = null

func _bind_bot() -> void:
	if not GameManager.options.bot or sofa == null or local_player == null or players.size() != 2:
		return
	var teammate := _teammate(local_player.owner_peer_id)
	if is_instance_valid(teammate):
		bot = CarryBot.new()
		bot.bind(local_player, sofa, teammate)

func _teammate(peer_id: int) -> PlayerFP:
	for id: int in players:
		if id != peer_id:
			return players[id]
	return null

func _clear_level() -> void:
	if _sound != null:
		_sound.stop()
		_sound.stream = null
	for actor: Node in actors.get_children():
		# A connected guest receives the authoritative despawn from the spawner.
		if multiplayer.is_server():
			_remove(actor)
	local_player = null
	players.clear()
	_ready_peers.clear()
	_actions.clear()
	_last_action_time.clear()
	bot = null
	_remove(sofa)
	_remove(world)
	sofa = null
	world = null
	_visual_damage = 0.0
	level_id = -1
	result = 0
	noise = 0.0
	_goal_time = 0.0
	_paused = false
	_was_two = false
	elapsed = 0.0
	notice = ""
	notice_time = 0
	challenge_state = [-1, 0.0, 0.0, 1, 0.0]
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	level_changed.emit()

func _remove(node: Node) -> void:
	if is_instance_valid(node):
		node.get_parent().remove_child(node)
		node.queue_free()

func pause_input(value: bool) -> void:
	_paused = value
	_apply_player_settings()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if value else Input.MOUSE_MODE_CAPTURED

func _apply_player_settings() -> void:
	if is_instance_valid(local_player):
		local_player.apply_settings(SettingsManager.sensitivity, SettingsManager.fov)
		local_player.set_input_enabled(not _paused)
	if world != null:
		world.set_language(SettingsManager.language)

func _queue_action(peer_id: int, action: StringName) -> void:
	if _actions.has(peer_id) or not players.has(peer_id):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_action_time.get(peer_id, -150)) < 115:
		return
	_last_action_time[peer_id] = now
	_actions[peer_id] = action

func _physics_process(delta: float) -> void:
	if world == null or sofa == null:
		return
	if result == 0:
		elapsed += delta
	if bot != null and result == 0:
		bot.update(delta)
	for player: PlayerFP in players.values():
		var grip := sofa.grip_for(player.owner_peer_id)
		player.set_carry_view(sofa.world_grip(grip) if grip >= 0 else null)
		player.set_visual_tension(sofa.tension if grip >= 0 else 0.0)
		if grip >= 0 and sofa.damage - _visual_damage >= 2.0:
			player.react_visual(&"impact", clampf((sofa.damage - _visual_damage) / 8.0, 0.25, 1.0))
	_visual_damage = sofa.damage
	notice_time = maxf(0.0, notice_time - delta)
	if not multiplayer.is_server():
		return
	if result == 0:
		_process_actions()
		sofa.simulate_grips(players, delta)
		_monitor_delivery(delta)
		if level_id > 0 and result == 0:
			_tick_challenge(delta)
	_actions.clear()
	_broadcast_state(delta)

func _process_actions() -> void:
	for peer_id: int in _actions:
		var player: PlayerFP = players.get(peer_id)
		if player == null:
			continue
		var action: StringName = _actions[peer_id]
		if action == &"interact":
			if not _inc.press(player.character_slot):
				if not world.interact(player) and sofa.grip_for(peer_id) >= 0:
					if bot != null:
						bot.command(&"follow")
					command_bot(&"follow")
			continue
		if sofa.handle_action(player, action) and action == &"grab":
			_play(LIFT_SOUND, -12.0)

func _monitor_delivery(delta: float) -> void:
	var two := sofa.held_by[0] != 0 and sofa.held_by[1] != 0
	_was_two = _was_two or two
	if (world.in_goal(sofa.global_position) and _was_two and players.size() == 2
		and sofa.linear_velocity.length() < 1.1 and sofa.held_by == [0, 0]):
		_goal_time += delta
		if _goal_time >= 0.65:
			_finish(1)
	else:
		_goal_time = 0.0
	if sofa.damage >= 100.0:
		_finish(-2)
	if level_id == 3:
		noise = move_toward(noise, 0.0, delta * 0.040)
		for player: PlayerFP in players.values():
			var planar_speed := Vector2(player.velocity.x, player.velocity.z).length()
			if planar_speed > 3.4:
				_raise_noise(delta * 0.055)
		if noise >= 1.0:
			world.set_cat_awake(true)
			_finish(-1)

func _tick_challenge(delta: float) -> void:
	var two := sofa.held_by[0] != 0 and sofa.held_by[1] != 0
	var height_delta := 0.0
	if two and players.has(sofa.held_by[0]) and players.has(sofa.held_by[1]):
		height_delta = absf(players[sofa.held_by[0]].carry_height - players[sofa.held_by[1]].carry_height)
	var incline := acos(clampf(absf(sofa.global_basis.y.dot(Vector3.UP)), 0.0, 1.0))
	var outcome := _inc.step(delta, two, incline,
		sofa.linear_velocity.length(), height_delta, sofa.tension)
	var load_target := _cargo_center
	if two and _inc.kind == CriticalInch.WEIGHT:
		load_target.x += -0.24 if _inc.clue_slot == 1 else 0.24
	sofa.center_of_mass = sofa.center_of_mass.lerp(load_target, minf(delta * 3.2, 1.0))
	challenge_state = _challenge_for(1)
	if outcome != 0:
		if outcome < 0:
			sofa.apply_central_impulse(Vector3.UP * 5.0)
			sofa.damage = minf(100.0, sofa.damage + 4.0)
			_raise_noise(0.18)
		_set_notice(outcome)
		for peer_id: int in _ready_peers:
			_receive_notice.rpc_id(peer_id, _serial, outcome)
	if GameManager.options.bot and local_player != null:
		_help_bot_challenge()

func _help_bot_challenge() -> void:
	if (int(challenge_state[0]) == CriticalInch.TIMING
		and int(challenge_state[3]) == local_player.character_slot
		and absf(float(challenge_state[1]) - 1.5) < 0.17):
		local_player.request_action(&"interact")

func _challenge_for(slot: int) -> Array:
	var state := _inc.snapshot()
	if int(state[3]) != slot:
		state[3] = 0
	return state

func command_bot(action: StringName) -> void:
	if not NetworkManager.hosted or not GameManager.has_bot:
		return
	for peer_id: int in _ready_peers:
		_receive_bot_command.rpc_id(peer_id, action)

func _raise_noise(amount: float) -> void:
	if level_id == 3 and multiplayer.is_server() and result == 0:
		noise = clampf(noise + amount, 0.0, 1.2)

func _on_impact(strength: float) -> void:
	_raise_noise(clampf(strength * 0.025, 0.0, 0.39))
	if strength > 2.4:
		_play(BUMP_SOUND, -12.0)

func _broadcast_state(delta: float) -> void:
	_snapshot_clock += delta
	_info_clock += delta
	if _snapshot_clock >= SNAPSHOT_INTERVAL:
		_snapshot_clock = fmod(_snapshot_clock, SNAPSHOT_INTERVAL)
		var snapshot := sofa.make_snapshot()
		for peer_id: int in _ready_peers:
			_receive_sofa.rpc_id(peer_id, _serial, snapshot)
	if _info_clock >= INFO_INTERVAL:
		_info_clock = fmod(_info_clock, INFO_INTERVAL)
		var snapshot := world.world_snapshot()
		for peer_id: int in _ready_peers:
			_receive_details.rpc_id(peer_id, _serial, snapshot, noise, _challenge_for(2), elapsed)

func _send_grips() -> void:
	if not multiplayer.is_server():
		return
	for peer_id: int in _ready_peers:
		_receive_grips.rpc_id(peer_id, _serial, sofa.held_by)

func _finish(code: int) -> void:
	if result != 0:
		return
	for peer_id: int in players:
		sofa.release_peer(peer_id)
	_set_result(code)
	for peer_id: int in _ready_peers:
		_receive_result.rpc_id(peer_id, _serial, code)

func _set_result(code: int) -> void:
	result = code
	for player: PlayerFP in players.values():
		player.react_visual(&"dance" if code == 1 else &"panic")
	if code == 1:
		GameManager.record_delivery(level_id)
	if code == -1:
		world.set_cat_awake(true)
		_play(MEOW_SOUND, -6.0)
		await get_tree().create_timer(0.20).timeout
		if result == code:
			_play(SCARE_SOUND, -9.0)
	else:
		_play(CLEAR_SOUND if code == 1 else BUMP_SOUND, -6.0)
	if result == code:
		result_changed.emit()

func _set_notice(code: int) -> void:
	if code < 0:
		for player: PlayerFP in players.values():
			player.react_visual(&"stumble", 0.65)
	notice = (SettingsManager.text_for("Сработались!", "In sync!") if code > 0
		else SettingsManager.text_for("Ой. Всего сантиметр…", "Oops. Just an inch…"))
	notice_time = 2.3
	_play(CLINK_SOUND if code > 0 else BUMP_SOUND, -10.0)

func _play(stream: AudioStream, volume_db: float) -> void:
	if presentation_muted or DisplayServer.get_name() == "headless":
		return
	_sound.stream = stream
	_sound.volume_db = volume_db
	_sound.play()

@rpc("authority", "call_remote", "unreliable_ordered")
func _receive_sofa(serial: int, snapshot: Array) -> void:
	if sofa != null and serial == _serial:
		sofa.apply_snapshot(snapshot)

@rpc("authority", "call_remote", "unreliable_ordered", 1)
func _receive_details(serial: int, snapshot: Array, meter: float, challenge: Array, host_elapsed: float) -> void:
	if world != null and serial == _serial:
		world.apply_world_snapshot(snapshot)
		noise = meter
		challenge_state = challenge
		elapsed = host_elapsed
		if bot != null:
			_help_bot_challenge()

@rpc("authority", "call_remote", "reliable")
func _receive_grips(serial: int, holders: Array) -> void:
	if sofa != null and serial == _serial:
		if (sofa.held_by[0] != holders[0] and holders[0] != 0
			or sofa.held_by[1] != holders[1] and holders[1] != 0):
			_play(LIFT_SOUND, -12.0)
		sofa.apply_grips(holders)

@rpc("authority", "call_remote", "reliable")
func _receive_result(serial: int, code: int) -> void:
	if world != null and serial == _serial:
		_set_result(code)

@rpc("authority", "call_remote", "reliable")
func _receive_notice(serial: int, code: int) -> void:
	if world != null and serial == _serial:
		_set_notice(code)

@rpc("authority", "call_remote", "reliable")
func _receive_bot_command(action: StringName) -> void:
	if bot != null:
		bot.command(action)
