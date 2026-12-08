extends Node3D

const LOOK := preload("res://scripts/graphics/GraphicsBoost.gd")
const SCENERY := preload("res://scripts/art/SceneryKit.gd")
const CONTACT_SHADOW := preload("res://scripts/graphics/ContactShadow.gd")

var reduced := false
var quality := 0
var _colors: Dictionary = {}
var _box_mesh: BoxMesh
var _ball_mesh: SphereMesh
var _signs: Array[Label3D] = []
var _cat: Node3D
var _cat_head: Node3D
var _cat_body: MeshInstance3D
var _closed_eyes: Node3D
var _open_eyes: Node3D
var _cat_tail: MeshInstance3D
var _cat_awake := false
var _cat_seconds := 0.0
var _language := "ru"


func _prepare_scenery(level_id: int) -> void:
	_box_mesh = BoxMesh.new()
	_box_mesh.size = Vector3.ONE
	_ball_mesh = SphereMesh.new()
	_ball_mesh.height = 1.0
	_ball_mesh.radius = 0.5
	_ball_mesh.radial_segments = 12 if reduced else 20
	_ball_mesh.rings = 7 if reduced else 10
	var floor_tints := ["#898376", "#bd9677", "#a8835e", "#8d8394"]
	var panel_tints := ["#487672", "#79937d", "#927253", "#587581"]
	_colors = {
		"floor": _floor_material(floor_tints[level_id]),
		"raw_wood": _textured("timber", "#857868", 0.85, 0.9),
		"pale_wood": _textured("timber", "#e8d0a6", 1.5, 0.76),
		"wall": _textured("plaster", "#e1c39b" if level_id == 2 else "#ecd7ad", 1.6, 0.91),
		"wall_shop": _textured("plaster", "#b9c9b0", 1.4, 0.94),
		"wall_night": _textured("plaster", "#8b9aac", 1.8, 0.88),
		"paint": _textured("plaster", panel_tints[level_id], 2.3, 0.9),
		"ceiling": _plain("#cdc6af"),
		"trim": _plain("#453f39"),
		"teal": _plain("#285c5c"),
		"shell": _plain("#eee0bc"),
		"steel": _plain("#5b6870", 0.38, 0.65),
		"brass": _plain("#bb843b", 0.31, 0.61),
		"tape": _plain("#e2af45"),
		"black": _plain("#313638"),
		"paper": _plain("#f4e3bf"),
		"warning": _plain("#b65237"),
		"rug": _textured("linen", "#587371", 2.7, 0.94),
		"towel": _textured("linen", "#c5a27c", 2.6, 0.91),
		"felt": _textured("linen", "#a05648", 2.6, 0.94),
		"glow": _plain("#f9d991", 0.3, 0.0, "#ffcb81", 1.0),
		"goal": _plain("#a9d8b8", 0.61, 0.15, "#70c7a6", 0.38),
		"glass": _plain("#80aebc", 0.19, 0.12, "#91b6cb", 0.12),
		"leaf": _plain("#598167"),
		"leaf_light": _plain("#789566"),
		"clay": _plain("#c06c4e", 0.46),
		"ceramic": _plain("#92b6b0", 0.41),
		"cat": _textured("linen", "#c07a52", 2.7, 0.92),
		"cat_patch": _plain("#f1dab0"),
		"cat_stripe": _plain("#824a38"),
		"cat_eye": _plain("#e2cd82", 0.42),
	}


