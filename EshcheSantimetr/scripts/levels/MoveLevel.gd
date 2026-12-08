class_name MoveLevel
extends "res://scripts/levels/LevelScenery.gd"

const DOOR := preload("res://scripts/levels/CloserDoor.gd")
const FRAGILE := preload("res://scripts/levels/FragileProp.gd")
const TEST := 0
const APARTMENT := 1
const ATTIC := 2
const CAT := 3

signal noise_event(amount: float)

var spawns: Array[Vector3] = []
var cargo_spawn := Transform3D.IDENTITY
var goal := Vector3.ZERO
var goal_size := Vector3(4.25, 1.7, 2.3)
var waypoints: Array[Vector3] = []
var title_ru := ""
var title_en := ""

var _doors: Array[DOOR] = []
var _props: Array[FRAGILE] = []
var _built := false


func build(id: int, selected_quality: int = 0, lightweight: bool = false) -> void:
	if _built:
		return
	_built = true
	reduced = lightweight
	quality = 0 if reduced else clampi(selected_quality, 0, 3)
	_prepare_scenery(clampi(id, TEST, CAT))
	LOOK.apply(self, true, quality, reduced)
	match id:
		APARTMENT:
			_apartment()
		ATTIC:
			_attic()
		CAT:
			_cat_room()
		_:
			_workshop()


func in_goal(point: Vector3) -> bool:
	var relative := (point - goal).abs()
	return relative.x <= goal_size.x * 0.5 and relative.z <= goal_size.z * 0.5 and relative.y <= goal_size.y * 0.5


func interact(player: Node3D) -> bool:
	if not multiplayer.is_server() or _doors.is_empty():
		return false
	var head := player.get_node_or_null("Head") as Node3D
	if head == null:
		return false
	var origin := head.global_position
	var direction := -head.global_basis.z.normalized()
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * 2.5, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return false
	for door in _doors:
		if hit["collider"] == door:
			door.open_from(origin)
			return true
	return false


func world_snapshot() -> Array:
	var doors: Array = []
	var props: Array = []
	for door in _doors:
		doors.append(door.rotation.y)
	for prop in _props:
		props.append([prop.global_transform, prop.broken])
	return [doors, props, _cat_awake]


func apply_world_snapshot(snapshot: Array) -> void:
	if multiplayer.is_server() or snapshot.size() != 3:
		return
	var doors: Array = snapshot[0]
	var props: Array = snapshot[1]
	if doors.size() != _doors.size() or props.size() != _props.size():
		return
	for i in _doors.size():
		_doors[i].sync_yaw(doors[i])
	for i in _props.size():
		_props[i].apply_replica(props[i][0], props[i][1])
	set_cat_awake(snapshot[2])


func _route(start_z: float, delivery: Vector3, stops: Array[Vector3]) -> void:
	spawns = [Vector3(-1.9, 0.06, start_z), Vector3(1.9, 0.06, start_z)]
	cargo_spawn = Transform3D(Basis.IDENTITY, Vector3(0, 0.46, start_z))
	goal = delivery
	waypoints = stops
	waypoints.append(goal)


func _shell(width: float, front: float, back: float, height: float, finish: String, ceiling: bool = true) -> void:
	var span := front - back
	var middle := (front + back) * 0.5
	_solid(Vector3(0, -0.22, middle), Vector3(width + 0.25, 0.44, span + 0.25), "floor")
	if ceiling:
		_solid(Vector3(0, height + 0.1, middle), Vector3(width + 0.27, 0.2, span + 0.26), "ceiling")
	for side in [-1, 1]:
		_wall(Vector3(side * (width + 0.20) * 0.5, height * 0.5, middle), Vector3(0.20, height, span + 0.25), finish)
	for z in [front, back]:
		var extra := 0.10 if z == front else -0.10
		_wall(Vector3(0, height * 0.5, z + extra), Vector3(width, height, 0.20), finish)


