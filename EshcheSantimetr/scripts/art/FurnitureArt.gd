@tool
class_name FurnitureArt
extends RigidBody3D
## Meter-scale furniture designs. Catalog grip points are local to the body.

const SOFAS: Array[StringName] = [&"sofa", &"sofa_fir", &"sofa_berry"]
const ORDER: Array[StringName] = [
	&"sofa", &"sofa_fir", &"sofa_berry", &"armchair", &"wardrobe", &"bed",
	&"fridge", &"washer", &"table", &"tv", &"piano", &"samovar"
]
const SOFA_BOXES := [
	[Vector3(2.23, 0.30, 0.99), Vector3(0, -0.28, 0)],
	[Vector3(2.23, 0.39, 0.26), Vector3(0, 0.235, -0.365)],
	[Vector3(0.25, 0.29, 0.74), Vector3(-0.99, -0.025, 0.10)],
	[Vector3(0.25, 0.29, 0.74), Vector3(0.99, -0.025, 0.10)]
]
const SOFA_DATA := [Vector3(2.24, 0.86, 0.99), 24.0, Vector3(0, -0.13, 0.045),
	Vector3(-1.08, -0.035, 0.045), Vector3(1.08, -0.035, 0.045)]
const TITLES := {
	&"sofa": ["Диван «Рябина»", "Rowan Sofa"],
	&"sofa_fir": ["Диван «Пихта»", "Fir Sofa"],
	&"sofa_berry": ["Диван «Смородина»", "Currant Sofa"],
	&"armchair": ["Кресло «Кулиса»", "Backstage Armchair"],
	&"wardrobe": ["Шкаф «Антресоль»", "Mezzanine Wardrobe"],
	&"bed": ["Кровать «Полусон»", "Half-Asleep Bed"],
	&"fridge": ["Холодильник «Фьорд»", "Fjord Fridge"],
	&"washer": ["Стиральная машина «Прибой»", "Surf Washer"],
	&"table": ["Стол «Гости к семи»", "Dinner at Seven Table"],
	&"tv": ["Телевизор «Вечер»", "Evening Television"],
	&"piano": ["Пианино «Репетиция»", "Rehearsal Piano"],
	&"samovar": ["Самовар «Чай до потолка»", "Ceiling-High Samovar"],
}
const DATA := {
	&"sofa": SOFA_DATA, &"sofa_fir": SOFA_DATA, &"sofa_berry": SOFA_DATA,
	&"armchair": [Vector3(1.10, 0.99, 1.02), 16.0, Vector3(0, -0.11, -0.09), Vector3(-0.51, -0.04, 0), Vector3(0.51, -0.04, 0)],
	&"wardrobe": [Vector3(1.50, 2.12, 0.70), 54.0, Vector3(0, -0.15, -0.02), Vector3(-0.72, -0.17, 0), Vector3(0.72, -0.17, 0)],
	&"bed": [Vector3(1.62, 1.12, 2.24), 37.0, Vector3(0, -0.26, -0.12), Vector3(0, -0.27, -1.08), Vector3(0, -0.27, 1.08)],
	&"fridge": [Vector3(0.85, 1.97, 0.87), 65.0, Vector3(0, -0.31, -0.16), Vector3(-0.39, -0.12, 0), Vector3(0.39, -0.12, 0)],
	&"washer": [Vector3(0.79, 0.96, 0.84), 58.0, Vector3(0, -0.18, 0.06), Vector3(-0.37, -0.09, 0), Vector3(0.37, -0.09, 0)],
	&"table": [Vector3(1.84, 0.80, 1.00), 28.0, Vector3(0, 0.15, 0), Vector3(-0.88, 0.31, 0), Vector3(0.88, 0.31, 0)],
	&"tv": [Vector3(0.99, 0.75, 0.75), 33.0, Vector3(-0.11, -0.03, 0.11), Vector3(-0.46, -0.10, 0), Vector3(0.46, -0.10, 0)],
	&"piano": [Vector3(1.65, 1.37, 0.78), 118.0, Vector3(0, -0.24, -0.23), Vector3(-0.79, -0.24, -0.07), Vector3(0.79, -0.24, -0.07)],
	&"samovar": [Vector3(1.86, 2.25, 1.57), 47.0, Vector3(0, -0.37, 0.05), Vector3(-0.83, -0.19, 0), Vector3(0.83, -0.19, 0)],
}