func _plain(color: String, roughness: float = 0.85, metallic: float = 0.0, emissive: String = "", energy: float = 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(color)
	material.roughness = roughness
	material.metallic = metallic
	if not emissive.is_empty():
		material.emission_enabled = true
		material.emission = Color(emissive)
		material.emission_energy_multiplier = energy
	return material


func _textured(surface: String, tint: String, scale_factor: float, roughness: float) -> StandardMaterial3D:
	var path := "res://materials/" + surface
	var normal := "" if reduced or quality == 0 else path + "_normal.png"
	var material := LOOK.pbr_material(path + ".png", normal, scale_factor, roughness)
	material.albedo_color = Color(tint)
	material.uv1_world_triplanar = true
	return material


func _floor_material(tint: String) -> StandardMaterial3D:
	var material := LOOK.pbr_material("res://materials/boards.png", "", 0.66, 0.88)
	material.albedo_color = Color(tint)
	material.uv1_world_triplanar = true
	return material


func _part(parent: Node3D, mesh: Mesh, point: Vector3, size: Vector3, finish: String, decoration: bool = false) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = _colors[finish]
	instance.position = point
	instance.scale = size
	if decoration:
		instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if not reduced:
			instance.visibility_range_end = 17.0
	parent.add_child(instance)
	return instance


func _box(parent: Node3D, point: Vector3, size: Vector3, finish: String, decoration: bool = false) -> MeshInstance3D:
	return _part(parent, _box_mesh, point, size, finish, decoration)


func _ball(parent: Node3D, point: Vector3, size: Vector3, finish: String, decoration: bool = false) -> MeshInstance3D:
	return _part(parent, _ball_mesh, point, size, finish, decoration)


func _shape(parent: CollisionObject3D, size: Vector3, offset: Vector3 = Vector3.ZERO) -> void:
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	collision.position = offset
	parent.add_child(collision)


func _solid(point: Vector3, size: Vector3, finish: String = "", angles: Vector3 = Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = point
	body.rotation = angles
	body.collision_layer = 1
	body.collision_mask = 0
	_shape(body, size)
	if not finish.is_empty():
		_box(body, Vector3.ZERO, size, finish)
	add_child(body)
	return body


func _sign(point: Vector3, angles: Vector3, size: Vector2, russian: String, english: String, finish: String = "teal") -> void:
	var plaque := Node3D.new()
	plaque.position = point
	plaque.rotation = angles
	add_child(plaque)
	_box(plaque, Vector3.ZERO, Vector3(size.x, size.y, 0.036), finish, true)
	_box(plaque, Vector3(0, -size.y * 0.45, 0.022), Vector3(size.x * 0.86, 0.018, 0.009), "brass", true)
	var label := Label3D.new()
	label.position = Vector3(0, 0.01, 0.027)
	label.font_size = 61
	label.pixel_size = 0.0040 * minf(size.y / 0.65, 1.18)
	label.outline_size = 0
	label.modulate = Color("#fff1cc")
	label.shaded = false
	label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	label.set_meta("ru", russian)
	label.set_meta("en", english)
	label.text = russian if _language == "ru" else english
	plaque.add_child(label)
	_signs.append(label)


func set_language(language: String) -> void:
	_language = "en" if language.to_lower().begins_with("en") else "ru"
	for label in _signs:
		label.text = label.get_meta(_language)


func _light(point: Vector3, hue: Color, strength: float, extent: float, practical: bool = true) -> void:
	if practical:
		_box(self, point + Vector3.UP * 0.055, Vector3(0.94, 0.075, 0.31), "steel")
		_box(self, point, Vector3(0.84, 0.09, 0.22), "glow")
	if reduced:
		return
	var lamp := OmniLight3D.new()
	lamp.position = point - Vector3.UP * 0.22
	lamp.light_color = hue
	lamp.light_energy = strength
	lamp.omni_range = extent
	lamp.omni_attenuation = 0.75
	lamp.shadow_enabled = quality >= 3 and practical
	add_child(lamp)


func _box_crate(point: Vector3, size: Vector3, stamp: bool = true) -> void:
	_solid(point, size, "pale_wood")
	_box(self, point + Vector3(0, size.y * 0.503, 0), Vector3(size.x * 0.19, 0.012, size.z * 1.008), "tape", true)
	_box(self, point + Vector3(0, size.y * 0.24, size.z * 0.503), Vector3(size.x * 0.19, size.y * 0.52, 0.012), "tape", true)
	if stamp:
		_box(self, point + Vector3(-size.x * 0.22, size.y * 0.04, size.z * 0.508), Vector3(size.x * 0.22, size.y * 0.24, 0.01), "paper", true)
		_box(self, point + Vector3(-size.x * 0.22, size.y * 0.07, size.z * 0.518), Vector3(size.x * 0.15, 0.019, 0.01), "trim", true)


func _mark_threshold(point: Vector3, span: float) -> void:
	_box(self, point, Vector3(span, 0.016, 0.26), "black", true)
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_3D
	mesh.mesh = _box_mesh
	mesh.instance_count = roundi(span * 4.0)
	for i in mesh.instance_count:
		var offset := (i + 0.5) * span / mesh.instance_count - span / 2.0
		mesh.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -0.5).scaled(Vector3(0.135, 0.015, 0.17)), point + Vector3(offset, 0.014, 0.0)))
	var tape := MultiMeshInstance3D.new()
	tape.multimesh = mesh
	tape.material_override = _colors["tape"]
	tape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(tape)


func _peg_rail(point: Vector3, yaw: float) -> void:
	var rail := Node3D.new()
	rail.position = point
	rail.rotation.y = yaw
	add_child(rail)
	_box(rail, Vector3.ZERO, Vector3(1.47, 0.185, 0.062), "pale_wood", true)
	for index in 5:
		var x := (index - 2) * 0.28
		_ball(rail, Vector3(x, 0.0, 0.052), Vector3(0.058, 0.058, 0.076), "brass", true)
		if index == 2 or index == 3:
			_box(rail, Vector3(x, -0.23, 0.057), Vector3(0.22, 0.44, 0.041), "towel" if index == 2 else "felt", true)
			_box(rail, Vector3(x, -0.39, 0.081), Vector3(0.206, 0.036, 0.017), "shell", true)


