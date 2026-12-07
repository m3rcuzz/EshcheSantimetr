class_name CarrySofa
extends RigidBody3D

signal grips_changed
signal impact(strength: float)

const GRIPS := [Vector3(-1.08, -0.035, 0.045), Vector3(1.08, -0.035, 0.045)]
const WORLD_LAYERS := 1 | 8
const CARGO_LAYER := 4
const GRAB_RANGE := 2.10
const SPRING_RATE := 415.0
const SPRING_DAMPING := 78.0
const MAX_GRIP_FORCE := 570.0
const SOFA_MASS := 24.0

var held_by: Array[int] = [0, 0]
var damage := 0.0
var tension := 0.0
var speed := 0.0

var _server := true
var _strain_time := [0.0, 0.0]
var _grip_occluded := [false, false]
var _reach_check_timer := 0.0
var _close_grip := [false, false]
var _impact_cooldown := 0.0
var _last_physics_speed := 0.0
var _replica_transform := Transform3D.IDENTITY
var _has_snapshot := false


func setup(authoritative: bool) -> void:
	_server = authoritative
	collision_layer = CARGO_LAYER
	collision_mask = WORLD_LAYERS if _server else 0
	freeze_mode = FREEZE_MODE_STATIC
	freeze = not _server
	mass = SOFA_MASS
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = Vector3(0, -0.13, GRIPS[0].z)
	continuous_cd = _server
	contact_monitor = _server
	max_contacts_reported = 8 if _server else 0
	linear_damp = 0.32
	angular_damp = 0.95
	var upholstery := PhysicsMaterial.new()
	upholstery.friction = 0.56
	upholstery.bounce = 0.045
	physics_material_override = upholstery


func _ready() -> void:
	_build_collision()
	SofaModel.build(self)


func world_grip(index: int) -> Vector3:
	return to_global(GRIPS[index])


func grip_for(peer_id: int) -> int:
	return held_by.find(peer_id) if peer_id > 0 else -1


func handle_action(player: PlayerFP, action: StringName) -> bool:
	if not _server or not is_instance_valid(player) or not player.is_inside_tree() or player.owner_peer_id <= 0:
		return false
	var peer_id := player.owner_peer_id
	var held := grip_for(peer_id)
	if action == &"release" or (action == &"grab" and held >= 0):
		if held < 0:
			return false
		release_peer(peer_id)
		return true
	if action == &"regrip" and held >= 0:
		var other := 1 - held
		if held_by[other] == 0 and _can_reach(player, other):
			_set_grip(held, 0)
			_set_grip(other, peer_id)
			grips_changed.emit()
		else:
			_close_grip[held] = not _close_grip[held]
		return true
	if action != &"grab" or held >= 0 or damage >= 100.0:
		return false
	var nearest := 0
	if player.global_position.distance_squared_to(world_grip(1)) < player.global_position.distance_squared_to(world_grip(0)):
		nearest = 1
	for index in [nearest, 1 - nearest]:
		if held_by[index] == 0 and _can_reach(player, index):
			_set_grip(index, peer_id)
			sleeping = false
			grips_changed.emit()
			return true
	return false


func release_peer(peer_id: int) -> void:
	var index := grip_for(peer_id)
	if not _server or index < 0:
		return
	_set_grip(index, 0)
	grips_changed.emit()


func simulate_grips(players: Dictionary, delta: float) -> void:
	if not _server:
		return
	var grab_count := int(held_by[0] != 0) + int(held_by[1] != 0)
	var peak_strain := 0.0
	_reach_check_timer -= delta
	var check_reach := _reach_check_timer <= 0.0
	if check_reach:
		_reach_check_timer = 0.09
	for index in held_by.size():
		var peer_id := held_by[index]
		if peer_id == 0:
			continue
		var player := players.get(peer_id) as PlayerFP
		if not is_instance_valid(player) or damage >= 100.0:
			release_peer(peer_id)
			continue
		var grip := world_grip(index)
		var offset := grip - global_position
		var displacement := _carry_target(player, grip, index, grab_count) - grip
		var stretch := displacement.length()
		var blocked_reach := player.global_position.distance_squared_to(grip) > 5.3
		if check_reach:
			_grip_occluded[index] = not _line_clear(player.head.global_position, grip, 1)
		if stretch > 1.24 or blocked_reach or _grip_occluded[index]:
			_strain_time[index] += delta
			if _strain_time[index] > 0.32:
				release_peer(peer_id)
				continue
		else:
			_strain_time[index] = move_toward(_strain_time[index], 0.0, delta * 2.0)
		var grip_velocity := linear_velocity + angular_velocity.cross(grip - to_global(center_of_mass))
		var carrier_velocity := Vector3(player.velocity.x, player.velocity.y * 0.40, player.velocity.z)
		var support := Vector3.UP * 118.0 if grab_count == 2 else Vector3.UP * 72.0
		var force := displacement * SPRING_RATE + (carrier_velocity - grip_velocity) * SPRING_DAMPING + support
		apply_force(force.limit_length(MAX_GRIP_FORCE), offset)
		peak_strain = maxf(peak_strain, clampf((stretch - 0.14) / 1.1, 0.0, 1.0))
	if grab_count > 0:
		_stabilize_roll()
	tension = lerpf(tension, peak_strain, 1.0 - exp(-10.0 * delta))