static var _boxes: Dictionary[Vector3, BoxMesh] = {}
static var _finishes: Dictionary[Vector4, StandardMaterial3D] = {}

@export_enum("sofa", "sofa_fir", "sofa_berry", "armchair", "wardrobe", "bed", "fridge", "washer", "table", "tv", "piano", "samovar") var item_id := "sofa":
	set(value):
		item_id = value
		_request_rebuild()
@export_range(0, 1, 1) var quality := 1:
	set(value):
		quality = value
		_request_rebuild()

var _rebuild_queued := false


static func ids() -> Array[StringName]:
	return ORDER.duplicate()


static func describe(id: StringName) -> Dictionary:
	if not DATA.has(id):
		return {}
	var entry: Array = DATA[id]
	var names: Array = TITLES[id]
	var grips: Array[Vector3] = [entry[3], entry[4]]
	return {"id": id, "title_ru": names[0], "title_en": names[1], "dimensions": entry[0],
		"mass": entry[1], "center_of_mass": entry[2], "grips": grips}


static func make_prop(id: StringName, fidelity: int = 1, frozen: bool = true) -> RigidBody3D:
	var body := FurnitureArt.new()
	body.item_id = String(id)
	body.quality = clampi(fidelity, 0, 1)
	body.freeze = frozen
	body.name = id
	return body


static func build_visual(root: Node3D, id: StringName, fidelity: int = 1) -> void:
	if id in SOFAS:
		SofaModel.build(root, id, fidelity)
		return
	match id:
		&"armchair": _armchair(root, fidelity)
		&"wardrobe": _wardrobe(root, fidelity)
		&"bed": _bed(root, fidelity)
		&"fridge": _fridge(root, fidelity)
		&"washer": _washer(root, fidelity)
		&"table": _table(root, fidelity)
		&"tv": _television(root, fidelity)
		&"piano": _piano(root, fidelity)
		&"samovar": _samovar(root, fidelity)


func _ready() -> void:
	_rebuild()


func _request_rebuild() -> void:
	if not is_node_ready() or _rebuild_queued:
		return
	_rebuild_queued = true
	_rebuild.call_deferred()


func _rebuild() -> void:
	_rebuild_queued = false
	for child: Node in get_children():
		if child.has_meta(&"generated_furniture"):
			remove_child(child)
			child.queue_free()
	var id := StringName(item_id)
	var spec := describe(id)
	if spec.is_empty():
		return
	mass = spec["mass"]
	center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM
	center_of_mass = spec["center_of_mass"]
	collision_layer = 8
	collision_mask = 1 | 2 | 4 | 8
	continuous_cd = not freeze
	var model := Node3D.new()
	model.name = "GeneratedFurniture"
	model.set_meta(&"generated_furniture", true)
	add_child(model)
	build_visual(model, id, quality)
	for grip: Vector3 in spec["grips"]:
		var marker := Marker3D.new()
		marker.name = "GripA" if get_node_or_null("GripA") == null else "GripB"
		marker.position = grip
		marker.set_meta(&"generated_furniture", true)
		add_child(marker)
	_add_shapes(id, spec["dimensions"])


