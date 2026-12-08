extends Node3D
## Cosmetic rig. Animation, mesh layers and all grip targets are independent of character physics.

const MeshKit := preload("res://scripts/player/MoverMesh.gd")
const Wardrobe := preload("res://scripts/player/MoverWardrobe.gd")
const ARM_UPPER := 0.38
const ARM_LOWER := 0.406
const SIDES: Array[int] = [-1, 1]

var _style: Dictionary
var _skin_id: StringName
var _mesh_variant: String
var _body := Node3D.new()
var _face := Node3D.new()
var _animation := AnimationTree.new()
var _legs: Array[Node3D] = []
var _shins: Array[Node3D] = []
var _eyes: Array[MeshInstance3D] = []
var _brows: Array[MeshInstance3D] = []
var _lips: MeshInstance3D
var _shout: MeshInstance3D
var _world_arms: Array[Dictionary] = []
var _view_arms: Array[Dictionary] = []
var _view_root: Node3D
var _shoulder := 0.28
var _arm_scale := 1.0
var _crouch_pose := 0.0
var _was_grounded := true
var _using_stride_clip := true
var _gait := 0.0
var _time := 0.0
var _reach := 0.0
var _fall_speed := 0.0
var _tension := 0.0
var _tension_pose := 0.0
var _fatigue := 0.0
var _reaction: StringName = &""
var _reaction_time := 0.0
var _reaction_duration := 1.0
var _reaction_strength := 1.0
var _reaction_side := 1.0


func build(slot: int, head: Node3D, skin_id: StringName = &"", wardrobe_overrides: Dictionary = {}) -> void:
	_skin_id = Wardrobe.resolve(skin_id, slot)
	_style = Wardrobe.profile(_skin_id)
	_style.merge(wardrobe_overrides, true)
	_mesh_variant = str(_skin_id)
	if not wardrobe_overrides.is_empty():
		_mesh_variant += "_%d" % _style.hash()
	_arm_scale = _style.arm
	_shoulder = float(_style.width) * 0.47
	_time = float(slot) * 0.82
	var layer := 1 << slot
	_body.name = "Body"
	add_child(_body)
	_body.add_child(_part(Wardrobe.torso(_style), "torso", layer))
	_build_face(layer)
	_build_legs(layer)
	for side in SIDES:
		_world_arms.append(_make_arm(_body, side, layer, false))
	if head != null:
		_view_root = Node3D.new()
		_view_root.name = "FirstPersonArms"
		head.add_child(_view_root)
		_view_root.hide()
		for side in SIDES:
			_view_arms.append(_make_arm(_view_root, side, 1, true))
	_make_animation()


func _ready() -> void:
	if not _world_arms.is_empty():
		pose(0.0, 0.0, false, true, 0.0, null, 0.016)


func set_first_person(enabled: bool) -> void:
	if _view_root != null:
		_view_root.visible = enabled


func set_carry_tension(value: float) -> void:
	_tension = clampf(value, 0.0, 1.0)


func react(action: StringName, strength: float = 1.0, side: float = 1.0) -> void:
	if _reaction == &"dance" and _reaction_time > 0.0 and action != &"dance":
		return
	match action:
		&"dance": _reaction_duration = 3.8
		&"panic": _reaction_duration = 1.28
		&"stumble": _reaction_duration = 0.79
		&"fatigue": _reaction_duration = 1.5
		&"impact": _reaction_duration = 0.58
		_: return
	_reaction = action
	_reaction_time = _reaction_duration
	_reaction_strength = clampf(strength, 0.15, 1.0)
	_reaction_side = -1.0 if side < 0.0 else 1.0


