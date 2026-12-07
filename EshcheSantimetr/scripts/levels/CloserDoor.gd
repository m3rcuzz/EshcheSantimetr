extends AnimatableBody3D

const SWING := 1.76
const HOLD_SECONDS := 6.5
const LATCH := preload("res://audio/latch.wav")

signal disturbed(amount: float)

var leaf_width := 1.25
var leaf_side := 1.0
var target_yaw := 0.0
var _hold := 0.0
var _display_yaw := 0.0
var _was_closed := true
var _audio: AudioStreamPlayer3D
var _sweep := PhysicsShapeQueryParameters3D.new()


func _ready() -> void:
	sync_to_physics = false
	var sweep_volume := SphereShape3D.new()
	sweep_volume.radius = leaf_width + 0.35
	_sweep.shape = sweep_volume
	_sweep.collision_mask = 2 | 4
	_audio = AudioStreamPlayer3D.new()
	_audio.stream = LATCH
	_audio.volume_db = -12.0
	_audio.max_distance = 12.0
	add_child(_audio)


func midpoint() -> Vector3:
	return to_global(Vector3(leaf_side * leaf_width * 0.5, 1.0, 0.0))


func open_from(visitor: Vector3) -> void:
	var side := 1.0 if visitor.z > global_position.z else -1.0
	target_yaw = side * leaf_side * SWING
	_hold = HOLD_SECONDS
	disturbed.emit(0.065)
	_audio.play()


func _physics_process(delta: float) -> void:
	if not multiplayer.is_server():
		rotation.y = move_toward(rotation.y, _display_yaw, delta * 8.0)
		return
	if _hold > 0.0:
		_hold -= delta
		if _hold <= 0.0:
			target_yaw = 0.0
	if is_zero_approx(target_yaw) and absf(rotation.y) > 0.07 and _sweep_has_body():
		_hold = 1.5
		target_yaw = signf(rotation.y) * SWING
	var speed := 0.63 if is_zero_approx(target_yaw) else 2.7
	rotation.y = move_toward(rotation.y, target_yaw, delta * speed)
	var closed := is_zero_approx(rotation.y)
	if closed and not _was_closed:
		disturbed.emit(0.13)
		_audio.play()
	_was_closed = closed


func _sweep_has_body() -> bool:
	_sweep.transform = Transform3D(Basis.IDENTITY, global_position + Vector3.UP * 0.8)
	return not get_world_3d().direct_space_state.intersect_shape(_sweep, 1).is_empty()


func sync_yaw(yaw: float) -> void:
	if (absf(yaw) < 0.06 and absf(_display_yaw) >= 0.06) or (absf(yaw) > 0.17 and absf(_display_yaw) <= 0.17):
		_audio.play()
	_display_yaw = yaw