func _add_shapes(id: StringName, dimensions: Vector3) -> void:
	var boxes: Array
	if id in SOFAS:
		boxes = SOFA_BOXES
	else:
		match id:
			&"bed":
				boxes = [[Vector3(1.59, 0.55, 2.19), Vector3(0, -0.28, 0)],
					[Vector3(1.62, 0.55, 0.16), Vector3(0, 0.275, -1.02)]]
			&"table":
				boxes = [[Vector3(1.84, 0.16, 1.00), Vector3(0, 0.32, 0)]]
				for x: float in [-0.73, 0.73]:
					for z: float in [-0.34, 0.34]:
						boxes.append([Vector3(0.15, 0.65, 0.15), Vector3(x, -0.073, z)])
			&"piano":
				boxes = [[Vector3(1.59, 1.36, 0.52), Vector3(0, 0, -0.12)],
					[Vector3(1.65, 0.22, 0.29), Vector3(0, -0.08, 0.22)]]
			&"samovar":
				var belly := CylinderShape3D.new()
				belly.radius = 0.68
				belly.height = 1.32
				_add_shape(belly, Vector3(0, -0.10, 0))
				boxes = [[Vector3(0.96, 0.21, 0.96), Vector3(0, -1.02, 0)],
					[Vector3(0.75, 0.56, 0.75), Vector3(0, 0.79, 0)],
					[Vector3(0.30, 0.23, 0.31), Vector3(0.78, -0.16, 0)],
					[Vector3(0.30, 0.23, 0.31), Vector3(-0.78, -0.16, 0)]]
			_:
				boxes = [[dimensions, Vector3.ZERO]]
	for box: Array in boxes:
		var shape := BoxShape3D.new()
		shape.size = box[0]
		_add_shape(shape, box[1])


func _add_shape(shape: Shape3D, center: Vector3) -> void:
	var collision := CollisionShape3D.new()
	collision.shape = shape
	collision.position = center
	collision.set_meta(&"generated_furniture", true)
	add_child(collision)


static func _color(hex: String, roughness: float = 0.65, metallic: float = 0.0, timber: bool = false) -> StandardMaterial3D:
	var shade := Color(hex)
	var key := Vector4(float(shade.to_rgba32()), roughness, metallic, float(timber))
	if _finishes.has(key):
		return _finishes[key]
	var finish := StandardMaterial3D.new()
	finish.albedo_color = shade
	finish.roughness = roughness
	finish.metallic = metallic
	if timber and ResourceLoader.exists("res://materials/timber.png"):
		finish.albedo_texture = load("res://materials/timber.png") as Texture2D
		finish.normal_texture = load("res://materials/timber_normal.png") as Texture2D
		finish.normal_enabled = finish.normal_texture != null
		finish.normal_scale = 0.33
		finish.uv1_scale = Vector3(1.6, 1.6, 1.6)
		finish.uv1_triplanar = true
		finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_finishes[key] = finish
	return finish


static func _block(root: Node3D, size: Vector3, pos: Vector3, finish: Material) -> MeshInstance3D:
	if not _boxes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		_boxes[size] = mesh
	return _instance(root, _boxes[size], pos, finish)


static func _bevel(root: Node3D, size: Vector3, pos: Vector3, radius: float, finish: StandardMaterial3D) -> MeshInstance3D:
	return SofaModel.beveled_box(root, size, pos, radius, finish)


static func _cylinder(root: Node3D, radii: Vector2, height: float, pos: Vector3, finish: Material, sides: int = 16) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radii.x
	mesh.bottom_radius = radii.y
	mesh.height = height
	mesh.rings = 0
	mesh.radial_segments = sides
	return _instance(root, mesh, pos, finish)


static func _oval(root: Node3D, size: Vector3, pos: Vector3, finish: Material, detail: int) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radial_segments = 24 if detail > 0 else 14
	mesh.rings = 9 if detail > 0 else 5
	var instance := _instance(root, mesh, pos, finish)
	instance.scale = size
	return instance


static func _instance(root: Node3D, mesh: Mesh, pos: Vector3, finish: Material) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.position = pos
	instance.material_override = finish
	root.add_child(instance)
	return instance