func pose(speed: float, pitch: float, crouched: bool, on_floor: bool, vertical_speed: float,
		held_point: Variant, delta: float) -> void:
	var gait_speed := clampf(speed / 5.2, 0.0, 1.0)
	var carrying := held_point is Vector3
	var smoothing := 1.0 - exp(-13.0 * delta)
	_time += delta
	_gait += delta * lerpf(5.4, 13.0, gait_speed)
	_crouch_pose = lerpf(_crouch_pose, float(crouched), smoothing)
	_reach = lerpf(_reach, float(carrying), smoothing)
	_tension_pose = lerpf(_tension_pose, _tension if carrying else 0.0, smoothing)
	_fatigue = move_toward(_fatigue, 1.0 if carrying else 0.0, delta * (0.068 if carrying else 0.38))
	_update_air_state(on_floor, vertical_speed)
	_reaction_time = maxf(0.0, _reaction_time - delta)
	if _reaction_time <= 0.0:
		_reaction = &""
	var age := _reaction_duration - _reaction_time
	var pulse := sqrt(_reaction_time / _reaction_duration) * _reaction_strength
	var spring := sin(age * 19.0) * pulse
	var dance := _reaction == &"dance"
	var flailing := not on_floor and vertical_speed < -1.85
	var startled := flailing or _reaction in [&"panic", &"impact", &"stumble"]
	var leap := not on_floor and vertical_speed > 0.75
	var swing := sin(_gait)
	var lean := Vector3(-0.09 * gait_speed + 0.17 * _fatigue + 0.13 * _tension_pose, 0, 0.0)
	var rise := absf(swing) * gait_speed * 0.050
	if flailing:
		lean.x = 0.43
		lean.z = sin(_time * 9.0) * 0.20
	elif leap:
		lean.x = -0.17
	match _reaction:
		&"stumble":
			lean.x += 0.33 * spring
			lean.z += 0.39 * pulse * _reaction_side
		&"impact":
			lean.x += 0.51 * pulse
			lean.y += 0.08 * spring * _reaction_side
		&"panic":
			lean.x += 0.18 * pulse
			lean.z += 0.16 * spring
		&"fatigue":
			lean.x += 0.23 * pulse
		&"dance":
			var bounce := sin(age * 9.0)
			lean.z = bounce * 0.19
			lean.y = sin(age * 6.0) * 0.23
			rise += absf(bounce) * 0.086
	_body.rotation = _body.rotation.lerp(lean, smoothing)
	_body.position.y = -0.32 * _crouch_pose + rise
	_face.rotation = _face.rotation.lerp(Vector3(pitch * 0.65 - lean.x * 0.27, lean.y * 0.33,
		-lean.z * 0.34 + 0.08 * spring), smoothing)
	_pose_legs(on_floor, flailing, dance, age, gait_speed, smoothing)
	_pose_face(startled, dance, pulse)
	_pose_arms(swing * gait_speed, carrying, held_point, leap, flailing, pulse, age)


func _update_air_state(on_floor: bool, speed_y: float) -> void:
	if not on_floor:
		_fall_speed = minf(_fall_speed, speed_y)
	elif not _was_grounded:
		if _fall_speed < -5.0:
			react(&"stumble", clampf((absf(_fall_speed) - 3.0) / 6.0, 0.35, 1.0), -1.0 if sin(_gait) < 0.0 else 1.0)
		_fall_speed = 0.0
	_was_grounded = on_floor


func _pose_legs(on_floor: bool, flail: bool, dance: bool, age: float,
		gait_speed: float, smoothing: float) -> void:
	var play_stride := on_floor and not dance and _reaction != &"stumble"
	if play_stride != _using_stride_clip:
		_using_stride_clip = play_stride
		_animation.active = play_stride
	_animation.set("parameters/blend_position", gait_speed)
	for index in _legs.size():
		var side := float(SIDES[index])
		var hip := _legs[index]
		var shin := _shins[index]
		hip.scale.y = lerpf(1.0, 0.69, _crouch_pose)
		if play_stride:
			hip.rotation.z = lerpf(hip.rotation.z, 0.0, smoothing)
			continue
		var knee_angle := 0.64 if flail else 0.35
		var leg_angle := side * 0.41 if not on_floor else -0.24 * side
		var splay := side * (0.22 if flail else 0.10)
		if dance:
			var beat := sin(age * 9.0 + index * PI)
			leg_angle = beat * 0.45
			knee_angle = maxf(beat, 0.0) * 0.68
			splay = side * 0.22
		hip.rotation = hip.rotation.lerp(Vector3(leg_angle, 0.0, splay), smoothing)
		shin.rotation.x = lerpf(shin.rotation.x, knee_angle, smoothing)


