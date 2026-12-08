class_name SceneryKit
extends RefCounted
## Modular scenery. Metres, Y up. Facades face +Z and sit on their lower edge.

const PALETTE := {
	"ink": "#292e31", "pine": "#215754", "mint": "#6d9e86",
	"linen": "#ebd9b6", "ivory": "#f8e6c6", "honey": "#e5aa4a",
	"ochre": "#bb792c", "brick": "#a7523f", "plum": "#5c3d50",
	"wood": "#724935", "steel": "#7e8d90", "blue": "#537483",
	"night": "#263d53", "glass": "#a2c6bd",
}

static var _meshes: Dictionary = {}
static var _materials: Dictionary = {}

var _parts: Dictionary = {}
var _quality: int
var _variant: int

static func make(id: StringName, quality: int = 0, variant: int = 0) -> Node3D:
	var kit := SceneryKit.new()
	kit._quality = quality
	kit._variant = variant
	var scene := Node3D.new()
	scene.name = String(id).to_pascal_case()
	match id:
		&"window": kit._window()
		&"door": kit._door()
		&"kitchen": kit._cabinet(true)
		&"sideboard": kit._cabinet(false)
		&"lift": kit._lift()
		&"facade": kit._facade()
		&"van": kit._vehicle(true)
		&"car": kit._vehicle(false)
		&"lamp": kit._lamp()
		&"bin": kit._bin()
		&"fence": kit._fence()
		&"tree": kit._tree()
		&"sign": kit._road_sign()
		&"trolley": kit._trolley()
		&"banana": kit._banana()
		&"plant": kit._plant()
		&"clock": kit._clock()
		&"power_box": kit._power_box()
		&"runner": kit._runner()
	kit._finish(scene)
	return scene

static func make_static(id: StringName, quality: int = 0, variant: int = 0) -> StaticBody3D:
	var visual := make(id, quality, variant)
	var body := StaticBody3D.new()
	body.name = visual.name
	body.collision_layer = 1
	body.collision_mask = 0
	body.add_child(visual)
	var bounds := _proxy_dimensions(id, variant)
	if bounds != Vector3.ZERO:
		var shape := BoxShape3D.new()
		shape.size = bounds
		var collider := CollisionShape3D.new()
		collider.shape = shape
		collider.position.y = bounds.y * 0.5
		if id == &"facade":
			collider.position.z = -0.43
		body.add_child(collider)
	return body

static func _proxy_dimensions(id: StringName, variant: int) -> Vector3:
	match id:
		&"window": return Vector3(2.03, 1.37, .13)
		&"door": return Vector3(.96, 2.06, .12)
		&"kitchen": return Vector3(1.88, .91, .64)
		&"sideboard": return Vector3(1.88, .91, .62)
		&"lift": return Vector3(1.88, 2.44, .14)
		&"facade": return Vector3(4.10, 1.85 * (2 + posmod(variant, 2)) + .42, 1.0)
		&"van": return Vector3(1.66, 2.20, 3.28)
		&"car": return Vector3(1.56, 1.43, 2.84)
		&"lamp": return Vector3(.09, 1.56, .09)
		&"bin": return Vector3(.78, .82, .59)
		&"fence": return Vector3(2.33, 1.02, .112)
		&"tree": return Vector3(.19, 1.54, .20)
		&"sign": return Vector3(.07, 1.56, .06)
		&"trolley": return Vector3(.68, 1.17, .46)
		&"banana": return Vector3(.41, .113, .09)
		&"plant": return Vector3(.44, .34, .44)
		&"clock": return Vector3(.49, .49, .08)
		&"power_box": return Vector3(.51, .54, .12)
		&"runner": return Vector3(1.29, .012, 2.17)
	return Vector3.ZERO

func _mesh(kind: StringName) -> Mesh:
	var key := "%s_%d" % [kind, int(_quality >= 2)]
	if not _meshes.has(key):
		var radial := 16 if _quality >= 2 else 10
		match kind:
			&"sphere":
				var ball := SphereMesh.new()
				ball.radial_segments = radial
				ball.rings = 9 if _quality >= 2 else 5
				ball.height = 1.0
				_meshes[key] = ball
			&"round", &"cone":
				var drum := CylinderMesh.new()
				drum.radial_segments = radial
				drum.rings = 1
				drum.height = 1.0
				drum.top_radius = 0.28 if kind == &"cone" else 0.5
				_meshes[key] = drum
			_:
				var block := BoxMesh.new()
				block.size = Vector3.ONE
				_meshes[key] = block
	return _meshes[key]