static func _stripe(root: Node3D, size: Vector3, start: Vector3, spacing: Vector3, count: int, finish: Material) -> void:
	if not _boxes.has(size):
		var mesh := BoxMesh.new()
		mesh.size = size
		_boxes[size] = mesh
	var repeated := MultiMesh.new()
	repeated.transform_format = MultiMesh.TRANSFORM_3D
	repeated.mesh = _boxes[size]
	repeated.instance_count = count
	for i in count:
		repeated.set_instance_transform(i, Transform3D(Basis.IDENTITY, start + spacing * i))
	var group := MultiMeshInstance3D.new()
	group.multimesh = repeated
	group.material_override = finish
	root.add_child(group)


static func _wood_feet(root: Node3D, radius: float, delta: Vector3, center_y: float, height: float, finish: Material) -> void:
	for side: float in [-1.0, 1.0]:
		for front: float in [-1.0, 1.0]:
			var foot := _cylinder(root, Vector2(radius, radius * 0.74), height, Vector3(side * delta.x, center_y, front * delta.z), finish, 10)
			foot.rotation.z = side * 0.10


static func _armchair(root: Node3D, detail: int) -> void:
	var frame := SofaModel.finish(Color("6a4250"), 0.93, true)
	var cushion := SofaModel.finish(Color("a35b6b"), 0.91, true)
	var welt := _color("c6878a", 0.91)
	var timber := _color("52382f", 0.64, 0.0, true)
	var handle := _color("c48a51", 0.51, 0.34)
	_bevel(root, Vector3(1.06, 0.25, 0.99), Vector3(0, -0.265, 0), 0.105, frame)
	_bevel(root, Vector3(0.69, 0.19, 0.70), Vector3(0, -0.09, 0.085), 0.081, cushion)
	_bevel(root, Vector3(0.67, 0.018, 0.012), Vector3(0, -0.083, 0.432), 0.005, welt)
	var back := _bevel(root, Vector3(0.91, 0.62, 0.24), Vector3(0, 0.139, -0.315), 0.095, cushion)
	back.rotation.x = -0.18
	for side: float in [-1.0, 1.0]:
		_bevel(root, Vector3(0.24, 0.34, 0.84), Vector3(side * 0.42, -0.032, 0.016), 0.103, frame)
		_bevel(root, Vector3(0.042, 0.067, 0.156), Vector3(side * 0.521, -0.063, 0.035), 0.018, handle)
		if detail > 0:
			_bevel(root, Vector3(0.13, 0.019, 0.59), Vector3(side * 0.41, 0.129, 0.018), 0.008, welt)
	_wood_feet(root, 0.055, Vector3(0.39, 0, 0.335), -0.436, 0.118, timber)
	if detail > 0:
		for i in 3:
			var button := _cylinder(back, Vector2(0.021, 0.024), 0.017, Vector3((i - 1) * 0.213, 0.045, 0.123), frame, 10)
			button.rotation.x = PI * 0.5


static func _wardrobe(root: Node3D, detail: int) -> void:
	var walnut := _color("674436", 0.68, 0.0, true)
	var endgrain := _color("3f322f", 0.80, 0.0, true)
	var plantain := _color("a47553", 0.64, 0.0, true)
	var bronze := _color("c99456", 0.43, 0.46)
	var panel := _color("405d54", 0.73)
	_bevel(root, Vector3(1.46, 1.94, 0.63), Vector3(0, 0.038, -0.022), 0.051, walnut)
	_bevel(root, Vector3(1.50, 0.12, 0.68), Vector3(0, 0.986, -0.014), 0.029, endgrain)
	_bevel(root, Vector3(1.49, 0.15, 0.66), Vector3(0, -0.904, -0.012), 0.026, endgrain)
	_wood_feet(root, 0.052, Vector3(0.58, 0, 0.224), -1.02, 0.08, endgrain)
	for side: float in [-1.0, 1.0]:
		var x := side * 0.358
		_bevel(root, Vector3(0.692, 1.68, 0.091), Vector3(x, 0.018, 0.278), 0.027, plantain)
		_bevel(root, Vector3(0.507, 1.54, 0.028), Vector3(x, 0.017, 0.323), 0.017, walnut)
		var pull_x := side * 0.069
		_bevel(root, Vector3(0.029, 0.26, 0.040), Vector3(pull_x, -0.14, 0.326), 0.013, endgrain)
		_bevel(root, Vector3(0.027, 0.196, 0.037), Vector3(pull_x, -0.14, 0.349), 0.011, bronze)
		if detail > 0:
			_block(root, Vector3(0.410, 0.025, 0.010), Vector3(x, 0.681, 0.339), panel)
			_block(root, Vector3(0.410, 0.025, 0.010), Vector3(x, -0.652, 0.339), panel)
			_stripe(root, Vector3(0.014, 0.28, 0.012), Vector3(x - 0.18, 0.377, 0.338), Vector3(0.040, 0, 0), 10, endgrain)