func _pose_face(startled: bool, dancing: bool, pulse: float) -> void:
	var blink := clampf(1.0 - absf(fposmod(_time, 3.52) - 0.10) / 0.071, 0.0, 1.0)
	var brows_rest := 0.0
	if _style.face == &"severe":
		brows_rest = 0.43
	elif _style.face == &"tired":
		brows_rest = -0.28
	for index in _eyes.size():
		var side := float(SIDES[index])
		_eyes[index].scale.y = 1.24 if startled else maxf(0.15, 1.0 - blink * 0.94 - _fatigue * 0.32)
		var brow := _brows[index]
		brow.position.y = float(brow.get_meta("base_y")) + (0.040 + pulse * 0.033 if startled else -0.014 * _tension_pose)
		brow.rotation.z = side * (-0.30 if startled else brows_rest + _tension_pose * 0.29)
	_lips.visible = not startled
	_lips.scale = Vector3(1.22, 1.35, 1.0) if dancing else Vector3.ONE
	_shout.visible = startled
	_shout.scale.y = 1.0 + 0.37 * pulse


func _pose_arms(swing: float, carrying: bool, held_point: Variant,
		leap: bool, flail: bool, pulse: float, age: float) -> void:
	for index in _world_arms.size():
		var side := float(SIDES[index])
		var stride := side * swing
		var wrist := Vector3(side * (_shoulder + 0.075), 0.72, stride * 0.27)
		var elbow_pole := Vector3(side, -0.64, 0.19)
		if leap:
			wrist = Vector3(side * 0.39, 1.16, -0.41 + stride * 0.12)
		elif flail or _reaction == &"panic":
			wrist = Vector3(side * (0.61 + 0.08 * sin(_time * 11.0 + index)), 1.61 + stride * 0.19, -0.25)
		elif _reaction == &"dance":
			var beat := sin(age * 9.0 + index * PI)
			wrist = Vector3(side * (0.57 + beat * 0.18), 1.37 + beat * 0.42, -0.33 - beat * 0.13)
		elif _reaction == &"stumble":
			wrist = wrist.lerp(Vector3(side * 0.62, 1.33, -0.34), pulse)
		elif _reaction == &"impact":
			wrist = wrist.lerp(Vector3(side * 0.47, 1.25, -0.31), pulse)
		if carrying:
			var grip := _body.to_local(held_point) + Vector3(side * 0.117, 0.016, 0.0)
			wrist = wrist.lerp(grip, _reach)
			elbow_pole.z += sin(_time * 24.0 + float(index)) * _tension_pose * 0.35
		_solve(_world_arms[index], Vector3(side * _shoulder, 1.34, 0.0), wrist, elbow_pole)
		if _view_root == null or not _view_root.visible:
			continue
		var hand := Vector3(side * 0.34, -0.51 - stride * 0.037, -0.65 + stride * 0.071)
		if flail or _reaction == &"panic":
			hand = Vector3(side * 0.43, -0.36, -0.64)
		elif _reaction in [&"stumble", &"impact"]:
			hand.y += pulse * 0.12
		if carrying:
			var grip_in_view := _view_root.to_local(held_point) + Vector3(side * 0.103, 0.016, 0.0)
			grip_in_view.z = minf(grip_in_view.z, -0.23)
			hand = hand.lerp(grip_in_view, _reach)
		_solve(_view_arms[index], Vector3(side * 0.33, -0.51, -0.11), hand,
				Vector3(side, -0.85, 0.12 + _tension_pose * sin(_time * 24.0 + index) * 0.27))


func _build_face(layer: int) -> void:
	_face.name = "Face"
	_face.position.y = 1.657 if _skin_id == &"baton" else 1.604
	_body.add_child(_face)
	_face.add_child(_part(Wardrobe.skull(_style), "skull", layer))
	var skull: Vector3 = _style.skull
	for side in SIDES:
		var eye := _part(Wardrobe.eye(_style, side), "eye%d" % side, layer)
		eye.position = Vector3(skull.x * side * 0.245, 0.064, -skull.z * 0.44)
		_face.add_child(eye)
		_eyes.append(eye)
		var brow := _part(Wardrobe.eyebrow(_style), "brow", layer)
		brow.position = Vector3(skull.x * side * 0.245, 0.134, eye.position.z - 0.020)
		brow.set_meta("base_y", brow.position.y)
		_face.add_child(brow)
		_brows.append(brow)
	_lips = _part(Wardrobe.mouth(_style, false), "lips", layer)
	_shout = _part(Wardrobe.mouth(_style, true), "shout", layer)
	for mouth in [_lips, _shout]:
		mouth.position = Vector3(0, -0.145, -skull.z * 0.49)
		_face.add_child(mouth)
	_shout.hide()


