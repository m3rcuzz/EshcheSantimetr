extends SceneTree
## Fixed inspection cameras. The scene and its resources are taken from --path.

const POSITIONS := [
	Vector3(-2.70, 1.65, 5.38),
	Vector3(-2.54, 1.64, 7.72),
	Vector3(-2.37, 1.79, 5.35),
	Vector3(.30, 1.61, -.59),
]
const AIMS := [
	Vector3(.6, 1.07, 2.45),
	Vector3(.34, 1.20, 3.05),
	Vector3(.18, 2.05, -.25),
	Vector3(3.30, 1.32, -2.63),
]

func _initialize() -> void:
	_collect.call_deferred()

func _collect() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty() or DisplayServer.get_name() == "headless":
		quit(2)
		return
	var output := args[0]
	DirAccess.make_dir_recursive_absolute(output)
	var settings := root.get_node("SettingsManager")
	settings.quality = 1
	settings.resolution = Vector2i(1280, 720)
	settings.reduced = false
	settings.apply()
	var failed := false
	for level in POSITIONS.size():
		var scene := Node3D.new()
		root.add_child(scene)
		var world := MoveLevel.new()
		scene.add_child(world)
		world.build(level, 1, false)
		var sofa := CarrySofa.new()
		sofa.transform = world.cargo_spawn
		sofa.setup(false)
		scene.add_child(sofa)
		var shadow_script := load("res://scripts/graphics/ContactShadow.gd") if ResourceLoader.exists("res://scripts/graphics/ContactShadow.gd") else null
		if shadow_script != null:
			var shade: Node3D = shadow_script.new()
			shade.set("target", sofa)
			scene.add_child(shade)
		if level < 2:
			var mover := PlayerFP.new()
			mover.position = world.spawns[1]
			mover.rotation.y = PI / 2.0
			mover.configure(2, 2, false)
			scene.add_child(mover)
			mover.set_physics_process(false)
		var camera := Camera3D.new()
		scene.add_child(camera)
		camera.position = POSITIONS[level]
		camera.look_at(AIMS[level])
		camera.fov = 70
		camera.make_current()
		for i in 3:
			await RenderingServer.frame_post_draw
		var viewport_image := root.get_texture().get_image()
		var file := output.path_join("level-%d.png" % level)
		var status := viewport_image.save_png(file)
		print("ART COMPARISON ", level, ": ", file, " status=", status)
		failed = failed or status != OK
		scene.queue_free()
		await process_frame
	quit(1 if failed else 0)