func _wall(center: Vector3, size: Vector3, finish: String) -> void:
	var wall := _solid(center, size, finish)
	if quality >= 2 and not reduced:
		var culling := OccluderInstance3D.new()
		var box := BoxOccluder3D.new()
		box.size = size * 0.98
		culling.occluder = box
		wall.add_child(culling)
	if reduced:
		return
	var thick_x := size.x < size.z
	var cladding := Vector3(size.x + 0.028 if thick_x else size.x, 0.78, size.z if thick_x else size.z + 0.028)
	var plinth := Vector3(size.x + 0.07 if thick_x else size.x, 0.105, size.z if thick_x else size.z + 0.07)
	var lower_edge := center.y - size.y * 0.5
	_box(self, Vector3(center.x, lower_edge + 0.40, center.z), cladding, "paint", true)
	_box(self, Vector3(center.x, lower_edge + 0.06, center.z), plinth, "raw_wood", true)
	_box(self, Vector3(center.x, lower_edge + 0.80, center.z), Vector3(plinth.x, 0.05, plinth.z), "pale_wood", true)


func _portal(z: float, x: float, opening: float, width: float, height: float, finish: String, base_y: float = 0.0, overhead: float = 2.36) -> void:
	var left := x - opening * 0.5
	var right := x + opening * 0.5
	var left_width := left + width * 0.5
	var right_width := width * 0.5 - right
	if left_width > 0.08:
		_wall(Vector3(left - left_width * 0.5, base_y + height * 0.5, z), Vector3(left_width, height, 0.24), finish)
	if right_width > 0.08:
		_wall(Vector3(right + right_width * 0.5, base_y + height * 0.5, z), Vector3(right_width, height, 0.24), finish)
	if height > overhead:
		_solid(Vector3(x, base_y + (height + overhead) * 0.5, z), Vector3(opening, height - overhead, 0.24), finish)
	for edge in [left, right]:
		_box(self, Vector3(edge, base_y + overhead / 2.0, z), Vector3(0.10, overhead, 0.31), "raw_wood")
	_box(self, Vector3(x, base_y + overhead + 0.045, z), Vector3(opening + 0.11, 0.11, 0.33), "raw_wood")


func _hinged_door(hinge: Vector3, leaf_width: float, side: float = 1.0, yaw: float = 0.0) -> void:
	var door := DOOR.new()
	door.position = hinge
	door.rotation.y = yaw
	door.collision_layer = 1
	door.collision_mask = 2 | 4 | 8
	door.leaf_width = leaf_width
	door.leaf_side = side
	door.target_yaw = yaw
	var offset := Vector3(side * leaf_width * 0.5, 1.08, 0)
	_shape(door, Vector3(leaf_width, 2.14, 0.084), offset)
	_box(door, offset, Vector3(leaf_width, 2.14, 0.087), "pale_wood")
	_box(door, offset + Vector3(0, 0.51, 0), Vector3(leaf_width * 0.67, 0.62, 0.099), "glass", true)
	_box(door, offset + Vector3(0, 0.51, 0), Vector3(0.045, 0.67, 0.116), "raw_wood", true)
	_box(door, offset + Vector3(0, -0.49, 0), Vector3(leaf_width * 0.66, 0.66, 0.095), "floor", true)
	var latch := Vector3(side * (leaf_width - 0.163), 0.96, 0.0)
	_box(door, latch, Vector3(0.036, 0.14, 0.124), "steel")
	for face in [-1, 1]:
		_box(door, latch + Vector3(side * -0.037, 0.038, face * 0.077), Vector3(0.13, 0.042, 0.063), "brass")
	_box(door, Vector3(side * 0.221, 2.06, 0.075), Vector3(0.26, 0.094, 0.08), "steel", true)
	door.disturbed.connect(noise_event.emit)
	add_child(door)
	_doors.append(door)


