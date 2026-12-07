class_name CarryBot
extends RefCounted

const SENSE_LAYERS := 1 | 8
const NORMAL_REACH := 0.88
const FORMATION_SPACING := 3.87

var _local: PlayerFP
var _sofa: CarrySofa
var _partner: PlayerFP
var _active := true
var _stay := false
var _height_override := 0.0
var _height_override_time := 0.0
var _next_grab := 0.0
var _partner_previous := Vector3.ZERO
var _partner_velocity := Vector3.ZERO
var _avoid_side := 1.0
var _partner_release_time := 0.0
var _formation_axis := Vector3.ZERO
var _obstructed_time := 0.0


func bind(local: PlayerFP, sofa: CarrySofa, partner: PlayerFP) -> void:
	_local = local
	_sofa = sofa
	_partner = partner
	_partner_previous = partner.global_position
	_partner_velocity = Vector3.ZERO
	_partner_release_time = 0.0
	_formation_axis = Vector3.ZERO
	_obstructed_time = 0.0
	_next_grab = 0.35


func command(action: StringName) -> void:
	if not is_instance_valid(_local):
		return
	match action:
		&"follow", &"grab":
			_active = true
			_stay = false
		&"hold":
			_stay = true
		&"release", &"drop":
			_active = false
			_local.request_action(&"release")
		&"raise", &"lower", &"neutral":
			_height_override = float(action == &"raise") - float(action == &"lower")
			_height_override_time = 3.5
		&"regrip", &"interact":
			_local.request_action(action)


func update(delta: float) -> void:
	if not is_instance_valid(_local) or not is_instance_valid(_sofa) or not is_instance_valid(_partner):
		return
	_next_grab = maxf(0.0, _next_grab - delta)
	_height_override_time = maxf(0.0, _height_override_time - delta)
	var partner_movement := (_partner.global_position - _partner_previous) / maxf(delta, 0.001)
	partner_movement.y = 0.0
	_partner_velocity = _partner_velocity.lerp(partner_movement.limit_length(4.0), 1.0 - exp(-7.0 * delta))
	_partner_previous = _partner.global_position
	var our_grip := _sofa.grip_for(_local.owner_peer_id)
	var partner_grip := _sofa.grip_for(_partner.owner_peer_id)
	var other_end := 1 - partner_grip if partner_grip >= 0 else int(_local.character_slot == 2)
	var grip_index := our_grip if our_grip >= 0 else other_end
	var grip := _sofa.world_grip(grip_index)
	if not _active or _stay:
		_send_input(Vector3.ZERO, grip, 0.0)
		return

	if our_grip >= 0 and partner_grip < 0:
		_partner_release_time += delta
		_send_input(Vector3.ZERO, grip, -1.0)
		if _partner_release_time > 0.45:
			_local.request_action(&"release")
			_partner_release_time = 0.0
			_next_grab = 0.50
		return
	_partner_release_time = 0.0

	var outward := grip - _sofa.global_position
	outward.y = 0.0
	outward = outward.normalized()
	var station := grip + outward * NORMAL_REACH
	var follow_velocity := Vector3.ZERO
	if our_grip >= 0:
		if _formation_axis == Vector3.ZERO:
			_formation_axis = outward
		var formation := _partner.global_position + _formation_axis * FORMATION_SPACING - station
		formation.y = 0.0
		station += formation.limit_length(0.82) * 0.88
		follow_velocity = _partner_velocity * 0.91
	else:
		_formation_axis = Vector3.ZERO
		_obstructed_time = 0.0
	var move := station - _local.global_position
	move.y = 0.0
	var desired := Vector3.ZERO
	var velocity := move * 3.0 + follow_velocity
	if velocity.length_squared() > 0.063:
		var direction := velocity.normalized()
		var clear := _route_clear(direction, 0.68)
		if our_grip >= 0 and not clear:
			_obstructed_time += delta
			if _obstructed_time > 0.28 and _partner_velocity.length_squared() > 0.35:
				var yaw := _formation_axis.signed_angle_to(-_partner_velocity.normalized(), Vector3.UP)
				_formation_axis = _formation_axis.rotated(Vector3.UP, clampf(yaw, -1.75 * delta, 1.75 * delta))
		else:
			_obstructed_time = move_toward(_obstructed_time, 0.0, delta * 1.7)
		var speed := PlayerFP.CARRY_SPEED if our_grip >= 0 else PlayerFP.MOVE_SPEED
		desired = (direction if clear else _steer_around(direction)) * minf(1.0, velocity.length() / speed)
	var height := 0.0
	if our_grip >= 0:
		height = _partner.carry_height * 0.75
		if _height_override_time > 0.0:
			height = _height_override
		elif _sofa.tension > 0.50 and _partner.global_position.y > _local.global_position.y + 0.22:
			height = 1.0
	_send_input(desired, grip, height)
	var close := _local.head.global_position.distance_squared_to(grip) < 3.3
	if our_grip < 0 and partner_grip >= 0 and close and _next_grab == 0.0:
		_local.request_action(&"grab")
		_next_grab = 0.68


func _steer_around(direction: Vector3) -> Vector3:
	for angle in [0.61, -0.61, 1.20, -1.20]:
		var alternate := direction.rotated(Vector3.UP, float(angle) * _avoid_side)
		if _route_clear(alternate, 0.67):
			if angle < 0.0:
				_avoid_side = -_avoid_side
			return alternate * 0.80
	return Vector3.ZERO


func _route_clear(direction: Vector3, distance: float) -> bool:
	var base := _local.global_position + Vector3.UP * 0.39
	var space := _local.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(base, base + direction * distance, SENSE_LAYERS)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return true
	var normal: Vector3 = hit["normal"]
	return normal.y > 0.61


func _send_input(world_direction: Vector3, look_target: Vector3, height: float) -> void:
	var forward := look_target - _local.global_position
	forward.y = 0.0
	forward = forward.normalized()
	var right := forward.cross(Vector3.UP)
	var input := Vector2(world_direction.dot(right), -world_direction.dot(forward)).limit_length()
	_local.set_automation(input, look_target, height >= 0.45, height <= -0.45)
