extends CanvasLayer

const GARAGE := preload("res://scripts/ui/Garage.gd")
const GOLD := Color("#e6bc74")
const INK := Color("#151b19")
const PAPER := Color("#fbf1db")
const MUTED := Color("#cfc6ac")
const GREEN := Color("#88cbb1")
const RED := Color("#ff9a76")
const ACTION_LABELS := [
	[&"move_forward", "Вперёд", "Forward"], [&"move_back", "Назад", "Back"],
	[&"move_left", "Влево", "Left"], [&"move_right", "Вправо", "Right"],
	[&"jump", "Прыгнуть", "Jump"], [&"crouch", "Присесть / опустить край", "Crouch / lower end"],
	[&"sprint", "Бежать / поднять край", "Sprint / raise end"], [&"interact", "Взаимодействовать", "Interact"],
	[&"grab", "Схватить", "Grab"], [&"release", "Отпустить", "Release"],
	[&"regrip", "Перехватить", "Regrip"], [&"pause", "Пауза", "Pause"]
]

var game: GameSession
var garage: Node3D
var root: Control
var page := "main"
var settings_back := "main"
var message := ""
var choice := 1
var waiting_for_key: StringName
var pending: Button
var job: Label
var status: Label
var grip: Label
var notice: Label
var challenge: Label
var meter: ProgressBar
var meter_text: Label
var _theme: Theme
var _frame_queued := false
var _room_open := false

func _ready() -> void:
	game = get_parent() as GameSession
	_theme = _make_theme()
	game.level_changed.connect(_level_changed)
	game.result_changed.connect(_result_changed)
	NetworkManager.changed.connect(_room_changed)
	NetworkManager.failed.connect(_network_error)
	_show("main")

func _t(ru: String, en: String) -> String:
	return SettingsManager.text_for(ru, en)

func _room_changed() -> void:
	var opened := not NetworkManager.players.is_empty() or NetworkManager.connecting
	if opened and game.world == null and page in ["main", "join", "host", "play"]:
		_show("lobby")
	if not opened and _room_open and game.world == null:
		GameManager.stop_bot()
		_show("main")
	_room_open = opened

func _level_changed() -> void:
	# Room changes can clear and build a level in the same frame.
	if not _frame_queued:
		_frame_queued = true
		_refresh_level.call_deferred()

func _refresh_level() -> void:
	_frame_queued = false
	if game.world != null:
		message = ""
		game.pause_input(false)
		_show("hud")
	elif not NetworkManager.in_match:
		_show("lobby" if not NetworkManager.players.is_empty() else "main")

func _result_changed() -> void:
	if game.result != 0:
		game.pause_input(true)
		_show("result")

func _show(target: String) -> void:
	page = target
	waiting_for_key = &""
	pending = null
	job = null
	if is_instance_valid(root):
		remove_child(root)
		root.queue_free()
	if game.world == null and garage == null:
		garage = Node3D.new()
		garage.name = "Garage"
		garage.set_script(GARAGE)
		add_child(garage)
	elif game.world != null and garage != null:
		remove_child(garage)
		garage.queue_free()
		garage = null
	root = Control.new()
	root.theme = _theme
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE)
	if page == "hud":
		_build_hud()
		return
	_build_menu()

func _build_menu() -> void:
	var shade := ColorRect.new()
	shade.color = Color(0.04, 0.06, 0.05, 0.64 if game.world != null else 0.28)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var margin := MarginContainer.new()
	root.add_child(margin)
	margin.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	margin.offset_left = 43
	margin.offset_right = 512
	margin.offset_top = 30
	margin.offset_bottom = -27
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _box(Color(0.08, 0.11, 0.10, 0.96), GOLD, 0, 3))
	margin.add_child(frame)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	frame.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	scroll.add_child(content)
	match page:
		"main": _main(content)
		"play", "host", "join": _connection_menu(content)
		"lobby": _lobby(content)
		"levels": _levels(content)
		"characters": _characters(content)
		"settings": _settings(content)
		"about": _about(content)
		"pause": _pause(content)
		"result": _result(content)
	if message != "":
		_label(content, message, 17, RED)
	frame.modulate.a = 0.0
	create_tween().tween_property(frame, "modulate:a", 1.0, 0.18)
	for child in content.get_children():
		if child is Button and not child.disabled:
			_focus_when_attached.call_deferred(child)
			break

