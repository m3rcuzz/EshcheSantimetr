extends Node3D
## Keeps the original mover models and adds articulated legs and grab poses.

const Art := preload("res://Art.gd")
const ARM_UPPER := 0.37
const ARM_LOWER := 0.39

var _body := Node3D.new()
var _face := Node3D.new()
var _animation := AnimationTree.new()
var _legs: Array[Node3D] = []
var _world_arms: Array[Dictionary] = []
var _view_arms: Array[Dictionary] = []
var _view_root: Node3D
var _crouch_pose := 0.0
var _using_floor := true
var _reach := 0.0
var _gait := 0.0


func build(slot: int, head: Node3D) -> void:
	_body.name = "Body"
	add_child(_body)
	Art.mover(_body, slot - 1)
	var original_parts := _body.get_children()
	_face.name = "Face"
	_face.position.y = 1.57
	_body.add_child(_face)
	for side: int in [-1, 1]:
		var hip := Node3D.new()
		hip.name = "LeftLeg" if side < 0 else "RightLeg"
		hip.position = Vector3(side * 0.16, 0.83, 0.0)
		_body.add_child(hip)
		_legs.append(hip)
	for part: MeshInstance3D in original_parts:
		if part.is_in_group("leg") or part.is_in_group("shoe"):
			_reparent_part(part, _legs[0] if part.position.x < 0 else _legs[1])
		elif part.position.y >= 1.43:
			_reparent_part(part, _face)
		elif part.is_in_group("hand"):
			part.hide()
	var jacket := "#147e70" if slot == 1 else "#e16738"
	var render_mask := 1 << slot
	_view_root = Node3D.new()
	_view_root.name = "FirstPersonArms"
	head.add_child(_view_root)
	_view_root.hide()
	for side: int in [-1, 1]:
		_world_arms.append(_make_arm(_body, side, jacket, render_mask, false))
		_view_arms.append(_make_arm(_view_root, side, jacket, 1, true))
	_make_animation()


func set_first_person(enabled: bool) -> void:
	_view_root.visible = enabled


func pose(speed: float, pitch: float, crouched: bool, on_floor: bool, fall_speed: float,
		held_point: Variant, delta: float) -> void:
	var gait_speed := clampf(speed / 5.2, 0.0, 1.0)
	var smoothing := 1.0 - exp(-13.0 * delta)
	_crouch_pose = lerpf(_crouch_pose, 1.0 if crouched else 0.0, smoothing)
	_reach = lerpf(_reach, 0.0 if held_point == null else 1.0, smoothing)
	_animation.set("parameters/blend_position", gait_speed)
	_gait += delta * lerpf(5.4, 13.0, gait_speed)
	var swing := sin(_gait)
	var falling := not on_floor and fall_speed < -2.0
	_body.position.y = -0.26 * _crouch_pose + absf(swing) * gait_speed * 0.042
	_body.rotation.x = lerpf(_body.rotation.x, 0.19 if falling else -0.045 * gait_speed, smoothing)
	_face.rotation.x = pitch * 0.66
	for leg in _legs:
		leg.scale.y = lerpf(1.0, 0.69, _crouch_pose)
	_set_airborne_animation(on_floor)
	if not on_floor:
		_legs[0].rotation.x = lerpf(_legs[0].rotation.x, -0.40, smoothing)
		_legs[1].rotation.x = lerpf(_legs[1].rotation.x, 0.53, smoothing)
	for index in _world_arms.size():
		var side := -1.0 if index == 0 else 1.0
		var stride := side * swing * gait_speed
		var wrist := Vector3(side * 0.33, 0.74, stride * 0.26)
		if falling:
			wrist = Vector3(side * 0.66, 1.54, -0.22)
		if held_point != null:
			var body_grip := _body.to_local(held_point) + Vector3(side * 0.13, 0.025, 0.0)
			wrist = wrist.lerp(body_grip, _reach)
		_solve(_world_arms[index], Vector3(side * 0.29, 1.34, 0.0), wrist, Vector3(side, -0.68, 0.18))
		if _view_root.visible:
			var hand := Vector3(side * 0.29, -0.47 - stride * 0.04, -0.67 + stride * 0.07)
			if falling:
				hand = Vector3(side * 0.48, -0.32, -0.66)
			if held_point != null:
				var view_grip := _view_root.to_local(held_point) + Vector3(side * 0.115, 0.005, 0.0)
				view_grip.z = minf(view_grip.z, -0.49)
				view_grip.y = clampf(view_grip.y, -0.67, -0.04)
				hand = hand.lerp(view_grip, _reach)
			_solve(_view_arms[index], Vector3(side * 0.33, -0.48, -0.12), hand,
					Vector3(side, -0.8, 0.10))


