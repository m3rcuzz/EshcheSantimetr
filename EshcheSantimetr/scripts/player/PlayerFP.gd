class_name PlayerFP
extends CharacterBody3D
## The host runs the character controller. Clients send input, apply mouse look
## immediately and render interpolated positions from the host.

signal action_requested(peer_id: int, action: StringName)

const PlayerArt := preload("res://scripts/player/PlayerArt.gd")
const NetworkRoom := preload("res://autoload/NetworkManager.gd")
const MOVE_SPEED := 3.2
const SPRINT_SPEED := 5.2
const CROUCH_SPEED := 1.65
const CARRY_SPEED := 2.45
const GRAVITY := 18.0
const JUMP_SPEED := 5.2
const EYE_HEIGHT := 1.6
const CAPSULE_HEIGHT := 1.8
const CROUCH_HEIGHT := 1.22
const CROUCH_EYES := 1.04
const NET_INPUT_INTERVAL := 1.0 / 30.0
const NET_STATE_INTERVAL := 1.0 / 25.0
const INPUT_TIMEOUT_MS := 350
const SERVER_ID := 1
const PLAYER_LAYER := 2
const GEOMETRY_MASK := 1 | 4 | 8
const ACTIONS: Array[StringName] = [&"interact", &"grab", &"release", &"regrip"]

@export var net_state := PackedFloat32Array()

var owner_peer_id: int = SERVER_ID
var character_slot: int = 1
var is_local: bool = false
var head := Node3D.new()
var camera := Camera3D.new()
var interaction_ray := RayCast3D.new()
var input_axis := Vector2.ZERO
var carry_height := 0.0

var _automated := false
var _input_enabled := true
var _sensitivity := 0.0025
var _aim_yaw := 0.0
var _aim_pitch := 0.0
var _sprint := false
var _crouch := false
var _is_crouched := false
var _queued_jump := false
var _jump_serial := 0
var _last_input_ms := 0
var _last_action_ms := -1000
var _send_clock := NET_INPUT_INTERVAL
var _state_clock := NET_STATE_INTERVAL
var _carry_target: Variant = null
var _capsule := CapsuleShape3D.new()
var _collider := CollisionShape3D.new()
var _stand_probe := ShapeCast3D.new()
var _model := PlayerArt.new()
var _synchronizer := MultiplayerSynchronizer.new()
var _room: NetworkRoom
var _network_target := Vector3.ZERO
var _network_yaw := 0.0
var _network_pitch := 0.0
var _network_seen := false
var _network_floor := true
var _visual_velocity := Vector3.ZERO
var _visual_peak_speed := 0.0
var _visual_impact_cooldown := 0.0


func configure(peer_id: int, slot: int, automated: bool = false) -> void:
	owner_peer_id = peer_id
	character_slot = slot
	_automated = automated
	_build_controller()
	_build_network_component()


func _ready() -> void:
	_room = get_node_or_null("/root/NetworkManager") as NetworkRoom
	is_local = multiplayer.get_unique_id() == owner_peer_id
	_aim_yaw = rotation.y
	_aim_pitch = head.rotation.x
	_network_target = position
	_model.set_first_person(is_local)
	if is_local:
		camera.make_current()
	else:
		camera.clear_current(false)
	if not multiplayer.is_server():
		_synchronizer.synchronized.connect(_receive_network_state)
	elif _room != null:
		_room.register_actor(owner_peer_id, self)


func _exit_tree() -> void:
	if is_instance_valid(_room):
		_room.unregister_actor(owner_peer_id, self)


func apply_settings(sensitivity: float, fov: float) -> void:
	_sensitivity = clampf(sensitivity, 0.00025, 0.02)
	camera.fov = clampf(fov, 55.0, 110.0)


func set_input_enabled(value: bool) -> void:
	_input_enabled = value
	if is_local and not value:
		input_axis = Vector2.ZERO
		carry_height = 0.0
		_sprint = false
		_crouch = false
		_queued_jump = false


func set_replication_peer(peer_id: int, visible: bool) -> void:
	_synchronizer.set_visibility_for(peer_id, visible)


func looking_direction() -> Vector3:
	return -head.global_basis.z


func set_carry_view(target: Variant) -> void:
	_carry_target = target


func react_visual(action: StringName, strength: float = 1.0, side: float = 1.0) -> void:
	_model.react(action, strength, side)


func set_visual_tension(value: float) -> void:
	_model.set_carry_tension(value)


func set_automation(axis: Vector2, look_target: Vector3, raised: bool = false,
		lowered: bool = false, jump: bool = false) -> void:
	if not is_local or not _automated or not _input_enabled:
		return
	input_axis = axis.limit_length()
	var direction := look_target - head.global_position
	if direction.length_squared() > 0.0001:
		_aim_yaw = atan2(-direction.x, -direction.z)
		_aim_pitch = clampf(atan2(direction.y, Vector2(direction.x, direction.z).length()), -1.3, 1.3)
		_apply_aim(_aim_yaw, _aim_pitch)
	carry_height = float(int(raised) - int(lowered))
	if jump:
		_queue_jump()


