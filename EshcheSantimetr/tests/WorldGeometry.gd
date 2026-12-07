extends SceneTree

const LEVEL := preload("res://scripts/levels/MoveLevel.gd")
const WORLD_LAYER := 1
const PLAYER_LAYER := 2
const CARGO_WIDTH := 2.25
const PLAYER_SPACING := 1.52

var _failures := 0
var _sampled_poses := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var cargo := BoxShape3D.new()
	cargo.size = Vector3(CARGO_WIDTH, 0.84, 0.98)
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.8
	capsule.radius = 0.35
	for reduced: bool in [false, true]:
		for id in 4:
			var level := LEVEL.new()
			root.add_child(level)
			level.build(id, id, reduced)
			level.set_language("en")
			_expect(level.spawns.size() == 2, "Two spawn points on course %d" % id)
			_expect(level.in_goal(level.goal) and not level.in_goal(level.cargo_spawn.origin), "Separate spawn and delivery on course %d" % id)
			for door in level._doors:
				door.open_from(door.global_position + Vector3.BACK)
				door.rotation.y = door.target_yaw
				door._hold = 60.0
			await physics_frame
			await physics_frame
			_check_clearance(level, cargo, capsule)
			if id == LEVEL.CAT:
				level.set_cat_awake(true)
				_expect(level.world_snapshot()[2], "Wake-up appears in cat level snapshot")
			level.queue_free()
			await process_frame
	await _check_interactions(capsule)
	print("World geometry: %d cargo-and-player poses, %d failures." % [_sampled_poses, _failures])
	quit(1 if _failures != 0 else 0)


func _check_clearance(level: LEVEL, cargo: Shape3D, capsule: Shape3D) -> void:
	var starting_samples := _sampled_poses
	var starting_failures := _failures
	var space := level.get_world_3d().direct_space_state
	var from := level.cargo_spawn.origin
	var volumes := PhysicsShapeQueryParameters3D.new()
	volumes.collision_mask = WORLD_LAYER
	for destination in level.waypoints:
		var count := maxi(2, roundi(from.distance_to(destination) * 11.0))
		for i in count:
			var spot := from.lerp(destination, float(i) / float(count - 1))
			var label := "%s, %s" % [level.title_en, spot]
			var ray := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 0.40, spot - Vector3.UP * 1.84, WORLD_LAYER)
			var surface := space.intersect_ray(ray)
			if not _expect(not surface.is_empty(), "Missing floor near " + label):
				continue
			spot.y = surface["position"].y
			volumes.shape = cargo
			volumes.transform = Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.75)
			_expect(space.intersect_shape(volumes, 1).is_empty(), "Cargo obstruction near " + label)
			volumes.shape = capsule
			for side: int in [-1, 1]:
				volumes.transform.origin = spot + Vector3(side * PLAYER_SPACING, 0.956, 0.0)
				_expect(space.intersect_shape(volumes, 1).is_empty(), "Player %d obstruction near %s" % [side, label])
			_sampled_poses += 1
		from = destination
	print("%s (%s): %d poses, %d failures." % [
		level.title_en, "lightweight" if level.reduced else "standard",
		_sampled_poses - starting_samples, _failures - starting_failures,
	])


func _check_interactions(capsule: Shape3D) -> void:
	var level := LEVEL.new()
	root.add_child(level)
	level.build(LEVEL.TEST)
	var visitor := Node3D.new()
	var head := Node3D.new()
	head.name = "Head"
	head.position.y = 1.45
	visitor.position = Vector3(3.43, 0.0, -1.6)
	visitor.add_child(head)
	level.add_child(visitor)
	head.look_at(Vector3(3.45, 1.10, -3.06))
	await physics_frame
	await physics_frame

	_expect(level.interact(visitor), "Aimed interaction opens the training booth door")
	for i in 41:
		await physics_frame
	var door := level._doors[0]
	_expect(absf(door.rotation.y) > 1.5, "Door reaches the open position by physics movement")
	var obstruction := StaticBody3D.new()
	obstruction.collision_layer = PLAYER_LAYER
	obstruction.collision_mask = 0
	obstruction.position = Vector3(3.10, 0.94, -3.14)
	var shape := CollisionShape3D.new()
	shape.shape = capsule
	obstruction.add_child(shape)
	level.add_child(obstruction)
	door._hold = 0.001
	for i in 21:
		await physics_frame
	_expect(absf(door.rotation.y) > 1.5, "Closer holds with a player in the swing area")
	obstruction.queue_free()
	await process_frame
	door._hold = 0.001
	for i in 181:
		await physics_frame
	_expect(absf(door.rotation.y) < 0.08, "Closer latches after the doorway clears")
	visitor.position.z = 2.95
	_expect(not level.interact(visitor), "Server ignores door interaction outside reach")

	var vase := level._props[0]
	vase.position = Vector3(-2.60, 1.29, 3.28)
	vase.sleeping = false
	vase.linear_velocity = Vector3.DOWN * 4.0
	for i in 90:
		await physics_frame
	var props: Array = level.world_snapshot()[1]
	_expect(props[0][1] == true and vase.collision_layer == 0, "Falling vase shatters and serializes its broken state")
	print("World interactions: aim and range, physical door, guarded closer, falling prop.")
	level.queue_free()
	await process_frame


func _expect(condition: bool, description: String) -> bool:
	if not condition:
		_failures += 1
		printerr("FAIL: ", description)
	return condition