func _vase(point: Vector3, flower: bool = false, finish: String = "ceramic") -> void:
	var prop := FRAGILE.new()
	prop.position = point
	prop.mass = 0.64
	prop.collision_layer = 8
	prop.collision_mask = 1 | 2 | 4 | 8
	prop.contact_monitor = multiplayer.is_server()
	prop.max_contacts_reported = 4
	prop.continuous_cd = true
	prop.freeze = not multiplayer.is_server()
	if prop.freeze:
		prop.collision_layer = 0
		prop.collision_mask = 0
	_shape(prop, Vector3(0.21, 0.32, 0.21))
	var visual := Node3D.new()
	prop.add_child(visual)
	_ball(visual, Vector3(0, -0.035, 0), Vector3(0.24, 0.25, 0.24), finish)
	_ball(visual, Vector3(0, 0.126, 0), Vector3(0.125, 0.13, 0.125), finish)
	_ball(visual, Vector3(0, 0.18, 0), Vector3(0.114, 0.018, 0.114), "trim", true)
	if flower and not reduced:
		for i in [-1, 0, 1]:
			var stem := _box(visual, Vector3(i * 0.047, 0.31, i * 0.022), Vector3(0.017, 0.30 - absf(i) * 0.055, 0.017), "leaf", true)
			stem.rotation.z = i * -0.31
			_ball(visual, Vector3(i * 0.09, 0.45 - absf(i) * 0.06, i * 0.025), Vector3(0.12, 0.057, 0.12), "tape" if i == 0 else "clay", true)
	var fragments := Node3D.new()
	prop.add_child(fragments)
	for i in 7:
		_box(fragments, Vector3.ZERO, Vector3(0.043, 0.016, 0.04 + i * 0.005), finish, true)
	add_child(prop)
	prop.prepare(visual, fragments)
	prop.disturbed.connect(noise_event.emit)
	_props.append(prop)


func _workshop() -> void:
	title_ru = "Гараж"
	title_en = "Garage"
	_route(3.2, Vector3(0, 0.55, -5.5), [Vector3(0, 0.6, 1.8), Vector3(0, 0.6, -2.0)])
	_shell(10.0, 6.9, -7.55, 3.48, "wall_shop")
	_portal(-0.75, 0.0, 4.8, 10.0, 3.48, "wall_shop", 0.0, 2.73)
	_mark_threshold(Vector3(0, 0.016, -0.56), 4.68)
	_sign(Vector3(0, 2.99, -0.61), Vector3.ZERO, Vector2(4.25, 0.45), "УЧЕБНЫЙ ПРОЕЗД", "TRAINING BAY")
	_sign(Vector3(-3.59, 2.14, -0.60), Vector3.ZERO, Vector2(2.24, 0.59), "ЛКМ  Взяться\nПКМ  Отпустить", "LMB  Grab\nRMB  Release")
	_sign(Vector3(3.59, 2.14, -0.60), Vector3.ZERO, Vector2(2.22, 0.59), "Shift  Поднять\nCtrl  Опустить", "Shift  Raise\nCtrl  Lower")
	_sign(Vector3(0, 1.97, -7.42), Vector3.ZERO, Vector2(4.2, 0.67), "МЕСТО РАЗГРУЗКИ", "UNLOAD HERE")
	_goal_marker(goal, goal_size, 0.0)
	_box_crate(Vector3(-3.8, 0.36, 3.91), Vector3(0.76, 0.72, 0.88))
	_box_crate(Vector3(3.76, 0.22, 3.21), Vector3(0.48, 0.44, 0.59))
	_box_crate(Vector3(-3.99, 0.31, -3.71), Vector3(0.78, 0.62, 0.77))
	_prop(&"power_box", Vector3(-4.40, 1.36, -0.61))
	_prop(&"trolley", Vector3(4.28, 0, 1.98), -0.28)
	_prop(&"runner", Vector3(-3.63, 0.013, 1.74), PI / 2.0)
	if not reduced:
		_lockers(Vector3(-4.60, 1.01, 1.67), PI * 0.50)
		_peg_rail(Vector3(4.966, 1.70, 2.27), -PI * 0.50)
	_vase(Vector3(-3.98, 0.79, -3.68), false, "clay")
	_training_booth()
	_light(Vector3(0, 3.33, 3.9), Color("#ffd9a8"), 1.08, 7.0)
	_light(Vector3(0, 3.33, -4.93), Color("#c1eadb"), 1.0, 6.7)
	_dust(Vector3(2.98, 1.9, -4.1), Vector3(1.5, 1.9, 4.5))