func _lockers(point: Vector3, yaw: float) -> void:
	var bank := _solid(point, Vector3(1.92, 1.91, 0.52), "steel", Vector3(0, yaw, 0))
	for row in 2:
		for column in 3:
			var front := Vector3((column - 1) * 0.615, (row - 0.5) * 0.90, 0.269)
			_box(bank, front, Vector3(0.59, 0.88, 0.021), "teal" if row else "paint", true)
			_box(bank, front + Vector3(0.16, -0.04, 0.014), Vector3(0.044, 0.18, 0.026), "brass", true)
			_box(bank, front + Vector3(0, 0.23, 0.014), Vector3(0.15, 0.068, 0.021), "paper", true)
			for slit in 3:
				_box(bank, front + Vector3(0, 0.12 - 0.044 * slit, 0.014), Vector3(0.24, 0.019, 0.019), "black", true)


func _shelf(point: Vector3, yaw: float = 0.0) -> void:
	_solid(point, Vector3(1.38, 0.76, 0.46), "", Vector3(0, yaw, 0))
	_prop(&"sideboard", point - Vector3.UP * .38, yaw, 0, Vector3(.76, .87, .78))
	if DisplayServer.get_name() != "headless":
		var shade := CONTACT_SHADOW.make(Vector2(1.84, 0.88), 0.35)
		shade.position = Vector3(point.x, 0.012, point.z)
		shade.rotation.y = yaw
		add_child(shade)


func _picture(point: Vector3, yaw: float, variant: int) -> void:
	var frame := Node3D.new()
	frame.position = point
	frame.rotation.y = yaw
	add_child(frame)
	_box(frame, Vector3.ZERO, Vector3(0.74, 0.49, 0.05), "raw_wood", true)
	_box(frame, Vector3(0, 0, 0.032), Vector3(0.66, 0.41, 0.024), "paper", true)
	_box(frame, Vector3(0, 0, 0.047), Vector3(0.50, 0.29, 0.008), "glass", true)
	_ball(frame, Vector3(0.12, 0.051, 0.054), Vector3(0.093, 0.093, 0.014), "tape", true)
	var mountain := _box(frame, Vector3(-0.09, -0.024, 0.054), Vector3(0.20, 0.20, 0.01), "leaf" if variant % 2 == 0 else "felt", true)
	mountain.rotation.z = PI * 0.25
	_box(frame, Vector3(0, -0.097, 0.066), Vector3(0.51, 0.104, 0.014), "paint", true)


func _window(point: Vector3, yaw: float, night: bool) -> void:
	_prop(&"window", point - Vector3.UP * .64, yaw, int(night))


func _prop(id: StringName, point: Vector3, yaw := 0.0, variant := 0, size := Vector3.ONE) -> Node3D:
	var prop := SCENERY.make(id, quality, variant)
	prop.position = point
	prop.rotation.y = yaw
	prop.scale = size
	add_child(prop)
	return prop


func _goal_marker(center: Vector3, size: Vector3, floor_y: float) -> void:
	var rug_height := floor_y + 0.009
	_box(self, Vector3(center.x, rug_height, center.z), Vector3(size.x, 0.013, size.z), "rug", true)
	for direction in [-1, 1]:
		_box(self, Vector3(center.x, rug_height + 0.01, center.z + direction * size.z * 0.5), Vector3(size.x, 0.016, 0.064), "goal", true)
		_box(self, Vector3(center.x + direction * size.x * 0.5, rug_height + 0.01, center.z), Vector3(0.064, 0.016, size.z), "goal", true)
	var stripes := MultiMesh.new()
	stripes.transform_format = MultiMesh.TRANSFORM_3D
	stripes.mesh = _box_mesh
	stripes.instance_count = 9
	for i in 9:
		var point := Vector3(center.x + (i - 4.0) * 0.203, rug_height + 0.014, center.z + size.z / 2.0 - 0.17)
		stripes.set_instance_transform(i, Transform3D(Basis(Vector3.UP, -0.45).scaled(Vector3(0.128, 0.018, 0.22)), point))
	var marker := MultiMeshInstance3D.new()
	marker.multimesh = stripes
	marker.material_override = _colors["goal"]
	marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(marker)