static func _bed(root: Node3D, detail: int) -> void:
	var timber := _color("78513c", 0.68, 0.0, true)
	var edge := _color("a87954", 0.65, 0.0, true)
	var ivory := SofaModel.finish(Color("e2cdb0"), 0.97, true)
	var cover := SofaModel.finish(Color("507e73"), 0.95, true)
	var stripe := _color("95a78d", 0.94)
	_bevel(root, Vector3(1.59, 0.23, 2.19), Vector3(0, -0.321, 0), 0.04, timber)
	_bevel(root, Vector3(1.56, 0.22, 2.06), Vector3(0, -0.177, 0.018), 0.087, ivory)
	_bevel(root, Vector3(1.61, 0.70, 0.165), Vector3(0, 0.194, -1.028), 0.06, timber)
	_bevel(root, Vector3(1.54, 0.055, 0.18), Vector3(0, 0.521, -1.029), 0.024, edge)
	_bevel(root, Vector3(1.53, 0.128, 1.34), Vector3(0, -0.058, 0.350), 0.047, cover)
	_bevel(root, Vector3(1.55, 0.128, 0.110), Vector3(0, -0.116, 0.998), 0.039, cover)
	_wood_feet(root, 0.075, Vector3(0.65, 0, 0.86), -0.479, 0.157, edge)
	for side: float in [-1.0, 1.0]:
		var pillow := _bevel(root, Vector3(0.66, 0.133, 0.44), Vector3(side * 0.371, -0.027, -0.734), 0.062, ivory)
		pillow.rotation.y = side * 0.055
	if detail > 0:
		_stripe(root, Vector3(1.38, 0.011, 0.019), Vector3(0, 0.005, 0.69), Vector3(0, 0, 0.055), 4, stripe)
		_stripe(root, Vector3(0.025, 0.37, 0.020), Vector3(-0.57, 0.237, -0.938), Vector3(0.083, 0, 0), 15, edge)


static func _fridge(root: Node3D, detail: int) -> void:
	var shell := _color("41665f", 0.35, 0.19)
	var paint := _color("5c9384", 0.32, 0.13)
	var mint := _color("83aca0", 0.37, 0.14)
	var chrome := _color("d2c3a2", 0.39, 0.51)
	var gasket := _color("2c4543", 0.87)
	var metal := _color("303638", 0.58, 0.17)
	_bevel(root, Vector3(0.814, 1.91, 0.738), Vector3(0, 0.007, -0.040), 0.099, shell)
	_bevel(root, Vector3(0.818, 0.53, 0.141), Vector3(0, 0.678, 0.273), 0.067, mint)
	_bevel(root, Vector3(0.819, 1.31, 0.151), Vector3(0, -0.260, 0.279), 0.070, paint)
	_block(root, Vector3(0.747, 0.024, 0.062), Vector3(0, 0.411, 0.273), gasket)
	_bevel(root, Vector3(0.823, 0.085, 0.756), Vector3(0, -0.94, -0.032), 0.035, metal)
	for y: float in [0.595, 0.244]:
		_bevel(root, Vector3(0.050, 0.173, 0.045), Vector3(-0.303, y, 0.347), 0.018, gasket)
		_bevel(root, Vector3(0.041, 0.161, 0.058), Vector3(-0.303, y, 0.374), 0.017, chrome)
	_bevel(root, Vector3(0.168, 0.041, 0.017), Vector3(0.238, 0.802, 0.336), 0.008, chrome)
	if detail > 0:
		_bevel(root, Vector3(0.648, 0.34, 0.057), Vector3(0, -0.669, -0.407), 0.025, metal)
		_stripe(root, Vector3(0.54, 0.013, 0.018), Vector3(0, -0.792, -0.439), Vector3(0, 0.031, 0), 9, chrome)