func make_snapshot() -> Array:
	return [global_transform, linear_velocity, angular_velocity, damage, tension]


func apply_snapshot(snapshot: Array) -> void:
	if _server or snapshot.size() != 5:
		return
	_replica_transform = snapshot[0]
	var movement: Vector3 = snapshot[1]
	speed = movement.length()
	damage = snapshot[3]
	tension = snapshot[4]
	if not _has_snapshot or global_position.distance_squared_to(_replica_transform.origin) > 9.0:
		global_transform = _replica_transform
		reset_physics_interpolation()
	_has_snapshot = true


func apply_grips(holders: Array) -> void:
	if _server or holders.size() != 2 or (held_by[0] == holders[0] and held_by[1] == holders[1]):
		return
	held_by.assign(holders)
	grips_changed.emit()


func _set_grip(index: int, peer_id: int) -> void:
	held_by[index] = peer_id
	_strain_time[index] = 0.0
	_grip_occluded[index] = false
	_close_grip[index] = false


func _can_reach(player: PlayerFP, index: int) -> bool:
	var eye := player.head.global_position
	var grip := world_grip(index)
	var reach := grip - eye
	if reach.length_squared() > GRAB_RANGE * GRAB_RANGE or player.looking_direction().dot(reach.normalized()) < 0.30:
		return false
	return _line_clear(eye, grip, WORLD_LAYERS)


func _line_clear(from: Vector3, to: Vector3, layers: int) -> bool:
	var ray := PhysicsRayQueryParameters3D.create(from, to, layers)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _carry_target(player: PlayerFP, grip: Vector3, index: int, grab_count: int) -> Vector3:
	var carrier := player.global_position
	var forward := player.looking_direction()
	forward.y = 0.0
	forward = forward.normalized()
	var toward_grip := grip - carrier
	toward_grip.y = 0.0
	var direction := toward_grip.normalized().lerp(forward, 0.16).normalized()
	if toward_grip.length_squared() < 0.015:
		direction = forward
	var reach := 0.68 if _close_grip[index] else 0.86
	var target := carrier + direction * reach
	var base_height := 1.01 if grab_count == 2 else 0.88
	target.y += base_height + player.carry_height * 0.48
	return target


func _stabilize_roll() -> void:
	# The long axis is free to pitch with the two hands. Dampen only crosswise roll.
	var long_axis := global_basis.x.normalized()
	var roll := global_basis.y.normalized().cross(Vector3.UP).dot(long_axis)
	var roll_speed := angular_velocity.dot(long_axis)
	apply_torque(long_axis * (roll * 118.0 - roll_speed * 29.0))


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if not _server:
		return
	var held := held_by[0] != 0 or held_by[1] != 0
	state.angular_velocity = state.angular_velocity.limit_length(3.2 if held else 6.0)
	speed = state.linear_velocity.length()
	if _impact_cooldown <= 0.0 and _last_physics_speed > 1.10:
		var peak_impulse := 0.0
		for i in state.get_contact_count():
			peak_impulse = maxf(peak_impulse, state.get_contact_impulse(i).length())
		if peak_impulse > 18.0:
			_impact_cooldown = 0.25
			var strength := clampf((peak_impulse - 18.0) / 100.0, 0.05, 1.0)
			damage = minf(100.0, damage + strength * 12.0)
			impact.emit.call_deferred(strength)
	_last_physics_speed = speed


func _physics_process(delta: float) -> void:
	if _server:
		_impact_cooldown = maxf(0.0, _impact_cooldown - delta)
	elif _has_snapshot:
		global_transform = global_transform.interpolate_with(_replica_transform, 1.0 - exp(-18.0 * delta))


func _build_collision() -> void:
	_add_collision(Vector3(2.23, 0.30, 0.99), Vector3(0, -0.28, 0.0))
	_add_collision(Vector3(2.23, 0.39, 0.26), Vector3(0, 0.235, -0.365))
	for side in [-1, 1]:
		_add_collision(Vector3(0.25, 0.29, 0.74), Vector3(float(side) * 0.99, -0.025, 0.10))


func _add_collision(size: Vector3, center: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var collision := CollisionShape3D.new()
	collision.position = center
	collision.shape = shape
	add_child(collision)
