extends Node

signal changed

const PATH := "user://coop-settings.cfg"
const KEYS := {
	&"move_forward": KEY_W, &"move_back": KEY_S, &"move_left": KEY_A, &"move_right": KEY_D,
	&"jump": KEY_SPACE, &"crouch": KEY_CTRL, &"sprint": KEY_SHIFT, &"regrip": KEY_R,
	&"interact": KEY_E, &"pause": KEY_ESCAPE
}
const BUTTONS := {&"grab": MOUSE_BUTTON_LEFT, &"release": MOUSE_BUTTON_RIGHT}
const QUALITY := ["Low", "Medium", "High", "Ultra"]

var language := "ru"
var sensitivity := 0.0025
var fov := 78.0
var quality := 0
var fps_limit := 60
var resolution := Vector2i(1120, 700)
var volume := 0.72
var reduced := false
var _config := ConfigFile.new()

func _ready() -> void:
	_config.load(PATH)
	language = "en" if _config.get_value("video", "language", "ru") == "en" else "ru"
	fov = clampf(_config.get_value("video", "fov", 78.0), 60.0, 105.0)
	sensitivity = clampf(_config.get_value("input", "sensitivity", 0.0025), 0.0004, 0.009)
	quality = clampi(_config.get_value("video", "quality", 0), 0, 3)
	fps_limit = clampi(_config.get_value("video", "fps", 60), 30, 144)
	resolution = _config.get_value("video", "resolution", Vector2i(1120, 700))
	volume = clampf(_config.get_value("audio", "volume", 0.72), 0, 1)
	var args := OS.get_cmdline_user_args()
	reduced = "--low-graphics" in args or "--qa" in args
	for action: StringName in KEYS:
		var event := InputEventKey.new()
		event.physical_keycode = KEYS[action]
		_install(action, event)
	for action: StringName in BUTTONS:
		var event := InputEventMouseButton.new()
		event.button_index = BUTTONS[action]
		_install(action, event)
	apply()

func _install(action: StringName, default_event: InputEvent) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	var event: InputEvent = _config.get_value("bindings", action, default_event)
	InputMap.action_add_event(action, event)

func text_for(ru: String, en: String) -> String:
	return en if language == "en" else ru

func binding_label(action: StringName) -> String:
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return ""
	var event := events[0]
	if event is InputEventKey:
		return OS.get_keycode_string(event.physical_keycode)
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			return text_for("ЛКМ", "LMB")
		if event.button_index == MOUSE_BUTTON_RIGHT:
			return text_for("ПКМ", "RMB")
	return event.as_text()

func rebind(action: StringName, event: InputEvent) -> void:
	var clean: InputEvent
	if event is InputEventKey:
		var key := InputEventKey.new()
		key.physical_keycode = event.physical_keycode
		clean = key
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
		var mouse := InputEventMouseButton.new()
		mouse.button_index = event.button_index
		clean = mouse
	else:
		return
	var previous := InputMap.action_get_events(action)
	for other: StringName in KEYS.keys() + BUTTONS.keys():
		if other != action and InputMap.action_has_event(other, clean) and not previous.is_empty():
			InputMap.action_erase_events(other)
			InputMap.action_add_event(other, previous[0])
			_config.set_value("bindings", other, previous[0])
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, clean)
	_config.set_value("bindings", action, clean)
	save()

func save() -> void:
	_config.set_value("video", "language", language)
	_config.set_value("video", "fov", fov)
	_config.set_value("video", "quality", quality)
	_config.set_value("video", "fps", fps_limit)
	_config.set_value("video", "resolution", resolution)
	_config.set_value("audio", "volume", volume)
	_config.set_value("input", "sensitivity", sensitivity)
	_config.save(PATH)
	apply()

func apply() -> void:
	Engine.max_fps = 30 if reduced else fps_limit
	if DisplayServer.get_name() != "headless":
		get_window().size = Vector2i(800, 600) if reduced else resolution
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(volume, 0.001)))
	changed.emit()