func _dust(point: Vector3, spread: Vector3) -> void:
	if quality < 2 or reduced:
		return
	var motes := CPUParticles3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = 0.009
	mesh.height = 0.018
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = _colors["paper"]
	motes.mesh = mesh
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	motes.position = point
	motes.amount = 20 if quality == 2 else 35
	motes.lifetime = 7.0
	motes.preprocess = 7
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = spread * 0.5
	motes.gravity = Vector3(0.015, 0.0, 0.01)
	motes.direction = Vector3.UP
	motes.initial_velocity_min = 0.03
	motes.initial_velocity_max = 0.08
	add_child(motes)


func _make_cat(point: Vector3) -> void:
	_cat = Node3D.new()
	_cat.position = point
	add_child(_cat)
	_ball(_cat, Vector3(0, 0.043, 0), Vector3(1.53, 0.20, 0.97), "cat_stripe")
	_ball(_cat, Vector3(0, 0.076, 0), Vector3(1.49, 0.20, 0.94), "felt")
	_cat_body = _ball(_cat, Vector3(0.11, 0.23, -0.04), Vector3(0.92, 0.43, 0.59), "cat")
	_ball(_cat, Vector3(0.10, 0.161, 0.212), Vector3(0.50, 0.152, 0.235), "cat_patch")
	for index in 3:
		_ball(_cat, Vector3(0.05 + index * 0.14, 0.347, -0.008), Vector3(0.043, 0.052, 0.36), "cat_stripe", true)
	_cat_tail = _ball(_cat, Vector3(0.29, 0.19, 0.25), Vector3(0.63, 0.16, 0.17), "cat_stripe")
	_cat_tail.rotation.y = -0.34
	_cat_head = Node3D.new()
	_cat_head.position = Vector3(-0.32, 0.24, 0.11)
	_cat.add_child(_cat_head)
	_ball(_cat_head, Vector3.ZERO, Vector3(0.55, 0.38, 0.53), "cat")
	for i in [-1, 1]:
		var ear := _ball(_cat_head, Vector3(i * 0.169, 0.174, -0.07), Vector3(0.151, 0.29, 0.14), "cat")
		ear.rotation.z = -i * 0.24
		_ball(ear, Vector3(0, 0.05, 0.40), Vector3(0.58, 0.76, 0.26), "cat_patch", true)
		_ball(_cat_head, Vector3(i * 0.10, -0.07, 0.20), Vector3(0.25, 0.15, 0.18), "cat_patch")
		for angle in [-0.19, 0.13]:
			var whisker := _box(_cat_head, Vector3(i * 0.238, -0.046, 0.237), Vector3(0.23, 0.009, 0.009), "cat_patch", true)
			whisker.rotation.z = i * angle
	_ball(_cat_head, Vector3(0, -0.04, 0.282), Vector3(0.092, 0.044, 0.037), "trim")
	_closed_eyes = Node3D.new()
	_open_eyes = Node3D.new()
	_cat_head.add_child(_closed_eyes)
	_cat_head.add_child(_open_eyes)
	for i in [-1, 1]:
		var lid := _box(_closed_eyes, Vector3(i * 0.13, 0.03, 0.224), Vector3(0.10, 0.013, 0.017), "trim", true)
		lid.rotation.z = i * 0.14
		_ball(_open_eyes, Vector3(i * 0.13, 0.043, 0.224), Vector3(0.125, 0.124, 0.083), "cat_eye")
		_ball(_open_eyes, Vector3(i * 0.13, 0.045, 0.266), Vector3(0.024, 0.088, 0.016), "trim")
		var brow := _box(_open_eyes, Vector3(i * .130, .106, .255), Vector3(.123, .032, .027), "cat_stripe", true)
		brow.rotation.z = i * .31
	set_cat_awake(false)


func set_cat_awake(value: bool) -> void:
	if _cat == null or _cat_awake == value and _open_eyes.visible == value:
		return
	_cat_awake = value
	_open_eyes.visible = value
	_closed_eyes.visible = not value
	if value:
		_cat_seconds = 0.0


func _process(delta: float) -> void:
	if _cat == null:
		return
	_cat_seconds += delta
	_cat_body.scale.y = .43 + (.045 if _cat_awake else .014) * sin(_cat_seconds * (10.0 if _cat_awake else 1.9))
	_cat_head.position.y = lerpf(_cat_head.position.y, 0.40 if _cat_awake else 0.24 + 0.012 * sin(_cat_seconds * 1.9), minf(delta * 12.0, 1.0))
	_cat_head.rotation.x = lerpf(_cat_head.rotation.x, -0.35 if _cat_awake else 0.02, minf(delta * 9.0, 1.0))
	_cat_tail.rotation.y = 0.28 * sin(_cat_seconds * (7.0 if _cat_awake else 0.86)) - 0.34