func _material(finish: String) -> Material:
	if not _materials.has(finish):
		var ink := StandardMaterial3D.new()
		ink.albedo_color = Color(PALETTE.get(finish, finish))
		ink.roughness = 0.82
		if finish in ["glass", "steel"]:
			ink.roughness = 0.38
			ink.metallic = 0.12
		if finish == "ivory":
			ink.emission_enabled = true
			ink.emission = Color("#d4a980")
			ink.emission_energy_multiplier = 0.12
		_materials[finish] = ink
	return _materials[finish]

func _part(p: Vector3, size: Vector3, finish: String, kind: StringName = &"box", angles := Vector3.ZERO) -> void:
	var key := "%s/%s" % [kind, finish]
	if not _parts.has(key):
		_parts[key] = {"kind": kind, "finish": finish, "transforms": []}
	var transform := Transform3D(Basis.from_euler(angles).scaled_local(size), p)
	_parts[key].transforms.append(transform)

func _finish(scene: Node3D) -> void:
	for key: String in _parts:
		var group: Dictionary = _parts[key]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.mesh = _mesh(group.kind)
		var transforms: Array = group.transforms
		batch.instance_count = transforms.size()
		for i in transforms.size():
			batch.set_instance_transform(i, transforms[i])
		var painted := MultiMeshInstance3D.new()
		painted.multimesh = batch
		painted.material_override = _material(group.finish)
		painted.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		scene.add_child(painted)

func _window() -> void:
	var night := _variant % 2 == 1
	_part(Vector3(0, .66, 0), Vector3(1.86, 1.32, .09), "wood")
	_part(Vector3(0, .67, .054), Vector3(1.70, 1.14, .018), "night" if night else "blue")
	_part(Vector3(-.44, .96, .069), Vector3(.20, .20, .009), "ivory" if night else "honey", &"round", Vector3(PI / 2.0, 0, 0))
	for i in 6:
		var x := -.69 + i * .271
		var h := .21 + (i * 3 % 5) * .074
		_part(Vector3(x, h / 2.0 + .115, .072), Vector3(.245, h, .019), "blue" if night else "pine")
		if _quality > 0 and i % 2 == 0:
			_part(Vector3(x, h * .65 + .13, .086), Vector3(.075, .047, .01), "honey" if night else "mint")
	_part(Vector3(0, .69, .105), Vector3(.055, 1.14, .06), "linen")
	_part(Vector3(0, .67, .105), Vector3(1.70, .056, .06), "linen")
	_part(Vector3(0, .06, .132), Vector3(2.03, .11, .26), "linen")
	for side: int in [-1, 1]:
		for fold in (2 if _quality == 0 else 4):
			var x := side * (.72 + fold * .106)
			var drape := 1.13 - .03 * fold
			_part(Vector3(x, .12 + drape * .5, .15), Vector3(.17, drape, .081), "plum" if night else "brick", &"round")
	_part(Vector3(0, 1.39, .142), Vector3(2.20, .039, .04), "ochre")

func _door() -> void:
	_part(Vector3(0, 1.03, 0), Vector3(.96, 2.06, .12), "pine" if _variant % 2 == 0 else "plum")
	for y in [.49, 1.43]:
		_part(Vector3(0, y, .069), Vector3(.71, .72, .024), "wood")
		_part(Vector3(0, y, .084), Vector3(.65, .66, .018), "mint" if _variant % 2 == 0 else "brick")
	_part(Vector3(.34, .94, .097), Vector3(.075, .16, .035), "ochre")
	_part(Vector3(.28, .96, .127), Vector3(.16, .037, .033), "honey")

func _cabinet(kitchen: bool) -> void:
	_part(Vector3(0, .45, 0), Vector3(1.78, .82, .56), "pine" if kitchen else "wood")
	_part(Vector3(0, .87, .026), Vector3(1.90, .10, .66), "linen")
	for i in range(-1, 2):
		_part(Vector3(i * .588, .48, .29), Vector3(.55, .65, .039), "mint" if kitchen else "brick")
		_part(Vector3(i * .588, .70, .322), Vector3(.15, .035, .035), "ochre")
	if kitchen:
		_part(Vector3(-.42, .945, .06), Vector3(.46, .045, .34), "steel")
		_part(Vector3(-.43, 1.02, -.14), Vector3(.044, .24, .047), "steel")
		_part(Vector3(-.43, 1.14, -.081), Vector3(.045, .045, .15), "steel")
		for z in [-.10, .12]:
			_part(Vector3(.51, .934, z), Vector3(.23, .017, .20), "ink", &"round")
	else:
		_part(Vector3(.58, .98, -.02), Vector3(.16, .15, .19), "honey", &"round")
		_part(Vector3(.58, 1.12, -.02), Vector3(.089, .17, .12), "mint", &"sphere")