func _focus_when_attached(button: Button) -> void:
	if is_instance_valid(button) and button.is_inside_tree():
		button.grab_focus()

func _main(content: VBoxContainer) -> void:
	_label(content, _t("Ещё\nсантиметр", "Just One\nMore Inch"), 65, PAPER)
	_label(content, _t("Служба переездов Батона и Кекса", "Baton & Cupcake Moving Co."), 19, GOLD)
	_rule(content)
	_button(content, _t("Играть", "Play"), func(): _show("play"), true)
	_button(content, _t("Создать комнату", "Host a room"), func(): _show("host"))
	_button(content, _t("Подключиться по IP", "Join by IP"), func(): _show("join"))
	_button(content, _t("Тренировка с ботом", "Practice with a bot"), _start_training)
	_button(content, _t("Выбор уровня", "Choose a level"), func(): _show("levels"))
	_button(content, _t("Персонажи", "Characters"), func(): _show("characters"))
	_button(content, _t("Настройки", "Settings"), func(): _open_settings("main"))
	var footer := HBoxContainer.new()
	content.add_child(footer)
	_button(footer, _t("Об игре", "About"), func(): _show("about"))
	_button(footer, _t("Выход", "Quit"), func(): get_tree().quit())
	if NetworkManager.can_reconnect:
		_button(content, _t("Подключиться снова", "Reconnect"), func(): NetworkManager.reconnect())

func _connection_menu(content: VBoxContainer) -> void:
	if page == "play":
		_title(content, _t("Новый заказ", "New delivery"))
		_button(content, _t("Создать комнату", "Host a room"), func(): _show("host"), true)
		_button(content, _t("Подключиться по IP", "Join by IP"), func(): _show("join"))
		_button(content, _t("Тренировка с ботом", "Practice with a bot"), _start_training)
	else:
		_title(content, _t("Создать комнату", "Host a room") if page == "host"
			else _t("Подключиться", "Join a room"))
		var ip: LineEdit
		var hosting := page == "host"
		if not hosting:
			ip = _field(content, _t("IP или имя компьютера", "IP or computer name"), "127.0.0.1")
		var port := _field(content, _t("Порт UDP", "UDP port"), str(GameManager.options.port))
		_button(content, _t("Открыть комнату", "Open room") if hosting else _t("Войти", "Join"), func():
			message = ""
			if hosting:
				if NetworkManager.host(port.text.to_int()) == OK:
					NetworkManager.choose_level(choice)
			else:
				NetworkManager.join(ip.text, port.text.to_int())
		, true)
	_back(content, "main")

func _start_training() -> void:
	message = ""
	if NetworkManager.host(GameManager.options.port) != OK:
		return
	NetworkManager.choose_level(choice)
	if GameManager.start_bot(NetworkManager.port) <= 0:
		message = _t("Не удалось запустить Кекса.", "Cupcake failed to start.")
	_show("lobby")

