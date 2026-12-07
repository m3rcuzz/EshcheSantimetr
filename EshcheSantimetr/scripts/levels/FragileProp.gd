extends RigidBody3D

const CLINK := preload("res://audio/clink.wav")
const FRAGMENTS := 7

signal disturbed(amount: float)

var broken := false
var break_speed := 2.7
var _recent_speed := 0.0
var _fragments: Node3D
var _visual: Node3D
var _impact_sound: AudioStreamPlayer3D
var _remote_transform := Transform3D.IDENTITY
var _received_transform := false
var _elapsed := 0.0
var _rest_points: Array[Vector3] = []


func prepare(visual: Node3D, fragments: Node3D) -> void:
	_visual = visual
	_fragments = fragments
	_fragments.hide()
	_impact_sound = AudioStreamPlayer3D.new()
	_impact_sound.stream = CLINK
	_impact_sound.volume_db = -7.0
	_impact_sound.max_distance = 14.0
	add_child(_impact_sound)
	if multiplayer.is_server():
		body_entered.connect(_on_impact)


func _on_impact(body: Node) -> void:
	if broken:
		return
	var incoming := _recent_speed
	if body is RigidBody3D:
		incoming = maxf(incoming, body.linear_velocity.length())
	if incoming > break_speed:
		_break_apart.call_deferred(true)


func _integrate_forces(state: PhysicsDirectBodyState3D) -> void:
	if broken or not multiplayer.is_server():
		return
	for contact in state.get_contact_count():
		var impulse_speed := state.get_contact_impulse(contact).length() / mass
		if impulse_speed > break_speed:
			_break_apart.call_deferred(true)
			return


func _break_apart(report: bool) -> void:
	if broken:
		return
	broken = true
	collision_layer = 0
	collision_mask = 0
	freeze = true
	_visual.hide()
	_fragments.show()
	_impact_sound.play()
	if report:
		disturbed.emit(0.34)


func apply_replica(value: Transform3D, shattered: bool) -> void:
	_remote_transform = value
	if not _received_transform or shattered != broken:
		global_transform = value
	_received_transform = true
	if shattered:
		_break_apart(false)


func _trace_fragments() -> void:
	var space := get_world_3d().direct_space_state
	for i in FRAGMENTS:
		var a := TAU * float(i) / float(FRAGMENTS)
		var radius := 0.37 + float(i % 3) * 0.10
		var sample := global_position + Vector3(cos(a) * radius, 0.0, sin(a) * radius)
		var check_wall := PhysicsRayQueryParameters3D.create(global_position, sample, 1)
		if not space.intersect_ray(check_wall).is_empty():
			sample = global_position
		var check_floor := PhysicsRayQueryParameters3D.create(sample + Vector3.UP * 0.08, sample - Vector3.UP * 8.0, 1)
		var hit := space.intersect_ray(check_floor)
		var end := (hit["position"] as Vector3) + Vector3.UP * 0.016 if not hit.is_empty() else sample - Vector3.UP * 2.0
		_rest_points.append(to_local(end))


func _physics_process(delta: float) -> void:
	if broken:
		if _elapsed >= 1.0:
			return
		if _rest_points.is_empty():
			_trace_fragments()
		_elapsed = minf(_elapsed + delta, 1.0)
		for i in _fragments.get_child_count():
			var piece := _fragments.get_child(i) as Node3D
			var a := TAU * float(i) / float(FRAGMENTS)
			var progress := minf(_elapsed * (1.3 + i * 0.09), 1.0)
			var travel := _rest_points[i] * ease(progress, 0.62)
			var bounce := 0.15 * sin(progress * PI)
			piece.position = travel + global_basis.inverse() * Vector3.UP * bounce
			piece.global_rotation = Vector3(1.7 * sin(progress * PI), a, 0.84 * sin(progress * PI))
	elif multiplayer.is_server():
		_recent_speed = maxf(linear_velocity.length(), _recent_speed - 7.0 * delta)
	elif _received_transform:
		global_transform = global_transform.interpolate_with(_remote_transform, 1.0 - exp(-14.0 * delta))