static func _washer(root: Node3D, detail: int) -> void:
	var enamel := _color("d4c9a9", 0.37, 0.12)
	var edge := _color("a4967f", 0.53, 0.22)
	var chrome := _color("b8b2a1", 0.33, 0.48)
	var graphite := _color("333c3c", 0.62, 0.17)
	var glass := _color("486d70", 0.20, 0.30)
	var tide := _color("7daba5", 0.37, 0.15)
	var warning := _color("a44933", 0.46, 0.08)
	_bevel(root, Vector3(0.774, 0.889, 0.75), Vector3(0, -0.018, -0.014), 0.061, enamel)
	_bevel(root, Vector3(0.766, 0.078, 0.744), Vector3(0, 0.440, -0.011), 0.034, edge)
	_block(root, Vector3(0.663, 0.111, 0.010), Vector3(0, 0.308, 0.364), chrome)
	_block(root, Vector3(0.214, 0.055, 0.014), Vector3(-0.208, 0.316, 0.372), enamel)
	_block(root, Vector3(0.096, 0.031, 0.015), Vector3(0.099, 0.316, 0.373), graphite)
	_dial(root, Vector2(0.035, 0.041), 0.037, Vector3(0.244, 0.315, 0.378), graphite, 16)
	_dial(root, Vector2(0.267, 0.277), 0.063, Vector3(0, -0.061, 0.368), graphite, 24)
	_dial(root, Vector2(0.237, 0.263), 0.030, Vector3(0, -0.061, 0.392), chrome, 24)
	_dial(root, Vector2(0.191, 0.207), 0.028, Vector3(0, -0.061, 0.405), glass, 24)
	_bevel(root, Vector3(0.031, 0.092, 0.028), Vector3(0.219, -0.060, 0.410), 0.012, enamel)
	if detail > 0:
		_block(root, Vector3(0.090, 0.017, 0.008), Vector3(-0.095, 0.035, 0.421), tide).rotation.z = 0.37
		for x: float in [0.075, 0.095, 0.116]:
			_block(root, Vector3(0.008, 0.008, 0.008), Vector3(x, 0.317, 0.382), warning if x > 0.10 else tide)
		_stripe(root, Vector3(0.015, 0.072, 0.012), Vector3(-0.204, -0.318, -0.393), Vector3(0.051, 0, 0), 9, graphite)


static func _dial(root: Node3D, radii: Vector2, height: float, pos: Vector3, material: Material, sides: int) -> MeshInstance3D:
	var dial := _cylinder(root, radii, height, pos, material, sides)
	dial.rotation.x = PI * 0.5
	return dial