func request_action(action: StringName) -> void:
	if not is_inside_tree() or not is_local or not _input_enabled or not ACTIONS.has(action):
		return
	if multiplayer.is_server():
		_emit_action(action)
	elif _room != null:
		_room.send_player_action(action, _aim_yaw, _aim_pitch)


func _unhandled_input(event: InputEvent) -> void:
	if not _reads_keyboard():
		return
	if event is InputEventMouseMotion:
		_aim_yaw = wrapf(_aim_yaw - event.screen_relative.x * _sensitivity, -PI, PI)
		_aim_pitch = clampf(_aim_pitch - event.screen_relative.y * _sensitivity, -1.3, 1.3)
		_apply_aim(_aim_yaw, _aim_pitch)
		return
	for action in ACTIONS:
		if event.is_action_pressed(action):
			request_action(action)
			get_viewport().set_input_as_handled()
			return


func _physics_process(delta: float) -> void:
	if not multiplayer.has_multiplayer_peer():
		return
	if is_local:
		_poll_local_input()
	if multiplayer.is_server():
		_simulate(delta)
		_state_clock += delta
		if _state_clock >= NET_STATE_INTERVAL:
			_state_clock = fmod(_state_clock, NET_STATE_INTERVAL)
			_record_network_state()
		return
	if is_local and _room != null:
		_send_clock += delta
		if _send_clock >= NET_INPUT_INTERVAL:
			_send_clock = fmod(_send_clock, NET_INPUT_INTERVAL)
			_room.send_player_input(input_axis, _aim_yaw, _aim_pitch,
					_sprint, _crouch, carry_height, _jump_serial)
	_interpolate_network_state(delta)


func _process(delta: float) -> void:
	var authority := multiplayer.is_server()
	var on_floor := is_on_floor() if authority else _network_floor
	var current_velocity := velocity if authority else _visual_velocity
	var planar_speed := Vector2(current_velocity.x, current_velocity.z).length()
	_visual_peak_speed = maxf(planar_speed, _visual_peak_speed - delta * 8.0)
	_visual_impact_cooldown = maxf(0.0, _visual_impact_cooldown - delta)
	if (authority and on_floor and _visual_peak_speed > 2.45 and planar_speed < 1.16
			and input_axis.length_squared() > 0.31 and _visual_impact_cooldown == 0.0):
		var contact := get_last_slide_collision()
		if contact != null and absf(contact.get_normal().y) < 0.35:
			_visual_impact_cooldown = 0.79
			react_visual(&"impact", clampf(_visual_peak_speed / 5.2, 0.40, 1.0))
	_model.pose(planar_speed, head.rotation.x, _is_crouched, on_floor,
			current_velocity.y, _carry_target, delta)


func _reads_keyboard() -> bool:
	return is_local and not _automated and _input_enabled \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func _poll_local_input() -> void:
	if _automated:
		return
	if not _reads_keyboard():
		input_axis = Vector2.ZERO
		_sprint = false
		_crouch = false
		carry_height = 0.0
		return
	input_axis = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	_sprint = Input.is_action_pressed(&"sprint")
	_crouch = Input.is_action_pressed(&"crouch")
	carry_height = float(int(_sprint) - int(_crouch)) if _carry_target != null else 0.0
	if Input.is_action_just_pressed(&"jump"):
		_queue_jump()


func _queue_jump() -> void:
	_jump_serial += 1
	if multiplayer.is_server():
		_queued_jump = true


func receive_peer_input(axis: Vector2, yaw: float, pitch: float, wants_sprint: bool,
		wants_crouch: bool, height: float, jump_serial: int) -> void:
	if not is_inside_tree() or multiplayer == null or not multiplayer.is_server():
		return
	if not axis.is_finite() or not is_finite(yaw) or not is_finite(pitch) or not is_finite(height):
		return
	input_axis = axis.limit_length()
	_aim_yaw = wrapf(yaw, -PI, PI)
	_aim_pitch = clampf(pitch, -1.3, 1.3)
	_sprint = wants_sprint
	_crouch = wants_crouch
	carry_height = clampf(height, -1.0, 1.0)
	if jump_serial > _jump_serial:
		_jump_serial = jump_serial
		_queued_jump = true
	_last_input_ms = Time.get_ticks_msec()


func receive_peer_action(action: StringName, yaw: float, pitch: float) -> void:
	if not is_inside_tree() or multiplayer == null or not multiplayer.is_server():
		return
	if not ACTIONS.has(action) or not is_finite(yaw) or not is_finite(pitch):
		return
	_aim_yaw = wrapf(yaw, -PI, PI)
	_aim_pitch = clampf(pitch, -1.3, 1.3)
	_apply_aim(_aim_yaw, _aim_pitch)
	_emit_action(action)


func _emit_action(action: StringName) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_action_ms < 65:
		return
	_last_action_ms = now
	interaction_ray.force_raycast_update()
	action_requested.emit(owner_peer_id, action)


