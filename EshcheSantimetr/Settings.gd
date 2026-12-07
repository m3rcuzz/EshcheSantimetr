extends CanvasLayer
var cfg := ConfigFile.new()
var shade := ColorRect.new()
var card := VBoxContainer.new()
var music := AudioStreamPlayer.new()
var options: OptionButton
var resume := Button.new()
var ready_for_input := false
var started := false
var contract:OptionButton
var heading := Label.new()

func value(key:String, fallback:Variant) -> Variant:
	return cfg.get_value("game",key,fallback)

func save_value(key:String, data:Variant) -> void:
	cfg.set_value("game",key,data)
	cfg.save("user://delivery.cfg")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 8
	cfg.load("user://delivery.cfg")
	for bus in ["Music","Effects"]:
		if AudioServer.get_bus_index(bus)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
	music.bus = "Music"
	add_child(music)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color("#10191eea")
	var middle := CenterContainer.new()
	shade.add_child(middle)
	middle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#253237")
	style.set_corner_radius_all(12)
	for side in [SIDE_LEFT,SIDE_RIGHT,SIDE_TOP,SIDE_BOTTOM]: style.set_content_margin(side,24)
	panel.add_theme_stylebox_override("panel",style)
	middle.add_child(panel)
	panel.add_child(card)
	card.custom_minimum_size.x = 410
	card.add_theme_constant_override("separation",8)
	heading.text = "Ещё сантиметр"
	heading.add_theme_font_size_override("font_size",30)
	card.add_child(heading)
	var note := Label.new()
	note.text = "Шесть остановок · Два игрока за одной клавиатурой"
	note.modulate = Color("#9edac8")
	card.add_child(note)
	var guide := Label.new()
	guide.text = "Батон: WASD и Пробел     Кекс: стрелки и Enter\nНазовите, кто ставит край. Второй обходит диван.\nНажмите свою кнопку ещё раз, чтобы поднять край."
	card.add_child(guide)
	contract = pick("Условия доставки",["Эксперт · 1 падение","Обычные · 3 падения"],int(value("contract",1)))
	contract.item_selected.connect(func(i:int): save_value("contract",i))
	var tracks := pick("Музыка",["Тихий вечер","После дождя","Выключена"],int(value("track",0)))
	tracks.item_selected.connect(set_track)
	for item in [["Master","Общая громкость",80],["Music","Музыка",37],["Effects","Звуки игры",82]]:
		var row := line(item[1])
		var slider := HSlider.new()
		row.add_child(slider)
		slider.custom_minimum_size.x = 153
		slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		slider.max_value = 100
		slider.value = float(value(item[0],item[2]))
		var number := Label.new()
		number.custom_minimum_size.x = 45
		row.add_child(number)
		number.text = "%d%%" % int(slider.value)
		var bus: String = item[0]
		volume(bus,slider.value)
		slider.value_changed.connect(func(v:float):
			volume(bus,v)
			number.text = "%d%%" % int(v)
			save_value(bus,v))
	var fx := pick("Звуки шагов",["По поверхности","Мягкие","Деревянные"],int(value("steps",0)))
	fx.item_selected.connect(func(i:int): save_value("steps",i); get_parent().sound("step"))
	options = pick("Графика",["Низкая","Средняя","Высокая"],int(value("graphics",1)))
	options.item_selected.connect(func(i:int): graphics(i); save_value("graphics",i))
	resume.text = "Начать доставку"
	card.add_child(resume)
	var album := Button.new()
	album.text = "Открытки с маршрута"
	card.add_child(album)
	album.pressed.connect(func():
		var directory := ProjectSettings.globalize_path("user://Открытки")
		if DirAccess.make_dir_recursive_absolute(directory)==OK: OS.shell_open(directory))
	resume.pressed.connect(close_menu)
	set_track(tracks.selected)
	graphics(options.selected)
	ready_for_input = true
	get_tree().paused = true
	resume.grab_focus()

func line(title:String) -> HBoxContainer:
	var row := HBoxContainer.new()
	card.add_child(row)
	var label := Label.new()
	label.text = title
	row.add_child(label)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row

func pick(title:String, labels:Array, selected:int) -> OptionButton:
	var row := line(title)
	var choice := OptionButton.new()
	row.add_child(choice)
	for s in labels: choice.add_item(s)
	choice.select(clampi(selected,0,labels.size()-1))
	return choice

func volume(bus:String, amount:float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(idx,amount<=0)
	AudioServer.set_bus_volume_db(idx,linear_to_db(maxf(.001,amount/100)))

func set_track(index:int) -> void:
	music.stop()
	if index<2:
		var path := "res://audio/%s.wav" % ["evening","rain"][index]
		var track := (load(path) as AudioStreamWAV).duplicate() as AudioStreamWAV
		track.loop_mode = AudioStreamWAV.LOOP_FORWARD
		track.loop_end = int(track.get_length()*track.mix_rate)
		music.stream = track
		music.play()
	save_value("track",index)

func graphics(preset:int) -> void:
	for light: OmniLight3D in get_tree().get_nodes_in_group("fixture"):
		light.shadow_enabled = preset>=1 and (preset==2 or get_tree().get_nodes_in_group("fixture").find(light)%2==0)
	for camera: Camera3D in get_parent().cameras:
		var view := camera.get_viewport()
		var frame := view.get_parent() as SubViewportContainer
		frame.stretch_shrink = 2 if preset==0 else 1
		view.msaa_3d = Viewport.MSAA_2X if preset==2 else Viewport.MSAA_DISABLED

func new_order() -> void:
	started = false
	contract.disabled = false
	resume.text = "Начать доставку"
	shade.show()
	get_tree().paused = true
	resume.grab_focus()

func close_menu() -> void:
	started = true
	contract.disabled=true
	shade.hide()
	get_tree().paused = false

func _input(event: InputEvent) -> void:
	if ready_for_input and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if shade.visible: close_menu()
		else:
			resume.text = "Продолжить доставку"
			shade.show()
			get_tree().paused = true
			resume.grab_focus()