func _lobby(content: VBoxContainer) -> void:
	_title(content, _t("Бригада", "Crew"))
	_label(content, "%s  /  %d" % [NetworkManager.address, NetworkManager.port], 17, GOLD)
	var roster := _label(content, "", 21, PAPER)
	var ready := _button(content, "", func():
		var entry: Dictionary = NetworkManager.players.get(multiplayer.get_unique_id(), {})
		if not entry.is_empty():
			NetworkManager.set_ready(not entry.ready)
	)
	var begin: Button
	var level_menu: OptionButton
	if NetworkManager.hosted:
		_label(content, _t("Место заказа", "Delivery site"), 18, MUTED)
		level_menu = OptionButton.new()
		content.add_child(level_menu)
		for id in range(4):
			level_menu.add_item(GameManager.label_for(id), id)
		level_menu.select(NetworkManager.level_id)
		level_menu.item_selected.connect(func(index: int): NetworkManager.choose_level(index))
		begin = _button(content, _t("Начать смену", "Start shift"), func(): NetworkManager.start_match(), true)
	var order := _label(content, "", 18, GOLD)
	_button(content, _t("Покинуть комнату", "Leave room"), _leave)
	var update := func():
		var lines := PackedStringArray()
		lines.append(_t("Игроки  %d/2", "Players  %d/2") % NetworkManager.players.size())
		for slot in [1, 2]:
			var mover := _t("Батон", "Baton") if slot == 1 else _t("Кекс", "Cupcake")
			var row := _t("свободно", "open")
			for record: Dictionary in NetworkManager.players.values():
				if record.slot == slot:
					row = _t("готов", "ready") if record.ready else _t("на месте", "present")
					if slot == 2:
						row += "   %d %s" % [record.ping, _t("мс", "ms")]
			lines.append("%s   %s" % [mover, row])
		if NetworkManager.connecting:
			lines.append(_t("Соединяемся…", "Connecting…"))
		roster.text = "\n".join(lines)
		var record: Dictionary = NetworkManager.players.get(multiplayer.get_unique_id(), {})
		ready.disabled = record.is_empty()
		ready.text = (_t("Снять готовность", "Stand down") if record.get("ready", false)
			else _t("Я готов", "Ready"))
		if is_instance_valid(begin):
			begin.disabled = NetworkManager.players.size() != 2 or not _everyone_ready()
		if is_instance_valid(level_menu):
			level_menu.select(NetworkManager.level_id)
		order.text = GameManager.label_for(NetworkManager.level_id)
	content.tree_exiting.connect(func():
		if NetworkManager.changed.is_connected(update):
			NetworkManager.changed.disconnect(update)
	)
	NetworkManager.changed.connect(update)
	update.call()

func _everyone_ready() -> bool:
	for record: Dictionary in NetworkManager.players.values():
		if not record.ready:
			return false
	return true

func _levels(content: VBoxContainer) -> void:
	_title(content, _t("Заказы", "Delivery sites"))
	for id in [1, 2, 3, 0]:
		var label := GameManager.label_for(id)
		if id == choice:
			label += _t("  (выбран)", "  (selected)")
		_button(content, label, func():
			choice = id
			_show("main")
		, choice == id)
	_back(content, "main")

func _characters(content: VBoxContainer) -> void:
	_title(content, _t("Батон и Кекс", "Baton & Cupcake"))
	_label(content, _t("Батон в зелёной куртке открывает комнату. Кекс в оранжевой приходит на помощь.",
		"Baton in green hosts the room. Cupcake in orange comes to help."), 20, MUTED)
	_back(content, "main")

func _about(content: VBoxContainer) -> void:
	_title(content, _t("Ещё сантиметр", "Just One More Inch"))
	_label(content, _t("Кооперативная игра для двух грузчиков. Возьмитесь за разные края дивана и донесите его до размеченной зоны.",
		"A co-op game for two movers. Take opposite ends of the sofa and set it down in the marked delivery area."), 21, PAPER)
	var version: String = ProjectSettings.get_setting("application/config/version", "")
	_label(content, _t("Сетевая сборка %s", "Co-op build %s") % version, 16, GOLD)
	_back(content, "main")

func _pause(content: VBoxContainer) -> void:
	_title(content, _t("Передышка", "Breather"))
	_button(content, _t("Вернуться к дивану", "Back to the sofa"), _resume, true)
	_button(content, _t("Настройки", "Settings"), func(): _open_settings("pause"))
	if NetworkManager.hosted:
		if GameManager.has_bot:
			_label(content, _t("Команды Кексу", "Commands for Cupcake"), 17, GOLD)
			var bot_commands := HBoxContainer.new()
			content.add_child(bot_commands)
			_button(bot_commands, _t("За мной", "Follow"), func(): game.command_bot(&"follow"))
			_button(bot_commands, _t("Стой", "Hold"), func(): game.command_bot(&"hold"))
			_button(bot_commands, _t("Отпусти", "Release"), func(): game.command_bot(&"release"))
		_button(content, _t("Вернуться в лобби", "Return to lobby"), func(): NetworkManager.end_match())
	_button(content, _t("Покинуть комнату", "Leave room"), _leave)