func _simulate(delta: float) -> void:
	if not is_local and Time.get_ticks_msec() - _last_input_ms > INPUT_TIMEOUT_MS:
		input_axis = Vector2.ZERO
		_sprint = false
		_crouch = false
		carry_height = 0.0
		_queued_jump = false
	_apply_aim(_aim_yaw, _aim_pitch)
	_update_stance()
	_update_eye_height(delta)
	var speed := MOVE_SPEED
	if _carry_target != null:
		speed = CARRY_SPEED
	elif _is_crouched:
		speed = CROUCH_SPEED
	elif _sprint:
		speed = SPRINT_SPEED
	var direction := global_basis * Vector3(input_axis.x, 0.0, input_axis.y)
	velocity.x = direction.x * speed
	velocity.z = direction.z * speed
	if is_on_floor():
		velocity.y = JUMP_SPEED if _queued_jump and not _is_crouched else 0.0
	else:
		velocity.y -= GRAVITY * delta
	_queued_jump = false
	move_and_slide()


func _update_stance() -> void:
	var wants_crouch := _crouch and _carry_target == null
	if wants_crouch == _is_crouched:
		return
	if not wants_crouch:
		_stand_probe.force_shapecast_update()
		if _stand_probe.is_colliding():
			return
	_set_crouched(wants_crouch)


func _set_crouched(value: bool) -> void:
	_is_crouched = value
	_capsule.height = CROUCH_HEIGHT if value else CAPSULE_HEIGHT
	_collider.position.y = _capsule.height * 0.5


func _apply_aim(yaw: float, pitch: float) -> void:
	rotation.y = yaw
	head.rotation.x = pitch


func _record_network_state() -> void:
	net_state = PackedFloat32Array([
		position.x, position.y, position.z, _aim_yaw, _aim_pitch,
		velocity.x, velocity.y, velocity.z, float(int(_is_crouched)), float(int(is_on_floor())),
		carry_height
	])


func _receive_network_state() -> void:
	if net_state.size() != 11:
		return
	_network_target = Vector3(net_state[0], net_state[1], net_state[2])
	_network_yaw = net_state[3]
	_network_pitch = net_state[4]
	_visual_velocity = Vector3(net_state[5], net_state[6], net_state[7])
	_network_floor = net_state[9] > 0.5
	if not is_local:
		carry_height = net_state[10]
	if _is_crouched != (net_state[8] > 0.5):
		_set_crouched(net_state[8] > 0.5)
	if not _network_seen:
		_network_seen = true
		position = _network_target


func _interpolate_network_state(delta: float) -> void:
	_update_eye_height(delta)
	if not _network_seen:
		return
	var blend := 1.0 - exp(-21.0 * delta)
	position = _network_target if position.distance_squared_to(_network_target) > 16.0 \
			else position.lerp(_network_target, blend)
	if not is_local:
		_apply_aim(lerp_angle(rotation.y, _network_yaw, blend),
				lerpf(head.rotation.x, _network_pitch, blend))


func _update_eye_height(delta: float) -> void:
	var target := CROUCH_EYES if _is_crouched else EYE_HEIGHT
	head.position.y = lerpf(head.position.y, target, 1.0 - exp(-18.0 * delta))


func _build_controller() -> void:
	collision_layer = PLAYER_LAYER
	collision_mask = GEOMETRY_MASK
	floor_snap_length = 0.27
	floor_constant_speed = true
	_collider.name = "CollisionShape3D"
	_capsule.radius = 0.35
	_capsule.height = CAPSULE_HEIGHT
	_collider.shape = _capsule
	_collider.position.y = CAPSULE_HEIGHT * 0.5
	add_child(_collider)
	_stand_probe.name = "StandClearance"
	var clearance := CapsuleShape3D.new()
	clearance.radius = 0.31
	clearance.height = 0.66
	_stand_probe.shape = clearance
	_stand_probe.position.y = CAPSULE_HEIGHT - clearance.height * 0.5
	_stand_probe.target_position = Vector3.ZERO
	_stand_probe.enabled = false
	_stand_probe.collision_mask = GEOMETRY_MASK
	add_child(_stand_probe)
	head.name = "Head"
	head.position.y = EYE_HEIGHT
	add_child(head)
	camera.name = "Camera3D"
	camera.fov = 75.0
	camera.near = 0.05
	camera.cull_mask = 0xFFFFF & ~(1 << character_slot)
	head.add_child(camera)
	interaction_ray.name = "InteractionRayCast"
	interaction_ray.target_position = Vector3(0, 0, -3.2)
	interaction_ray.collision_mask = GEOMETRY_MASK
	head.add_child(interaction_ray)
	_model.name = "PlayerModel"
	_model.build(character_slot, head)
	add_child(_model)


func _build_network_component() -> void:
	_synchronizer.name = "NetworkComponent"
	_synchronizer.public_visibility = false
	_synchronizer.replication_interval = NET_STATE_INTERVAL
	var replication := SceneReplicationConfig.new()
	var property := NodePath(".:net_state")
	replication.add_property(property)
	replication.property_set_spawn(property, false)
	replication.property_set_replication_mode(property, SceneReplicationConfig.REPLICATION_MODE_ALWAYS)
	_synchronizer.replication_config = replication
	add_child(_synchronizer)
