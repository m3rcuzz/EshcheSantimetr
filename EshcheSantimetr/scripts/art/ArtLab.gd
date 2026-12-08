extends Node3D

const KIT := preload("res://scripts/art/SceneryKit.gd")
const FURNITURE := preload("res://scripts/art/FurnitureArt.gd")
const MODEL := preload("res://scripts/player/PlayerArt.gd")
const ART := preload("res://Art.gd")
const SKINS: Array[StringName] = [&"baton", &"keks", &"night_shift", &"foreman", &"parade"]
const SKIN_NAMES := ["Батон", "Кекс", "Ночная смена", "Бригадир", "Парадный"]

var _exhibit: Node3D
var _camera := Camera3D.new()
var _tab := 0
var _angle := 0.0
var _movers: Array[Node3D] = []
var _title: Label

func _ready() -> void:
	GraphicsBoost.apply(self, true, 1)
	_camera.fov = 52.0
	add_child(_camera)
	_camera.make_current()
	var canvas := CanvasLayer.new()
	add_child(canvas)
	_title = Label.new()
	_title.position = Vector2(32, 24)
	_title.add_theme_font_size_override("font_size", 25)
	_title.add_theme_constant_override("outline_size", 7)
	canvas.add_child(_title)
	var help := Label.new()
	help.position = Vector2(32, 66)
	help.add_theme_constant_override("outline_size", 6)
	help.text = "1  Мебель     2  Бригада     3  Квартал     Стрелки  Камера     Пробел  Реакция"
	canvas.add_child(help)
	_show(0)

func _show(tab: int) -> void:
	_tab = tab
	if is_instance_valid(_exhibit):
		remove_child(_exhibit)
		_exhibit.queue_free()
	_movers.clear()
	_angle = 0.0
	_exhibit = Node3D.new()
	add_child(_exhibit)
	_title.text = ["Мебель", "Бригада", "Квартал"][tab]
	match _tab:
		0: _furniture()
		1: _crew()
		2: _street()
	_update_camera()

func _furniture() -> void:
	ART.box(_exhibit, Vector3(0, -.13, 0), Vector3(17, .24, 15), "#b4987c")
	var furniture_ids: Array[StringName] = FURNITURE.ids()
	for i in furniture_ids.size():
		var id := furniture_ids[i]
		var spec: Dictionary = FURNITURE.describe(id)
		var p := Vector3((i % 4 - 1.5) * 3.30, 0, (i / 4 - 1.0) * 3.40)
		var object := FURNITURE.make_prop(id, 1)
		object.position = p + Vector3.UP * float(spec.dimensions.y) * 0.5
		object.rotation.y = .12
		_exhibit.add_child(object)
		var label := Label3D.new()
		label.position = p + Vector3(0, 0.20, 1.31)
		label.text = spec.title_ru
		label.font_size = 34
		label.pixel_size = .008
		label.modulate = Color("#f8e6c6")
		_exhibit.add_child(label)

func _crew() -> void:
	ART.box(_exhibit, Vector3(0, -.13, 0), Vector3(16, .24, 12), "#688681")
	ART.box(_exhibit, Vector3(0, 1.80, -1.65), Vector3(15, 3.6, .18), "#38564f")
	for i in SKINS.size():
		var actor := MODEL.new()
		actor.position = Vector3((i - 2) * 1.57, 0, 0.28 if i % 2 == 0 else -.05)
		actor.rotation.y = PI - .08
		actor.build(i % 2 + 1, null, SKINS[i])
		_exhibit.add_child(actor)
		_movers.append(actor)
		var label := Label3D.new()
		label.position = Vector3(actor.position.x, .15, actor.position.z + .8)
		label.font_size = 34
		label.pixel_size = .008
		label.text = SKIN_NAMES[i]
		_exhibit.add_child(label)

func _street() -> void:
	ART.box(_exhibit, Vector3(0, -.18, 0), Vector3(19, .30, 18), "#484a46")
	ART.box(_exhibit, Vector3(0, -.055, -3.4), Vector3(17, .13, 3.1), "#877d6a")
	ART.box(_exhibit, Vector3(0, -.065, 3.35), Vector3(17, .14, 1.42), "#877d6a")
	for i in range(-2, 3):
		_place(&"facade", Vector3(i * 4.12, 0, -4.25), 0.0, i)
		ART.box(_exhibit, Vector3(i * 2.4, -.022, -.75), Vector3(1.13, .023, .11), "#b4ab91")
	_place(&"van", Vector3(-2.87, 0, .35), PI / 2.0)
	_place(&"car", Vector3(2.69, 0, 1.11), -PI / 2.0)
	_place(&"lift", Vector3(.10, 0, -4.01))
	_place(&"door", Vector3(-4.18, 0, -4.02), 0.0, 1)
	_place(&"bin", Vector3(4.01, 0, -2.63), .48)
	_place(&"trolley", Vector3(-2.35, 0, -2.25), .31)
	_place(&"sign", Vector3(2.21, 0, -2.11), .11)
	for x in [-6.10, 6.10]:
		_place(&"fence", Vector3(x, 0, -2.43))
		_place(&"tree", Vector3(x, 0, 3.10))
		_place(&"lamp", Vector3(x, 0, -2.10))

func _place(id: StringName, p: Vector3, yaw := 0.0, variation := 0) -> void:
	var piece := KIT.make_static(id, 2, variation)
	piece.position = p
	piece.rotation.y = yaw
	_exhibit.add_child(piece)

func _process(delta: float) -> void:
	var rotation_input := float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT))
	if rotation_input != 0:
		_angle = clampf(_angle + delta * rotation_input, -1.1, 1.1)
		_update_camera()
	for mover in _movers:
		mover.pose(0.0, 0.0, false, true, 0.0, null, delta)

func _update_camera() -> void:
	var perch: Vector3 = [Vector3(0, 9.5, 13.0), Vector3(0, 2.25, 7.7), Vector3(7, 5, 10.1)][_tab]
	_camera.position = perch.rotated(Vector3.UP, _angle)
	_camera.look_at(Vector3(0, .90, -1.35 if _tab == 2 else 0.0))

func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	match event.physical_keycode:
		KEY_1: _show(0)
		KEY_2: _show(1)
		KEY_3: _show(2)
		KEY_SPACE:
			for i in _movers.size():
				_movers[i].react([&"panic", &"impact", &"fatigue", &"stumble", &"dance"][i])