static func _table(root: Node3D, detail: int) -> void:
	var veneer := _color("bb875c", 0.55, 0.0, true)
	var edge := _color("695046", 0.68, 0.0, true)
	var sage := _color("415e53", 0.68)
	var brass := _color("b58f5e", 0.41, 0.43)
	_bevel(root, Vector3(1.84, 0.124, 1.00), Vector3(0, 0.325, 0), 0.055, veneer)
	_bevel(root, Vector3(1.60, 0.104, 0.79), Vector3(0, 0.238, 0), 0.029, edge)
	for x: float in [-0.73, 0.73]:
		for z: float in [-0.34, 0.34]:
			var position := Vector3(x, -0.083, z)
			var leg := _bevel(root, Vector3(0.126, 0.63, 0.126), position, 0.023, sage)
			if detail > 0:
				_bevel(leg, Vector3(0.133, 0.050, 0.133), Vector3(0, -0.281, 0), 0.013, brass)
	if detail > 0:
		for side: float in [-1.0, 1.0]:
			var inlay := _block(root, Vector3(1.61, 0.011, 0.023), Vector3(0, 0.389, side * 0.36), edge)
			inlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _television(root: Node3D, detail: int) -> void:
	var cabinet := _color("624539", 0.52, 0.0, true)
	var bakelite := _color("43363b", 0.56, 0.06)
	var rubber := _color("2f3131", 0.72)
	var glass := _color("48666a", 0.20, 0.16)
	var shine := _color("6e898a", 0.48)
	var champagne := _color("c4a172", 0.41, 0.31)
	_bevel(root, Vector3(0.985, 0.662, 0.632), Vector3(0, 0.032, 0.018), 0.095, cabinet)
	_bevel(root, Vector3(0.893, 0.546, 0.142), Vector3(0, 0.018, -0.305), 0.066, bakelite)
	_bevel(root, Vector3(0.923, 0.584, 0.082), Vector3(0, 0.030, 0.317), 0.038, champagne)
	_bevel(root, Vector3(0.688, 0.518, 0.075), Vector3(-0.104, 0.032, 0.335), 0.036, rubber)
	_bevel(root, Vector3(0.62, 0.445, 0.072), Vector3(-0.105, 0.035, 0.349), 0.035, glass)
	_bevel(root, Vector3(0.175, 0.522, 0.052), Vector3(0.343, 0.035, 0.345), 0.025, bakelite)
	_dial(root, Vector2(0.040, 0.050), 0.039, Vector3(0.343, 0.215, 0.373), champagne, 12)
	_dial(root, Vector2(0.028, 0.037), 0.030, Vector3(0.343, 0.094, 0.374), champagne, 12)
	_wood_feet(root, 0.051, Vector3(0.358, 0, 0.266), -0.337, 0.072, rubber)
	if detail > 0:
		_stripe(root, Vector3(0.112, 0.011, 0.013), Vector3(0.343, -0.012, 0.374), Vector3(0, -0.025, 0), 7, rubber)
		_block(root, Vector3(0.101, 0.010, 0.006), Vector3(-0.296, 0.147, 0.387), shine).rotation.z = 0.20
		_stripe(root, Vector3(0.70, 0.015, 0.013), Vector3(0, 0.15, -0.377), Vector3(0, -0.043, 0), 7, rubber)


