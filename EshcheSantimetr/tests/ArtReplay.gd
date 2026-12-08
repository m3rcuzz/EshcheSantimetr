extends "res://tests/CampaignRun.gd"
## Records or times one real ENet run. Both peers drive the same campaign route.

const INTRO_SECONDS := 1.25
const CAPTURE_INTERVAL_US := 50_000
const RECORD_SIZE := Vector2i(1280, 720)
const MEASURE_SIZE := Vector2i(1920, 1080)

var _capture_directory := ""
var _measure := false
var _capture_count := 0
var _capture_first_us := 0
var _capture_last_us := 0
var _next_capture_us := 0
var _last_render_us := 0
var _capture_failed := false
var _frame_times_us := PackedInt64Array()
var _actual_size := Vector2i.ZERO


func launch() -> void:
	var args := OS.get_cmdline_user_args()
	_measure = "--measure" in args
	var frame_directory_arg := args.find("--replay-frames")
	if frame_directory_arg >= 0 and frame_directory_arg + 1 < args.size():
		_capture_directory = args[frame_directory_arg + 1]
	if DisplayServer.get_name() == "headless" and (_measure or not _capture_directory.is_empty()):
		printerr("ART REPLAY ERROR: this peer needs a graphics display")
		quit(2)
		return
	var record_quality := args.find("--replay-quality")
	var settings := root.get_node("SettingsManager")
	settings.quality = clampi(int(args[record_quality + 1]), 0, 3) \
			if record_quality >= 0 and record_quality + 1 < args.size() else 1
	if _measure:
		settings.quality = 0
	settings.reduced = false
	settings.fps_limit = 60 if _measure or _capture_directory.is_empty() else 40
	settings.resolution = RECORD_SIZE
	if DisplayServer.get_name() != "headless":
		root.borderless = true
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if _measure:
		# Benchmark a fixed render target even when Windows scales the window.
		root.content_scale_size = MEASURE_SIZE
		root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
		root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
		root.content_scale_factor = 1.0
	settings.apply()
	RenderingServer.frame_post_draw.connect(_after_render)
	super.launch()
	game.presentation_muted = true


func step() -> void:
	if game.world != null and game.local_player != null and game.players.size() == 2:
		if game.result == 0 and game.elapsed < INTRO_SECONDS:
			_frame_intro()
			return
		# The warehouse has a side training booth outside the furniture route.
		if game.level_id == MoveLevel.TEST and game.result != 0 and _completion < 0:
			var passed: bool = game.result == 1 and _two_carriers
			print("CAMPAIGN ", "PASS" if passed else "FAIL", " result=", game.result,
					" elapsed=", snappedf(game.elapsed, 0.01), " optional booth door skipped")
			_completion = 0 if passed else 1
			return
	super.step()


func find_door(world: MoveLevel, center: Vector3) -> Array:
	if game.level_id == MoveLevel.TEST:
		return [-1, -1]
	return super.find_door(world, center)


func finish(code: int) -> void:
	if RenderingServer.frame_post_draw.is_connected(_after_render):
		RenderingServer.frame_post_draw.disconnect(_after_render)
	if _measure:
		if _frame_times_us.is_empty() or _actual_size != MEASURE_SIZE:
			printerr("ART MEASURE ERROR: got ", _actual_size, " with ", _frame_times_us.size(), " samples")
			code = 2
		else:
			_report_measurement()
	elif not _capture_directory.is_empty():
		var elapsed := float(_capture_last_us - _capture_first_us) / 1_000_000.0
		print("ART FRAMES count=", _capture_count, " seconds=", "%.3f" % elapsed)
		if _capture_failed or _capture_count < 60 or elapsed < 3.0:
			code = 2
	await super.finish(code)


func _frame_intro() -> void:
	var player: PlayerFP = game.local_player
	var sofa: CarrySofa = game.sofa
	for actor: PlayerFP in game.players.values():
		if actor != player:
			var route_focus := Vector3(game.world.waypoints[0].x, 1.45, sofa.global_position.z - 4.0)
			var teammate_focus := actor.head.global_position - Vector3.UP * 0.16
			var opening := teammate_focus.lerp(route_focus, 0.32)
			var hands := sofa.world_grip(player.character_slot - 1) + Vector3.UP * 0.15
			steer(Vector3.ZERO, opening.lerp(hands, smoothstep(0.58, INTRO_SECONDS, game.elapsed)))
			return


func _after_render() -> void:
	if game == null or game.local_player == null or game.players.size() != 2:
		_last_render_us = 0
		return
	var now := Time.get_ticks_usec()
	if _measure:
		_actual_size = Vector2i(root.get_texture().get_size())
		if game.elapsed < 2.0 or game.result != 0:
			_last_render_us = 0
			return
		if _last_render_us != 0:
			_frame_times_us.append(now - _last_render_us)
		_last_render_us = now
		return
	if _capture_directory.is_empty() or _capture_failed or game.elapsed < 0.30 or now < _next_capture_us:
		return
	var frame := root.get_texture().get_image()
	if frame == null or frame.is_empty():
		return
	var path := _capture_directory.path_join("frame_%06d.jpg" % (_capture_count + 1))
	if frame.save_jpg(path, 0.93) != OK:
		printerr("ART REPLAY ERROR: could not write frame ", path)
		_capture_failed = true
		return
	if _capture_first_us == 0:
		_capture_first_us = now
	_capture_last_us = now
	_capture_count += 1
	# Save one real frame per sample. If a render misses a slot, do not write duplicates.
	_next_capture_us = _capture_first_us + (1 + (now - _capture_first_us) / CAPTURE_INTERVAL_US) * CAPTURE_INTERVAL_US


func _report_measurement() -> void:
	var total_us := 0
	for sample in _frame_times_us:
		total_us += sample
	_frame_times_us.sort()
	var count := _frame_times_us.size()
	var slow_frame := _frame_times_us[clampi(ceili(count * 0.95) - 1, 0, count - 1)]
	print("ART MEASURE level=", game.level_id, " size=", _actual_size.x, "x", _actual_size.y,
			" quality=Low cap=", Engine.max_fps, " frames=", count, " seconds=", "%.2f" % (total_us / 1_000_000.0),
			" mean_fps=", "%.2f" % (1_000_000.0 * count / total_us), " p95_ms=", "%.2f" % (slow_frame / 1000.0),
			" gpu=", RenderingServer.get_video_adapter_name())