func _training_booth() -> void:
	_wall(Vector3(2.84, 1.24, -4.05), Vector3(0.16, 2.48, 2.12), "paint")
	_wall(Vector3(4.52, 1.24, -3.06), Vector3(0.96, 2.48, 0.16), "paint")
	_box(self, Vector3(3.44, 2.24, -3.06), Vector3(1.24, 0.15, 0.22), "raw_wood")
	_hinged_door(Vector3(2.93, 0, -3.06), 1.06)
	_sign(Vector3(4.52, 1.58, -2.962), Vector3.ZERO, Vector2(0.77, 0.43), "E\nДверь", "E\nDoor", "steel")


func _apartment() -> void:
	title_ru = "Квартира"
	title_en = "Apartment"
	_route(5.85, Vector3(1.20, 0.59, -8.57), [Vector3(-0.43, 0.6, 2.31), Vector3(-0.43, 0.6, 0.10), Vector3(1.25, 0.6, -2.55), Vector3(1.25, 0.6, -5.45)])
	_shell(10.8, 9.0, -10.2, 3.17, "wall")
	_portal(1.37, -0.43, 3.90, 10.8, 3.17, "wall")
	_portal(-4.25, 1.25, 3.95, 10.8, 3.17, "wall")
	_hinged_door(Vector3(-2.385, 0, 1.37), 1.45)
	_hinged_door(Vector3(3.235, 0, -4.25), 1.35, -1.0)
	_sign(Vector3(-0.44, 2.76, 1.52), Vector3.ZERO, Vector2(3.38, 0.51), "КВАРТИРА 12", "APARTMENT 12")
	_sign(Vector3(1.25, 2.76, -4.10), Vector3.ZERO, Vector2(3.38, 0.51), "ДЕРЖИТЕ ДВЕРЬ", "MIND THE DOOR")
	_sign(Vector3(1.20, 1.96, -10.179), Vector3.ZERO, Vector2(3.57, 0.60), "ГОСТИНАЯ", "LIVING ROOM")
	_goal_marker(goal, goal_size, 0.0)
	for z in [6.8, 3.42, -1.60, -7.57]:
		_light(Vector3(0.07, 3.04, z), Color("#ffdcae"), 0.96, 5.80)
	_shelf(Vector3(-4.02, 0.40, 4.65))
	_shelf(Vector3(-4.34, 0.40, -2.68), PI * 0.5)
	_shelf(Vector3(4.61, 0.40, -8.05), PI * -0.5)
	_vase(Vector3(-4.11, 1.0, 4.63), true, "clay")
	_vase(Vector3(-4.31, 1.0, -2.60), true)
	_vase(Vector3(4.58, 1.0, -8.18), true, "clay")
	_box_crate(Vector3(4.37, 0.25, 2.76), Vector3(0.76, 0.50, 0.65))
	_box_crate(Vector3(-3.63, 0.38, -7.13), Vector3(0.88, 0.75, 0.93))
	_box_crate(Vector3(-4.41, 0.22, -7.86), Vector3(0.54, 0.43, 0.57))
	_prop(&"kitchen", Vector3(4.97, 0, 4.35), -PI / 2.0)
	_prop(&"runner", Vector3(-3.61, 0.012, 5.57), PI / 2.0)
	_prop(&"plant", Vector3(4.54, 0, -5.72), -0.4)
	if reduced:
		return
	_window(Vector3(5.365, 1.90, 6.78), -PI / 2, false)
	_window(Vector3(5.365, 1.90, -7.35), -PI / 2, false)
	_picture(Vector3(-4.21, 1.72, 1.53), 0.0, 0)
	_picture(Vector3(-3.32, 1.64, 1.53), 0.0, 1)
	_picture(Vector3(-5.372, 1.85, -3.74), PI / 2.0, 1)
	_peg_rail(Vector3(-4.22, 1.60, 1.53), 0.0)
	_peg_rail(Vector3(5.365, 1.54, 2.76), -PI / 2.0)
	_prop(&"clock", Vector3(4.48, 1.99, 1.504))


