extends Node

const RECORDS := "user://coop-deliveries.cfg"

var options: Dictionary
var completed := ConfigFile.new()
var _bot_process := 0
var has_bot: bool:
	get:
		return _bot_process > 0 and OS.is_process_running(_bot_process)

func _ready() -> void:
	options = _parse(OS.get_cmdline_user_args())
	completed.load(RECORDS)

func _parse(args: PackedStringArray) -> Dictionary:
	var result := {"host": false, "join": "", "port": 7777, "test": false, "bot": false,
		"with_bot": false, "auto_start": false, "qa": "", "level": 1, "capture": ""}
	var index := 0
	while index < args.size():
		var arg := args[index]
		match arg:
			"--host":
				result.host = true
			"--test-mode":
				result.test = true
			"--bot":
				result.bot = true
			"--with-bot":
				result.with_bot = true
			"--auto-start":
				result.auto_start = true
			"--join", "--port", "--level", "--capture-dir", "--qa":
				if index + 1 < args.size() and not args[index + 1].begins_with("--"):
					index += 1
					match arg:
						"--join": result.join = args[index]
						"--port": result.port = clampi(args[index].to_int(), 1, 65535)
						"--level": result.level = clampi(args[index].to_int(), 0, 3)
						"--qa": result.qa = args[index]
						"--capture-dir": result.capture = args[index]
		index += 1
	if result.test:
		result.level = 0
	return result

func label_for(id: int) -> String:
	var russian := ["Тестовый склад", "Квартира", "Чердак", "Спящий кот"]
	var english := ["Practice warehouse", "The Apartment", "The Attic", "Sleeping Cat"]
	id = clampi(id, 0, 3)
	return SettingsManager.text_for(russian[id], english[id])

func record_delivery(id: int) -> void:
	if options.qa != "" or id < 1:
		return
	completed.set_value("deliveries", str(id), int(completed.get_value("deliveries", str(id), 0)) + 1)
	completed.save(RECORDS)

func start_bot(port: int) -> int:
	stop_bot()
	var args := PackedStringArray(["--headless", "--audio-driver", "Dummy"])
	if not OS.has_feature("template"):
		args.append_array(PackedStringArray(["--path", ProjectSettings.globalize_path("res://")]))
	args.append_array(PackedStringArray(["--", "--join", "127.0.0.1", "--port", str(port),
		"--bot", "--low-graphics"]))
	_bot_process = OS.create_process(OS.get_executable_path(), args)
	return _bot_process

func stop_bot() -> void:
	if _bot_process > 0 and OS.is_process_running(_bot_process):
		OS.kill(_bot_process)
	_bot_process = 0

func _exit_tree() -> void:
	stop_bot()