static func _piano(root: Node3D, detail: int) -> void:
	var walnut := _color("66443b", 0.57, 0.0, true)
	var dark := _color("443436", 0.57, 0.0, true)
	var surround := _color("89614d", 0.57, 0.0, true)
	var ivory := _color("ead8b9", 0.49)
	var black := _color("35333a", 0.44)
	var brass := _color("bd9556", 0.41, 0.44)
	var felt := _color("974e56", 0.93)
	_bevel(root, Vector3(1.59, 1.30, 0.49), Vector3(0, -0.022, -0.122), 0.043, walnut)
	_bevel(root, Vector3(1.65, 0.084, 0.57), Vector3(0, 0.642, -0.100), 0.037, dark)
	_bevel(root, Vector3(1.46, 0.54, 0.070), Vector3(0, 0.306, 0.124), 0.022, surround)
	_bevel(root, Vector3(1.43, 0.35, 0.070), Vector3(0, -0.432, 0.123), 0.022, dark)
	_bevel(root, Vector3(1.65, 0.14, 0.326), Vector3(0, -0.097, 0.224), 0.038, dark)
	_bevel(root, Vector3(1.38, 0.055, 0.235), Vector3(0, -0.055, 0.246), 0.016, black)
	_stripe(root, Vector3(0.067, 0.026, 0.201), Vector3(-0.632, -0.014, 0.250), Vector3(0.070, 0, 0), 19, ivory)
	for i in 18:
		if i % 7 not in [2, 6]:
			_block(root, Vector3(0.039, 0.039, 0.119), Vector3(-0.597 + i * 0.07, 0.002, 0.206), black)
	for side: float in [-1.0, 1.0]:
		_bevel(root, Vector3(0.136, 0.51, 0.104), Vector3(side * 0.691, -0.402, 0.271), 0.018, dark)
	for x: float in [-0.097, 0.0, 0.097]:
		_bevel(root, Vector3(0.056, 0.03, 0.175), Vector3(x, -0.62, 0.218), 0.013, brass)
	if detail > 0:
		_block(root, Vector3(1.307, 0.015, 0.028), Vector3(0, 0.010, 0.143), felt)
		_bevel(root, Vector3(0.32, 0.045, 0.031), Vector3(0, 0.366, 0.167), 0.009, brass)
		for side: float in [-1.0, 1.0]:
			var line := _block(root, Vector3(0.014, 0.368, 0.009), Vector3(side * 0.626, 0.311, 0.16), brass)
			line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _samovar(root: Node3D, detail: int) -> void:
	var copper := _color("b7844e", 0.39, 0.43)
	var rim := _color("d2ad6f", 0.40, 0.46)
	var bronze := _color("715548", 0.52, 0.35)
	var glaze := _color("3f7269", 0.47, 0.18)
	var enamel := _color("8d5464", 0.53, 0.06)
	var stamp := _color("e0c397", 0.65)
	_bevel(root, Vector3(0.96, 0.159, 0.94), Vector3(0, -1.032, 0), 0.068, glaze)
	_cylinder(root, Vector2(0.302, 0.426), 0.273, Vector3(0, -0.87, 0), bronze)
	_cylinder(root, Vector2(0.468, 0.320), 0.13, Vector3(0, -0.707, 0), rim)
	_oval(root, Vector3(1.37, 1.39, 1.34), Vector3(0, -0.101, 0), copper, detail)
	_cylinder(root, Vector2(0.393, 0.421), 0.064, Vector3(0, 0.519, 0), bronze, 24)
	_cylinder(root, Vector2(0.289, 0.416), 0.132, Vector3(0, 0.579, 0), rim, 24)
	_cylinder(root, Vector2(0.260, 0.212), 0.178, Vector3(0, 0.727, 0), glaze, 20)
	_cylinder(root, Vector2(0.281, 0.248), 0.026, Vector3(0, 0.837, 0), rim, 20)
	_cylinder(root, Vector2(0.072, 0.055), 0.125, Vector3(0, 0.919, 0), bronze, 12)
	_oval(root, Vector3(0.192, 0.208, 0.192), Vector3(0, 1.016, 0), enamel, detail)
	for side: float in [-1.0, 1.0]:
		for edge: float in [-1.0, 1.0]:
			_bevel(root, Vector3(0.29, 0.089, 0.083), Vector3(side * 0.716, -0.178, edge * 0.124), 0.026, bronze)
		_bevel(root, Vector3(0.127, 0.102, 0.339), Vector3(side * 0.846, -0.175, 0), 0.049, glaze)
	_dial(root, Vector2(0.065, 0.097), 0.133, Vector3(0, -0.231, 0.698), bronze, 14)
	_cylinder(root, Vector2(0.071, 0.048), 0.153, Vector3(0, -0.291, 0.759), rim, 14)
	_cylinder(root, Vector2(0.035, 0.047), 0.120, Vector3(0, -0.149, 0.721), bronze, 12)
	_bevel(root, Vector3(0.191, 0.059, 0.083), Vector3(0, -0.082, 0.722), 0.022, enamel)
	if detail > 0:
		_dial(root, Vector2(0.085, 0.090), 0.027, Vector3(0, 0.159, 0.625), bronze, 14)
		_dial(root, Vector2(0.061, 0.066), 0.014, Vector3(0, 0.159, 0.639), stamp, 14)
		for i in 12:
			var angle := TAU * float(i) / 12
			var bead := Vector3(cos(angle) * 0.362, 0.566, sin(angle) * 0.362)
			_oval(root, Vector3(0.057, 0.042, 0.057), bead, glaze, 0)