func _attic() -> void:
	title_ru = "Чердак"
	title_en = "Attic"
	var upper := 2.55
	_route(5.05, Vector3(0, upper + 0.63, -8.5), [Vector3(0, 0.58, 2.31), Vector3(0, 1.23, -0.6), Vector3(0, upper + 0.58, -5.22)])
	_shell(10.7, 7.7, -11.0, 6.12, "wall", false)
	_solid(Vector3(0, 2.73, 4.77), Vector3(10.7, 0.22, 5.86), "ceiling")
	_solid(Vector3(0, upper - 0.19, -7.67), Vector3(10.7, 0.38, 6.66), "raw_wood")
	var rise := 2.55
	var run_length := 6.38
	var incline := atan2(rise, run_length)
	var ramp_depth := Vector2(run_length, rise).length()
	var ramp_finish := "" if not reduced else "raw_wood"
	_solid(Vector3(0, rise * 0.5 - 0.094, -1.16), Vector3(4.54, 0.17, ramp_depth), ramp_finish, Vector3(incline, 0, 0))
	if not reduced:
		for step in 13:
			var ratio := (step + 0.51) / 13.0
			var y := (step + 0.55) * rise / 13.0
			var z := 2.03 - run_length * ratio
			_box(self, Vector3(0, y - 0.054, z), Vector3(4.55, 0.094, 0.514), "pale_wood")
			_box(self, Vector3(0, y - 0.109, z + 0.250), Vector3(4.54, 0.218, 0.021), "raw_wood")
		_box(self, Vector3(0, 5.73, 0.18), Vector3(10.73, 0.17, 2.55), "raw_wood")
		_box(self, Vector3(0, 2.586, 2.08), Vector3(10.73, 0.18, 0.27), "raw_wood")
	for side: int in [-1, 1]:
		var x := side * 2.31
		_solid(Vector3(x, 2.0, -1.16), Vector3(0.15, 0.13, ramp_depth), "raw_wood", Vector3(incline, 0, 0))
		_solid(Vector3(x, 1.49, -1.16), Vector3(0.115, 0.085, ramp_depth), "steel", Vector3(incline, 0, 0))
		for i in 5:
			_solid(Vector3(x, 0.40 + i * 0.61, 1.8 - i * 1.5), Vector3(0.13, 0.83, 0.13), "raw_wood")
		_solid(Vector3(side * 3.9, upper + 0.415, -4.39), Vector3(2.7, 0.83, 0.15), "raw_wood")
		_solid(Vector3(side * 2.74, upper + 1.31, -4.95), Vector3(0.16, 2.62, 0.16), "raw_wood")
		var roof := _solid(Vector3(side * 2.79, 5.70, -5.95), Vector3(6.09, 0.19, 10.3), "raw_wood", Vector3(0, 0, side * -0.23))
		if not reduced:
			_box(roof, Vector3(0, -0.13, 3), Vector3(6.0, 0.22, 0.13), "trim", true)
			_box(roof, Vector3(0, -0.13, 0.2), Vector3(6.0, 0.22, 0.13), "trim", true)
			_box(roof, Vector3(0, -0.13, -2.9), Vector3(6.0, 0.22, 0.13), "trim", true)
	_solid(Vector3(0, upper + 2.44, -4.95), Vector3(5.60, 0.19, 0.20), "raw_wood")
	_box(self, Vector3(0, upper + 2.77, -5.54), Vector3(4.52, 0.13, 1.07), "pale_wood").rotation.x = 0.54
	var smooth_patch := _solid(Vector3(0, upper + 0.006, -6.11), Vector3(4.5, 0.021, 1.04), "floor")
	var slippery := PhysicsMaterial.new()
	slippery.friction = 0.16
	smooth_patch.physics_material_override = slippery
	_sign(Vector3(0, 2.36, 2.19), Vector3.ZERO, Vector2(3.25, 0.35), "ПОДЪЁМ НА ЧЕРДАК", "ATTIC STAIRS")
	_sign(Vector3(0, upper + 2.49, -4.805), Vector3.ZERO, Vector2(3.8, 0.41), "ЛЮК", "HATCH")
	_sign(Vector3(0, upper + 1.92, -10.95), Vector3.ZERO, Vector2(3.86, 0.51), "СКЛАД", "STORAGE")
	_goal_marker(goal, goal_size, upper)
	_box_crate(Vector3(3.70, upper + 0.34, -6.29), Vector3(0.91, 0.68, 0.87))
	_box_crate(Vector3(-3.67, upper + 0.31, -5.90), Vector3(0.92, 0.62, 0.85))
	_box_crate(Vector3(-4.35, 0.27, 3.17), Vector3(0.74, 0.54, 0.65))
	_prop(&"trolley", Vector3(-3.97, upper, -9.49), .30)
	_prop(&"power_box", Vector3(4.07, .96, 7.57), PI)
	_prop(&"runner", Vector3(3.76, upper + .011, -9.18), 0.0, 1)
	_vase(Vector3(3.62, upper + 0.855, -6.29), false, "clay")
	_vase(Vector3(-3.56, upper + 0.80, -5.88))
	_light(Vector3(0.71, 2.58, 4.9), Color("#ffe4aa"), 0.97, 6.0)
	_light(Vector3(0.61, 4.59, -2.49), Color("#f0ba82"), 1.10, 7.3)
	_light(Vector3(0, 5.03, -8.33), Color("#ffcd98"), 1.3, 6.4)
	_window(Vector3(0, upper + 2.74, -10.964), 0.0, false)
	_dust(Vector3(0.3, upper + 1.6, -7.4), Vector3(4.7, 1.7, 4.0))