func _result(content: VBoxContainer) -> void:
	var title := _t("Доставлено", "Delivered")
	if game.result == -1:
		title = _t("Кот проснулся", "The cat woke up")
	elif game.result == -2:
		title = _t("Диван не пережил переезд", "The sofa didn't survive")
	_title(content, title)
	_label(content, "%s     %02d:%02d" % [GameManager.label_for(game.level_id), int(game.elapsed) / 60, int(game.elapsed) % 60], 20, GOLD)
	if NetworkManager.hosted:
		_button(content, _t("Повторить заказ", "Retry delivery"), func(): NetworkManager.end_match(), true)
		if game.result == 1 and game.level_id < 3:
			_button(content, _t("Следующий заказ", "Next delivery"), func():
				var next := game.level_id + 1
				NetworkManager.end_match()
				NetworkManager.choose_level(next)
			)
	else:
		_label(content, _t("Батон выбирает следующий заказ.", "Baton can choose the next delivery."), 18, MUTED)
	_button(content, _t("Покинуть комнату", "Leave room"), _leave)

func _leave() -> void:
	NetworkManager.close_room()
	GameManager.stop_bot()
	message = ""
	_show("main")

func _resume() -> void:
	if game.world != null:
		game.pause_input(false)
		_show("hud")

func _open_settings(back: String) -> void:
	settings_back = back
	_show("settings")