func _lift() -> void:
	_part(Vector3(0, 1.22, 0), Vector3(1.87, 2.44, .14), "pine")
	for side: int in [-1, 1]:
		_part(Vector3(side * .412, 1.01, .089), Vector3(.80, 2.00, .07), "steel")
		_part(Vector3(side * .345, 1.28, .134), Vector3(.445, 1.34, .016), "blue")
	_part(Vector3(0, 2.19, .112), Vector3(.30, .129, .028), "ink")
	_part(Vector3(.056, 2.19, .133), Vector3(.038, .064, .018), "honey")
	_part(Vector3(.96, 1.06, .12), Vector3(.13, .29, .046), "ink")
	_part(Vector3(.96, 1.08, .152), Vector3(.063, .063, .018), "honey", &"round", Vector3(PI / 2.0, 0, 0))

func _facade() -> void:
	var rows := 2 + posmod(_variant, 2)
	var finish := "brick" if posmod(_variant, 3) == 0 else "pine" if posmod(_variant, 3) == 1 else "plum"
	var height := 1.85 * rows + .42
	_part(Vector3(0, height * .5, -.43), Vector3(4.10, height, 1.0), finish)
	for floor_index in rows:
		var y := 1.25 + 1.85 * floor_index
		_part(Vector3(0, y - .78, .095), Vector3(4.15, .123, .14), "ochre")
		for window_index in range(-1, 2):
			var x := window_index * 1.24
			_part(Vector3(x, y, .104), Vector3(.78, 1.03, .10), "linen")
			_part(Vector3(x, y, .167), Vector3(.65, .88, .04), "night")
			_part(Vector3(x + .145, y - .035, .194), Vector3(.25, .74, .022), "glass")
	_part(Vector3(0, height, -.38), Vector3(4.35, .29, 1.18), "ink")

func _vehicle(truck: bool) -> void:
	var cargo := "linen" if truck else "brick"
	var length := 3.28 if truck else 2.84
	_part(Vector3(0, .48, 0), Vector3(1.56, .57, length), "pine" if truck else cargo)
	_part(Vector3(0, 1.01, .83 if truck else -.27), Vector3(1.46, .84, 1.20), "pine" if truck else cargo)
	_part(Vector3(0, 1.16, 1.451 if truck else .351), Vector3(1.28, .43, .047), "night")
	if truck:
		_part(Vector3(0, 1.33, -.66), Vector3(1.65, 1.78, 1.95), cargo)
		_part(Vector3(-.835, 1.38, -.67), Vector3(.018, .27, 1.90), "honey")
	for side: int in [-1, 1]:
		for z in [-.95, .96]:
			var axle := Vector3(side * .77, .31, z)
			_part(axle, Vector3(.61, .24, .61), "ink", &"round", Vector3(0, 0, PI / 2.0))
			_part(axle + Vector3(side * .128, 0, 0), Vector3(.31, .035, .31), "steel", &"round", Vector3(0, 0, PI / 2.0))
		_part(Vector3(side * .58, .58, length / 2.0 + .02), Vector3(.24, .16, .06), "ivory")
	_part(Vector3(0, .36, length / 2.0 + .04), Vector3(1.56, .108, .10), "steel")

func _lamp() -> void:
	_part(Vector3(0, .79, 0), Vector3(.08, 1.58, .08), "ink", &"round")
	_part(Vector3(.21, 1.58, 0), Vector3(.47, .08, .09), "ink")
	_part(Vector3(.42, 1.52, 0), Vector3(.29, .17, .23), "pine", &"cone")
	_part(Vector3(.42, 1.42, 0), Vector3(.19, .04, .17), "ivory", &"round")

func _bin() -> void:
	_part(Vector3(0, .40, 0), Vector3(.78, .71, .59), "pine")
	_part(Vector3(0, .80, 0), Vector3(.83, .11, .66), "mint")
	for x in [-.26, 0, .26]:
		_part(Vector3(x, .40, .308), Vector3(.06, .51, .042), "mint")
	for x in [-.30, .30]:
		_part(Vector3(x, .09, -.19), Vector3(.19, .107, .19), "ink", &"round", Vector3(0, 0, PI / 2.0))

func _fence() -> void:
	for x in [-1.12, -.75, -.38, 0.0, .38, .75, 1.12]:
		_part(Vector3(x, .51, 0), Vector3(.103, 1.02, .112), "pine")
	for y in [.20, .80]:
		_part(Vector3(0, y, 0), Vector3(2.33, .10, .095), "mint")