func _cat_room() -> void:
	title_ru = "Спящий кот"
	title_en = "Sleeping Cat"
	_route(5.68, Vector3(-0.90, 0.57, -8.63), [Vector3(0, 0.60, 1.6), Vector3(-0.33, 0.60, -2.7), Vector3(-0.90, 0.60, -5.8)])
	_shell(10.4, 8.15, -10.2, 3.20, "wall_night")
	_portal(1.15, 0.0, 4.25, 10.4, 3.2, "wall_night")
	_portal(-5.03, -0.90, 4.15, 10.4, 3.2, "wall_night")
	_hinged_door(Vector3(-2.06, 0.0, 1.15), 1.05)
	_sign(Vector3(0.0, 2.79, 1.32), Vector3.ZERO, Vector2(3.5, 0.47), "ТИШЕ, МУРЗЯНКА СПИТ", "QUIET, CAT ASLEEP")
	_sign(Vector3(-0.90, 1.82, -10.166), Vector3.ZERO, Vector2(3.42, 0.53), "НЕ СТАВИТЬ С РАЗМАХУ", "LOWER GENTLY")
	_box(self, Vector3(-0.51, 0.011, -1.78), Vector3(4.77, 0.016, 5.4), "rug", true)
	_goal_marker(goal, goal_size, 0.0)
	_shelf(Vector3(3.37, 0.53, -2.68), -0.24)
	_solid(Vector3(3.37, 0.105, -2.68), Vector3(1.32, 0.2, 0.43), "raw_wood")
	_make_cat(Vector3(3.37, 0.953, -2.67))
	_cat.rotation.y = -0.60
	_shelf(Vector3(-4.25, 0.40, -2.65), PI * 0.5)
	_vase(Vector3(-4.24, 1.0, -2.57), true, "clay")
	_vase(Vector3(3.50, 0.18, -0.75), false)
	_vase(Vector3(3.89, 0.18, -0.94), false)
	_box_crate(Vector3(4.32, 0.27, -6.83), Vector3(0.71, 0.54, 0.63))
	_prop(&"plant", Vector3(4.25, 0, -3.46), -.28, 2)
	_prop(&"clock", Vector3(2.92, 2.05, -5.17), PI)
	_prop(&"banana", Vector3(4.08, .015, 2.27), .62)
	_light(Vector3(0.20, 3.05, 5.63), Color("#ffdaa5"), 0.84, 5.8)
	_light(Vector3(2.85, 2.74, -2.01), Color("#a6c8f2"), 0.86, 6.3, false)
	_light(Vector3(-1.63, 3.05, -7.82), Color("#e5cdaa"), 0.92, 6.7)
	if not reduced:
		_window(Vector3(5.172, 1.89, -2.22), -PI / 2.0, true)
		_picture(Vector3(3.83, 1.99, -5.15), PI, 0)
		_peg_rail(Vector3(5.16, 1.52, -3.9), -PI / 2.0)
		_sign(Vector3(3.79, 1.31, -2.41), Vector3.ZERO, Vector2(0.92, 0.21), "МУРЗЯНКА", "MURZYANKA", "steel")
		_dust(Vector3(3.63, 1.76, -2.33), Vector3(2.24, 1.91, 3.33))