func _set_airborne_animation(on_floor: bool) -> void:
	if on_floor == _using_floor:
		return
	_using_floor = on_floor
	_animation.active = on_floor


func _make_animation() -> void:
	var playback := AnimationPlayer.new()
	playback.name = "AnimationPlayer"
	add_child(playback)
	var library := AnimationLibrary.new()
	library.add_animation(&"idle", _stride(1.0, 0.0))
	library.add_animation(&"walk", _stride(0.79, 0.40))
	library.add_animation(&"run", _stride(0.53, 0.68))
	playback.add_animation_library(&"", library)
	var blend := AnimationNodeBlendSpace1D.new()
	blend.min_space = 0.0
	blend.max_space = 1.0
	for entry: Array in [[&"idle", 0.0], [&"walk", 0.62], [&"run", 1.0]]:
		var cycle := AnimationNodeAnimation.new()
		cycle.animation = entry[0]
		blend.add_blend_point(cycle, entry[1])
	_animation.name = "AnimationTree"
	_animation.anim_player = NodePath("../AnimationPlayer")
	_animation.tree_root = blend
	add_child(_animation)
	_animation.active = true


func _stride(duration: float, angle: float) -> Animation:
	var animation := Animation.new()
	animation.length = duration
	animation.loop_mode = Animation.LOOP_LINEAR
	for index in _legs.size():
		var track := animation.add_track(Animation.TYPE_ROTATION_3D)
		animation.track_set_path(track, NodePath("Body/" + str(_legs[index].name)))
		var direction := 1.0 if index == 0 else -1.0
		for key in 5:
			var fraction := key * 0.25
			var stride := sin(fraction * TAU) * angle * direction
			animation.rotation_track_insert_key(track, fraction * duration,
					Quaternion(Vector3.RIGHT, stride))
	return animation


func _reparent_part(part: MeshInstance3D, pivot: Node3D) -> void:
	var offset := part.position - pivot.position
	_body.remove_child(part)
	pivot.add_child(part)
	part.position = offset


func _make_arm(parent: Node3D, side: int, jacket: String, render_mask: int,
		in_first_person: bool) -> Dictionary:
	var upper := _limb_mesh(parent, jacket, 0.087)
	var lower := _limb_mesh(parent, jacket, 0.074)
	var palm := Art.oval(parent, Vector3.ZERO, Vector3(0.151, 0.161, 0.152), "#f2bc58")
	Art.oval(palm, Vector3(side * -0.41, -0.05, -0.24), Vector3(0.50, 0.56, 0.53), "#f2bc58")
	for mesh: MeshInstance3D in [upper, lower, palm, palm.get_child(0)]:
		mesh.layers = render_mask
		if in_first_person:
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return {"upper": upper, "lower": lower, "hand": palm}


func _limb_mesh(parent: Node3D, color: String, radius: float) -> MeshInstance3D:
	var capsule := CapsuleMesh.new()
	capsule.radial_segments = 12
	capsule.rings = 5
	capsule.height = 1.0
	capsule.radius = radius
	return Art.part(parent, capsule, Vector3.ZERO, Vector3.ONE, color)


func _solve(arm: Dictionary, shoulder: Vector3, target: Vector3, bend: Vector3) -> void:
	var offset := target - shoulder
	var distance := clampf(offset.length(), 0.075, ARM_UPPER + ARM_LOWER - 0.015)
	var direction := offset.normalized() if offset.length_squared() > 0.0001 else Vector3.DOWN
	var pole := (bend - direction * bend.dot(direction)).normalized()
	var along := (ARM_UPPER * ARM_UPPER - ARM_LOWER * ARM_LOWER + distance * distance) / (2.0 * distance)
	var lift := sqrt(maxf(0.0, ARM_UPPER * ARM_UPPER - along * along))
	var elbow := shoulder + direction * along + pole * lift
	var wrist := shoulder + direction * distance
	_fit_segment(arm["upper"], shoulder, elbow)
	_fit_segment(arm["lower"], elbow, wrist)
	arm["hand"].position = wrist


func _fit_segment(segment: MeshInstance3D, start: Vector3, finish: Vector3) -> void:
	var axis := finish - start
	segment.position = (start + finish) * 0.5
	segment.basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
	segment.scale = Vector3(1.0, axis.length() + 0.08, 1.0)