func _build_legs(layer: int) -> void:
	for side in SIDES:
		var hip := Node3D.new()
		hip.name = "LeftLeg" if side < 0 else "RightLeg"
		hip.position = Vector3(side * maxf(0.162, float(_style.width) * 0.278), 0.825, 0.0)
		_body.add_child(hip)
		var shin := Node3D.new()
		shin.name = "Shin"
		shin.position.y = -0.365
		hip.add_child(shin)
		_legs.append(hip)
		_shins.append(shin)
		hip.add_child(_part(Wardrobe.leg(_style, side), "thigh%d" % side, layer))
		shin.add_child(_part(Wardrobe.boot(_style), "boot", layer))


func _make_arm(parent: Node3D, side: int, render_mask: int, first_person: bool) -> Dictionary:
	var upper := _part(Wardrobe.sleeve(_style, true), "sleeve", render_mask, not first_person)
	var lower := _part(Wardrobe.sleeve(_style, false), "cuff", render_mask, not first_person)
	var palm := _part(Wardrobe.glove(_style, side), "glove%d" % side, render_mask, not first_person)
	parent.add_child(upper)
	parent.add_child(lower)
	parent.add_child(palm)
	return {"upper": upper, "lower": lower, "hand": palm}


func _part(parts: Array, id: String, layer: int, shadows: bool = true) -> MeshInstance3D:
	return MeshKit.instance(parts, "%s_%s" % [_mesh_variant, id], layer, shadows)


func _solve(arm: Dictionary, shoulder: Vector3, target: Vector3, bend: Vector3) -> void:
	var upper := ARM_UPPER * _arm_scale
	var lower := ARM_LOWER * _arm_scale
	var offset := target - shoulder
	var distance := clampf(offset.length(), 0.075, upper + lower - 0.015)
	var direction := offset.normalized() if offset.length_squared() > 0.0001 else Vector3.DOWN
	var pole := (bend - direction * bend.dot(direction)).normalized()
	if pole.length_squared() < 0.001:
		pole = direction.cross(Vector3.BACK).normalized()
	var along := (upper * upper - lower * lower + distance * distance) / (2.0 * distance)
	var lift := sqrt(maxf(0.0, upper * upper - along * along))
	var elbow := shoulder + direction * along + pole * lift
	var wrist := shoulder + direction * distance
	_fit_segment(arm["upper"], shoulder, elbow)
	_fit_segment(arm["lower"], elbow, wrist)
	var hand: MeshInstance3D = arm["hand"]
	hand.position = wrist
	hand.basis = Basis(Quaternion(Vector3.FORWARD, (wrist - elbow).normalized()))


func _fit_segment(segment: MeshInstance3D, start: Vector3, finish: Vector3) -> void:
	var axis := finish - start
	segment.position = (start + finish) * 0.5
	segment.basis = Basis(Quaternion(Vector3.UP, axis.normalized()))
	segment.scale = Vector3(1.0, axis.length() + 0.08, 1.0)


func _make_animation() -> void:
	var playback := AnimationPlayer.new()
	playback.name = "AnimationPlayer"
	add_child(playback)
	var library := AnimationLibrary.new()
	library.add_animation(&"idle", _stride(1.0, 0.0, 0.0))
	library.add_animation(&"walk", _stride(0.77, 0.38, 0.38))
	library.add_animation(&"run", _stride(0.52, 0.64, 0.76))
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


func _stride(duration: float, angle: float, knee_angle: float) -> Animation:
	var animation := Animation.new()
	animation.length = duration
	animation.loop_mode = Animation.LOOP_LINEAR
	for index in _legs.size():
		var hip := animation.add_track(Animation.TYPE_ROTATION_3D)
		var shin := animation.add_track(Animation.TYPE_ROTATION_3D)
		var path := "Body/" + str(_legs[index].name)
		animation.track_set_path(hip, NodePath(path))
		animation.track_set_path(shin, NodePath(path + "/Shin"))
		var direction := float(SIDES[index])
		for key in 9:
			var fraction := float(key) / 8.0
			var stride := sin(fraction * TAU) * direction
			animation.rotation_track_insert_key(hip, fraction * duration,
					Quaternion(Vector3.RIGHT, stride * angle))
			animation.rotation_track_insert_key(shin, fraction * duration,
					Quaternion(Vector3.RIGHT, maxf(0.0, stride) * knee_angle))
	return animation