func _road_sign() -> void:
	_part(Vector3(0, .79, 0), Vector3(.059, 1.58, .057), "steel", &"round")
	_part(Vector3(0, 1.52, 0), Vector3(.47, .47, .046), "ivory", &"box", Vector3(0, 0, PI / 4.0))
	_part(Vector3(0, 1.52, .026), Vector3(.39, .39, .042), "honey", &"box", Vector3(0, 0, PI / 4.0))
	_part(Vector3(0, 1.51, .054), Vector3(.075, .26, .03), "ink")

func _tree() -> void:
	_part(Vector3(0, .73, 0), Vector3(.19, 1.46, .20), "wood", &"cone")
	for i in (3 if _quality == 0 else 5):
		var point := Vector3(sin(i * 2.4) * .37, 1.66 + (i % 3) * .28, cos(i * 2.4) * .33)
		_part(point, Vector3(1.15, .98, 1.07), "pine" if i % 2 == 0 else "mint", &"sphere")

func _trolley() -> void:
	_part(Vector3(0, .32, .03), Vector3(.69, .075, .43), "pine")
	for side: int in [-1, 1]:
		_part(Vector3(.272 * side, .67, -.15), Vector3(.052, .96, .052), "steel")
		_part(Vector3(.344 * side, .153, -.10), Vector3(.31, .122, .31), "ink", &"round", Vector3(.16 if side < 0 else 0.0, 0, PI / 2.0))
	_part(Vector3(0, 1.16, -.16), Vector3(.64, .082, .084), "honey")
	_part(Vector3(0, .52, .19), Vector3(.32, .33, .045), "ochre")
	_part(Vector3(.08, .70, .193), Vector3(.16, .24, .054), "brick", &"box", Vector3(0, 0, -.33))

func _banana() -> void:
	for i in 3:
		_part(Vector3((i - 1) * .12, .054 + absf(i - 1) * .028, 0), Vector3(.18, .088, .088), "honey", &"sphere", Vector3(0, 0, (i - 1) * .48))
	for side: int in [-1, 1]:
		_part(Vector3(side * .197, .101, 0), Vector3(.066, .051, .059), "ochre", &"sphere")

func _plant() -> void:
	_part(Vector3(0, .17, 0), Vector3(.44, .34, .44), "brick", &"round")
	_part(Vector3(0, .32, 0), Vector3(.47, .075, .47), "ochre", &"round")
	for i in (4 if _quality > 0 else 3):
		var angle := i * 2.4 + _variant
		var point := Vector3(sin(angle) * .128, .56 + (i % 2) * .09, cos(angle) * .128)
		_part(point, Vector3(.177, .42, .078), "pine" if i % 2 == 0 else "mint", &"sphere", Vector3(.22, angle, .58))

func _clock() -> void:
	_part(Vector3(0, .25, 0), Vector3(.49, .08, .49), "wood", &"round", Vector3(PI / 2.0, 0, 0))
	_part(Vector3(0, .25, .045), Vector3(.42, .025, .42), "linen", &"round", Vector3(PI / 2.0, 0, 0))
	for i in 4:
		var angle := i * TAU / 4.0
		_part(Vector3(sin(angle) * .158, .25 + cos(angle) * .158, .063), Vector3(.023, .044, .009), "wood", &"box", Vector3(0, 0, -angle))
	_part(Vector3(.034, .27, .066), Vector3(.025, .121, .009), "pine", &"box", Vector3(0, 0, -1.02))
	_part(Vector3(-.02, .294, .069), Vector3(.018, .152, .009), "brick", &"box", Vector3(0, 0, .52))

func _power_box() -> void:
	_part(Vector3(0, .27, 0), Vector3(.51, .54, .12), "pine")
	_part(Vector3(0, .32, .069), Vector3(.39, .14, .06), "ink")
	for i in range(-1, 2):
		_part(Vector3(i * .096, .34, .108), Vector3(.060, .053, .020), "honey" if i == 1 else "mint")
	_part(Vector3(0, .16, .075), Vector3(.23, .047, .032), "steel")

func _runner() -> void:
	_part(Vector3(0, .001, 0), Vector3(1.29, .012, 2.17), "plum" if _variant % 2 != 0 else "pine")
	for side: int in [-1, 1]:
		_part(Vector3(side * .515, .008, 0), Vector3(.028, .009, 1.96), "linen")
		_part(Vector3(0, .008, side * .90), Vector3(1.043, .009, .034), "linen")
	for i in 3:
		_part(Vector3(0, .008, (i - 1) * .43), Vector3(.21, .009, .21), "honey", &"box", Vector3(0, PI / 4.0, 0))