func _settings(content: VBoxContainer) -> void:
	_title(content, _t("Настройки", "Settings"))
	_option(content, _t("Язык", "Language"), ["Русский", "English"], int(SettingsManager.language == "en"), func(index: int):
		SettingsManager.language = "en" if index == 1 else "ru"
		SettingsManager.save()
		if garage != null:
			remove_child(garage)
			garage.queue_free()
			garage = null
		_show("settings")
	)
	_option(content, _t("Графика (со следующего заказа)", "Graphics (applies next delivery)"), SettingsManager.QUALITY, SettingsManager.quality, func(index: int):
		SettingsManager.quality = index
		SettingsManager.save()
	)
	var sizes := [Vector2i(800, 600), Vector2i(1120, 700), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
	_option(content, _t("Размер окна", "Window size"), ["800×600", "1120×700", "1280×720", "1440×900", "1920×1080"],
		maxi(0, sizes.find(SettingsManager.resolution)), func(index: int):
			SettingsManager.resolution = sizes[index]
			SettingsManager.save()
	)
	var caps := [30, 60, 90, 120, 144]
	_option(content, _t("Ограничение FPS", "Frame limit"), ["30", "60", "90", "120", "144"],
		maxi(0, caps.find(SettingsManager.fps_limit)), func(index: int):
			SettingsManager.fps_limit = caps[index]
			SettingsManager.save()
	)
	_slider(content, _t("Угол обзора", "Field of view"), 60, 105, 1, SettingsManager.fov, func(value: float):
		SettingsManager.fov = value
		SettingsManager.save()
	)
	_slider(content, _t("Чувствительность мыши", "Mouse sensitivity"), 0.0004, 0.009, 0.0001, SettingsManager.sensitivity, func(value: float):
		SettingsManager.sensitivity = value
		SettingsManager.save()
	)
	_slider(content, _t("Громкость", "Volume"), 0, 1, 0.025, SettingsManager.volume, func(value: float):
		SettingsManager.volume = value
		SettingsManager.save()
	)
	_rule(content)
	_label(content, _t("Управление", "Controls"), 22, GOLD)
	for entry: Array in ACTION_LABELS:
		var action: StringName = entry[0]
		var item := _button(content, "%s     %s" % [_t(entry[1], entry[2]), SettingsManager.binding_label(action)], Callable())
		item.pressed.connect(func():
			waiting_for_key = action
			pending = item
			item.text = _t("Нажмите клавишу или кнопку мыши", "Press a key or mouse button")
		)
	_back(content, settings_back)

func _build_hud() -> void:
	var top := _hud_column(Vector2(24, 21), Vector2.ZERO)
	job = _label(top, "", 25, PAPER)
	status = _label(top, "", 17, GOLD)
	meter_text = _label(top, "", 17, PAPER)
	meter = ProgressBar.new()
	meter.max_value = 100.0
	meter.show_percentage = false
	meter.custom_minimum_size = Vector2(247, 6)
	meter.add_theme_stylebox_override("background", _meter(Color("#304038")))
	meter.add_theme_stylebox_override("fill", _meter(GOLD))
	top.add_child(meter)
	var center := ColorRect.new()
	center.color = Color(0.99, 0.95, 0.87, 0.83)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	center.offset_left = -2
	center.offset_right = 2
	center.offset_top = -2
	center.offset_bottom = 2
	var lower := _hud_column(Vector2(24, -152), Vector2(0, 1))
	notice = _label(lower, "", 21, GOLD)
	challenge = _label(lower, "", 19, PAPER)
	grip = _label(lower, "", 20, MUTED)

func _hud_column(offset: Vector2, anchor: Vector2) -> VBoxContainer:
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(column)
	column.anchor_left = anchor.x
	column.anchor_right = anchor.x
	column.anchor_top = anchor.y
	column.anchor_bottom = anchor.y
	column.offset_left = offset.x
	column.offset_top = offset.y
	column.offset_right = offset.x + 450
	column.offset_bottom = offset.y + 105
	column.add_theme_constant_override("separation", 5)
	return column

func _process(_delta: float) -> void:
	if page != "hud" or game.world == null or game.local_player == null or game.sofa == null or job == null:
		return
	job.text = GameManager.label_for(game.level_id)
	status.text = _t("Ждём напарника", "Waiting for your partner") if game.players.size() < 2 else _t("Донесите диван до разметки", "Set the sofa down in the marked area")
	meter_text.text = (_t("Шум", "Noise") + "   %d%%" % roundi(game.noise * 100.0)
		if game.level_id == 3 else _t("Диван", "Sofa") + "   %d%%" % roundi(100.0 - game.sofa.damage))
	meter.value = game.noise * 100.0 if game.level_id == 3 else 100.0 - game.sofa.damage
	var carry := game.sofa.grip_for(game.local_player.owner_peer_id) >= 0
	if carry:
		grip.text = _t("%s поднять     %s опустить     %s отпустить",
			"%s raise     %s lower     %s release") % [_key(&"sprint"), _key(&"crouch"), _key(&"release")]
	else:
		grip.text = _t("%s взяться за край     %s взаимодействовать",
			"%s grab an end     %s interact") % [_key(&"grab"), _key(&"interact")]
	notice.text = game.notice if game.notice_time > 0 else ""
	challenge.text = _challenge_text()

func _challenge_text() -> String:
	var state := game.challenge_state
	var kind: int = state[0]
	if kind < 0:
		return ""
	var texts := [
		_t("Держите диван ровно", "Keep the sofa level"),
		_t("Нажмите %s вместе", "Press %s together") % _key(&"interact"),
		_t("Напарник даст команду", "Your partner has the timing cue"),
		_t("Поднимите один край", "Lift one end"),
		_t("Один поднимает, второй опускает", "One raises, the other lowers"),
		_t("Замедлитесь и держите ровно", "Slow down and hold steady"),
		_t("На скользком полу двигайтесь медленно", "Move slowly on the slippery floor")
	]
	if kind == CriticalInch.TIMING and game.local_player.character_slot == int(state[3]):
		texts[kind] = _t("Нажмите %s на 1,5 сек.", "Press %s at 1.5 sec.") % _key(&"interact")
	return "%s   %0.1f" % [texts[kind], state[1]]

func _key(action: StringName) -> String:
	return SettingsManager.binding_label(action)

func _input(event: InputEvent) -> void:
	if (waiting_for_key != &"" and event.is_pressed() and not event.is_echo()
		and (event is InputEventKey or event is InputEventMouseButton)):
		if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			return
		SettingsManager.rebind(waiting_for_key, event)
		get_viewport().set_input_as_handled()
		_show("settings")
		return
	if game.world == null or not event.is_action_pressed("pause", false, true):
		return
	get_viewport().set_input_as_handled()
	match page:
		"hud":
			game.pause_input(true)
			_show("pause")
		"pause": _resume()
		"settings": _show(settings_back)

func _network_error(reason: String) -> void:
	var errors := {
		"network_invalid_port": _t("Нужен порт от 1 до 65535.", "Enter a port from 1 to 65535."),
		"network_ip_required": _t("Введите адрес хоста.", "Enter the host address."),
		"network_host_failed": _t("Комната не открылась. Попробуйте другой порт.", "Couldn't open the room. Try a different port."),
		"network_join_failed": _t("Не удалось связаться с хостом.", "Couldn't reach the host."),
		"network_join_timeout": _t("Хост не ответил вовремя. Проверьте адрес и порт.", "The host didn't respond in time. Check the address and port."),
		"network_server_disconnected": _t("Связь с хостом прервалась.", "Lost connection to the host."),
		"network_version_mismatch": _t("У игроков разные версии игры.", "Players have different game versions."),
		"network_room_full": _t("В комнате уже два игрока.", "The room already has two players."),
		"network_kicked": _t("Хост отключил вас от комнаты.", "The host removed you from the room."),
		"network_session_active": _t("Сначала выйдите из текущей комнаты.", "Leave your current room first.")
	}
	message = errors.get(reason, _t("Ошибка подключения.", "Connection error."))
	_show(page if game.world == null and page in ["host", "join"] else "main")

func _title(content: Control, title: String) -> void:
	_label(content, title, 39, PAPER)
	_rule(content)

func _rule(content: Control) -> void:
	var line := HSeparator.new()
	content.add_child(line)

func _back(content: Control, target: String) -> void:
	_button(content, _t("Назад", "Back"), func(): _show(target))

func _label(content: Control, text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if page == "hud":
		label.add_theme_constant_override("outline_size", 5)
		label.add_theme_color_override("font_outline_color", Color("#151913"))
	content.add_child(label)
	return label

func _field(content: Control, caption: String, value: String) -> LineEdit:
	_label(content, caption, 17, MUTED)
	var entry := LineEdit.new()
	entry.text = value
	entry.custom_minimum_size.y = 42
	content.add_child(entry)
	return entry

func _button(content: Control, caption: String, callback: Callable, primary := false) -> Button:
	var button := Button.new()
	button.text = caption
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size.y = 42
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(button)
	if primary:
		button.add_theme_stylebox_override("normal", _box(GOLD, GOLD))
		button.add_theme_stylebox_override("hover", _box(Color("#ffd794"), GOLD))
		button.add_theme_stylebox_override("pressed", _box(Color("#c69955"), GOLD))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
			button.add_theme_color_override(state, INK)
	if callback.is_valid():
		button.pressed.connect(callback)
	return button

func _option(content: Control, caption: String, items: Array, selected: int, callback: Callable) -> void:
	_label(content, caption, 17, MUTED)
	var select := OptionButton.new()
	for item: String in items:
		select.add_item(item)
	select.select(selected)
	select.item_selected.connect(callback)
	content.add_child(select)

func _slider(content: Control, caption: String, lower: float, upper: float, step: float, value: float, callback: Callable) -> void:
	_label(content, caption, 17, MUTED)
	var slider := HSlider.new()
	slider.min_value = lower
	slider.max_value = upper
	slider.step = step
	slider.value = value
	slider.custom_minimum_size.y = 20
	slider.value_changed.connect(callback)
	content.add_child(slider)

func _meter(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	return style

func _box(fill: Color, edge: Color, sides := 1, left := 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(sides)
	style.border_width_left = left
	style.content_margin_left = 15
	style.content_margin_right = 15
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _make_theme() -> Theme:
	var theme := Theme.new()
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI"])
	theme.default_font = font
	theme.default_font_size = 19
	for control in ["Button", "OptionButton", "LineEdit"]:
		theme.set_stylebox("normal", control, _box(Color("#24302b"), Color("#465248")))
		theme.set_stylebox("hover", control, _box(Color("#34433a"), GOLD))
		theme.set_stylebox("pressed", control, _box(Color("#1b2620"), GOLD))
		var focus := _box(Color.TRANSPARENT, GOLD, 2, 2)
		focus.draw_center = false
		theme.set_stylebox("focus", control, focus)
		theme.set_color("font_color", control, PAPER)
		theme.set_color("font_hover_color", control, PAPER)
		theme.set_color("font_disabled_color", control, Color("#a5aa9b"))
		theme.set_stylebox("disabled", control, _box(Color("#26312a"), Color("#343d35")))
	theme.set_stylebox("panel", "PopupMenu", _box(INK, GOLD))
	theme.set_stylebox("hover", "PopupMenu", _meter(Color("#3a493e")))
	theme.set_color("font_color", "PopupMenu", PAPER)
	return theme
