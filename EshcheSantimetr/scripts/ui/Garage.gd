extends Node3D

const ArtSource := preload("res://Art.gd")
const MOVER := preload("res://scripts/player/PlayerArt.gd")
const KIT := preload("res://scripts/art/SceneryKit.gd")
const SOFA := preload("res://scripts/physics/SofaModel.gd")

func _ready() -> void:
	GraphicsBoost.apply(self, true, 1, SettingsManager.reduced)
	var camera := Camera3D.new()
	camera.fov = 54.0
	add_child(camera)
	camera.position = Vector3(2.4, 2.45, 6.7)
	camera.look_at(Vector3(-0.88, 1.05, 0.0))
	camera.make_current()
	_box(Vector3(0,-0.13,0), Vector3(20,0.25,24), "#73645a")
	_box(Vector3(0,2.1,-3.15), Vector3(20,4.2,0.3), "#487672")
	_box(Vector3(0,0.51,-2.974), Vector3(20,1.02,0.067), "#28443d")
	_box(Vector3(0,1.032,-2.932), Vector3(20,0.08,0.078), "#bf9257")
	_box(Vector3(0,3.83,-2.921), Vector3(20,0.14,0.32), "#364643")
	_box(Vector3(5,2.1,0), Vector3(0.25,4.2,9), "#a48d72")
	_prop(&"window", Vector3(-3.33,1.16,-2.94), 0.0, 1)
	_prop(&"trolley", Vector3(4.64,0,0.83), -.16)
	_prop(&"power_box", Vector3(1.87,1.34,-2.92))
	_box(Vector3(3.60,1.58,-2.94), Vector3(2.50,3.15,0.13), "#3c4745")
	for index in range(13):
		_box(Vector3(3.60,0.13 + index * 0.24,-2.85), Vector3(2.43,0.046,0.10), "#69716a")
	_box(Vector3(-0.25,2.8,-2.93), Vector3(3.8,0.8,0.10), "#d8ab56")
	var sign := Label3D.new()
	sign.text = SettingsManager.text_for("СМЕНА № 02", "SHIFT NO. 02")
	sign.position = Vector3(-0.25,2.8,-2.84)
	sign.font_size = 105
	sign.outline_size = 0
	sign.pixel_size = 0.005
	sign.modulate = Color("#28352b")
	add_child(sign)
	for index in range(3):
		_box(Vector3(3.9 - index * 0.61,0.28,-1.92), Vector3(0.55,0.56,0.61), "#b98757")
		_box(Vector3(3.90 - index * 0.61,0.56,-1.92), Vector3(0.13,0.014,0.59), "#d9b477")
	for index in range(7):
		_box(Vector3(-1.3 + index * 0.54,0.01,2.05), Vector3(0.32,0.012,0.077), "#aa8a46")
	var sofa := Node3D.new()
	sofa.position = Vector3(0.78,.44,-0.85)
	sofa.rotation.y = PI - 0.22
	add_child(sofa)
	SOFA.build(sofa)
	for index in range(2):
		var mover := MOVER.new()
		mover.position = Vector3(-0.02 + index * 1.93, 0, 0.03 + index * 0.33)
		mover.rotation.y = PI - 0.47 - index * 0.12
		mover.build(index + 1, null)
		add_child(mover)
		mover.pose(0.0, 0.0, false, true, 0.0, null, 0.016)
	var warm := OmniLight3D.new()
	warm.position = Vector3(2.15,2.84,1.5)
	warm.light_color = Color("#f8c87b")
	warm.light_energy = 2.1
	warm.omni_range = 6.8
	add_child(warm)

func _box(position_in_room: Vector3, size: Vector3, color: String) -> void:
	ArtSource.box(self, position_in_room, size, color)

func _prop(id: StringName, p: Vector3, yaw := 0.0, variation := 0) -> void:
	var piece := KIT.make(id, 1, variation)
	piece.position = p
	piece.rotation.y = yaw
	add_child(piece)
