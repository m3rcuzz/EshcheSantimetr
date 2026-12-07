extends Node3D

const Shape := preload("res://CarryShape.gd")
const HALF := Shape.GRIP
const SPEED := 145.0
const START := Vector2(220, 325)
const ROOM := Rect2(40, 150, 880, 352)
const TARGET := Rect2(650, 205, 240, 240)
const WALLS := [Rect2(485,150,35,128), Rect2(485,370,35,132)]
const Art := preload("res://Art.gd")
var door := preload("res://Closer.gd").new()
var sofa := Node3D.new()
var movers: Array[Node3D] = []
var cameras: Array[Camera3D] = []
var panels: Array[Label] = []
var glance := [0.0, 0.0]
var message := Label.new()
var center := START
var axis := Vector2.DOWN
var tips: Array[Label] = []
var parked := [false, false]
var won := false
const Passenger := preload("res://Passenger.gd")
var cat := Passenger.new()
var phase := [0.0, 0.8]
var strides := [0.0, 0.0]
var crouch := [0.0, 0.0]
var clock := 0.0
var shock := 0.0
var blocked := false
var awakenings := 0
var gesture := [0.0, 0.0]
var poses: Array = [[], []]
var cushions: Array[Node3D] = []
var status := Label.new()
const Attic := preload("res://Attic.gd")
const Encounter := preload("res://Encounter.gd")
var attic := Attic.new()
var original := Node3D.new()
var overlay := Encounter.new()
const Wings := preload("res://Wings.gd")
var wings:Array[Node3D] = []
var gate_clear := false
var gate_trial := false
var gate_wait := false
var level := 1
var rear_down := false
var resumed := false
var footsteps := 0.0
var effects := {}
var velocity := Vector2.ZERO
var angular_speed := 0.0
var menu := preload("res://Settings.gd").new()
const Interior := preload("res://Interior.gd")
var check_success := false
const FragileTable := preload("res://Breakables.gd")
var tables:Array[Node3D]=[]
var collision_table:Node3D
var lost:=0
var prior_lost:=0
const STOPS := ["Подъезд", "Чердак", "Швейный цех", "Зимний сад", "Двор", "Мостки"]
var cards := preload("res://Postcards.gd").new()
var stage_retries := 0
var stage_meows := 0
var clean_stops: Array[bool] = []
var stage_started := 0.0
var split_times: Array[int] = []
var run_time:=0.0
var retries:=0
var retry_needed:=false
var notice:=""
var notice_time:=0.0
const Outdoor:=preload("res://Outdoor.gd")
var yard:=Outdoor.new()
var bridge:=Outdoor.new()
var jump_time:=-1.0
var lift_height:=0.0
var last_press:=[-5.,-5.]
var falling:=false
var hazard_reason:=""
var outdoor_check:=false
var angle_limit := deg_to_rad(75.0)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		var key:Key = event.physical_keycode
		if overlay.mode=="receipt" and event.pressed and key==KEY_R:
			overlay.begin("")
			enter_level(1)
			menu.new_order()
			return
		if overlay.mode!="":
			if overlay.mode in ["check","relay"]:
				var result:=overlay.respond(key,event.pressed)
				if result!=0: finish_check(result==1)
			return
		if not event.pressed: return
		if retry_needed:
			if key==KEY_R: restart_room()
			return
		if level==6 and key in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
			attempt_jump(0 if key==KEY_SPACE else 1)
			return
		if key in [KEY_Z,KEY_X,KEY_N,KEY_M] and can_pose():
			if cards.pose(key,clock,level):
				gesture = [1.0,1.0]
				refresh()
				sound("latch")
				notice = "Открытка «%s» · %d/6 за рейс" % [cards.TITLES[level-1],cards.count()]
				notice_time = 2.5
				capture_card(level)
			return
		match key:
			KEY_R:
				if won:
					enter_level(1)
					menu.new_order()
				else: restart_room()
			KEY_SHIFT:
				if level==2 and not won and at_hatch():
					if not rear_down and not resumed:
						rear_down = true
						sound("lift")
					elif rear_down and attic.opened and attic.hatch_angle>=1.49:
						rear_down = false
						resumed = true
						sound("lift")
			KEY_E:
				if level==2 and at_hatch() and rear_down and crouch[0]>=.98 and not attic.opened:
					attic.opened = true
					sound("latch")
			KEY_F:
				if cat.alert and not won:
					gesture[0] = 1
					overlay.spin(awakenings)
			KEY_SPACE:
				if not won and level!=2: parked[0] = not parked[0]
			KEY_ENTER, KEY_KP_ENTER:
				if not won and level!=2: parked[1] = not parked[1]
		refresh()

func can_pose() -> bool:
	return cards.available(level,center.x) and not cat.alert and overlay.mode=="" and not retry_needed and not won and not falling and jump_time<0

func capture_card(chapter: int) -> void:
	if DisplayServer.get_name()=="headless": return
	await RenderingServer.frame_post_draw
	var left := cameras[0].get_viewport().get_texture().get_image()
	var right := cameras[1].get_viewport().get_texture().get_image()
	if left==null or right==null: return
	left.convert(Image.FORMAT_RGB8)
	right.convert(Image.FORMAT_RGB8)
	var photo := Image.create_empty(left.get_width()+right.get_width(),maxi(left.get_height(),right.get_height()),false,Image.FORMAT_RGB8)
	photo.blit_rect(left,Rect2i(Vector2i.ZERO,left.get_size()),Vector2i.ZERO)
	photo.blit_rect(right,Rect2i(Vector2i.ZERO,right.get_size()),Vector2i(left.get_width(),0))
	var directory := ProjectSettings.globalize_path("user://Открытки")
	if DirAccess.make_dir_recursive_absolute(directory)==OK:
		photo.save_png(directory.path_join("%02d - %s.png" % [chapter,cards.TITLES[chapter-1]]))

func direction(left: Key, right: Key, up: Key, down: Key) -> Vector2:
	return Vector2(int(Input.is_physical_key_pressed(right)) - int(Input.is_physical_key_pressed(left)),
		int(Input.is_physical_key_pressed(down)) - int(Input.is_physical_key_pressed(up))).normalized()

func _physics_process(delta: float) -> void:
	if retry_needed: return
	if not won: run_time+=delta
	notice_time=maxf(0,notice_time-delta)
	clock += delta
	if overlay.mode!="":
		update_encounter(delta)
		return
	shock = move_toward(shock,0,delta*2)
	var old_pos: Vector2 = center
	var old_axis: Vector2 = axis
	for i in 2:
		var left := KEY_Q if i == 0 else KEY_J
		var right := KEY_E if i == 0 else KEY_L
		if i==0 and level==2 and at_hatch() and rear_down: right = KEY_NONE
		glance[i] = clampf(glance[i] + (int(Input.is_physical_key_pressed(left)) - int(Input.is_physical_key_pressed(right))) * delta * 1.8, -angle_limit, angle_limit)
	refresh()
	advance(relative_move(0, direction(KEY_A, KEY_D, KEY_W, KEY_S)), relative_move(1, direction(KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN)), delta)
	for i in 2:
		var end_move: Vector2 = center-old_pos + (axis-old_axis)*HALF*(2*i-1)
		strides[i] = lerpf(strides[i], minf(1,end_move.length()/delta/SPEED), 1-exp(-12*delta))
		phase[i] += strides[i]*delta*10
		crouch[i] = move_toward(crouch[i], float(parked[i] or (i==0 and rear_down)), delta*4)
		gesture[i] = move_toward(gesture[i],0,delta*1.6)
	footsteps += center.distance_to(old_pos)
	if footsteps>=32:
		footsteps=0
		sound("step")
	var was_alert := cat.alert
	var disturbance := absf(old_axis.angle_to(axis))
	if level==2: disturbance += absf(Attic.height(center.x/50)-Attic.height(old_pos.x/50))*.55
	cat.tick(delta, disturbance, won)
	if cat.alert and cat.patience<=0 and overlay.mode=="" and not won and not retry_needed:
		apply_check_result(false)
	elif not was_alert and cat.alert:
		awakenings += 1
		cat.voice.play()
	refresh()

func relative_move(i: int, input: Vector2) -> Vector2:
	if level>=5:
		return Vector2(-input.y, input.x)
	var basis := movers[i].global_transform.basis
	var right := Vector2(basis.x.x,basis.x.z).normalized()
	var back := Vector2(basis.z.x,basis.z.z).normalized()
	return right * input.x + back * input.y

func advance(first: Vector2, second: Vector2, delta: float) -> void:
	if won or overlay.mode!="": return
	if level == 1:
		door.step(delta, holding_door(), sofa_body(center, axis))
	if level==5:
		yard.update_stage(delta)
		var hit:=yard.obstacle(center,axis)
		if hit!="":
			fail_obstacle(hit)
			return
	if level==6:
		move_bridge(first,second,delta)
		return
	if level==2:
		if rear_down: return
		var walking := (first.x+second.x)*.5
		var before:=center.x
		var limit := Attic.END if resumed else Attic.STOP
		var grade := .64 if center.x>250 and center.x<650 else .84
		var goal := walking*SPEED*grade
		velocity.x = move_toward(velocity.x,goal,delta*(240 if absf(goal)>0 else 330))
		center.x = clampf(center.x+velocity.x*delta,220,limit)
		if not resumed and center.x>=limit and before<limit:
			if velocity.x>68:
				for table in tables:
					if table.is_visible_in_tree(): table.strike(velocity.x/92)
				notice="Лестница дрогнула! У люка двигайтесь по одному."
				notice_time=2.6
				sound("bump")
		if center.x>=limit or center.x<=220: velocity.x = 0
		if center.x>=Attic.END:
			complete_chapter()
		return
	if parked[0] and parked[1]:
		velocity = Vector2.ZERO
		angular_speed = 0
		return
	if level in [3,4] and gate_wait and not gate_clear:
		gate_trial=true
		overlay.begin("relay")
		return
	var next_center := center
	var next_axis := axis
	if parked[0] or parked[1]:
		var sign_to_free := 1.0 if parked[0] else -1.0
		var move := second if parked[0] else first
		var pivot := center - sign_to_free * HALF * axis
		velocity = Vector2.ZERO
		var target_spin := axis.cross(move)*sign_to_free*SPEED/(2.0*HALF)
		angular_speed = move_toward(angular_speed,target_spin,5.8*delta)
		var turn := angular_speed*delta
		next_axis = axis.rotated(turn).normalized()
		next_center = pivot + sign_to_free * HALF * next_axis
	else:
		var force := (first+second)*.5*SPEED
		velocity = velocity.move_toward(force,(360 if force.length()>0 else 650)*delta)
		angular_speed = move_toward(angular_speed,axis.cross(second-first)*SPEED/(2*HALF) * (.65 if first.is_zero_approx() or second.is_zero_approx() else 1.0),5.2*delta)
		next_axis = axis.rotated(angular_speed*delta).normalized()
		next_center += velocity*delta
	if next_center == center and next_axis == axis:
		blocked = false
		return
	if fits(next_center, next_axis):
		blocked = false
		center = next_center
		axis = next_axis

	else:
		var table_hit:=collision_table
		var impact := maxf(velocity.length(),absf(angular_speed)*HALF)
		angular_speed = 0
		var slide := Vector2(next_center.x,center.y)
		if not parked[0] and not parked[1] and slide!=center and fits(slide,axis):
			center = slide
			velocity.y = 0
		else:
			slide = Vector2(center.x,next_center.y)
			if not parked[0] and not parked[1] and slide!=center and fits(slide,axis):
				center = slide
				velocity.x = 0
			else: velocity = Vector2.ZERO
		if not blocked and impact>14:
			shock = clampf(impact/SPEED,.18,1)
			if table_hit!=null: table_hit.strike(.24+shock*.92)
			cat.startle(shock)
			sound("bump")
		blocked = true
	check_destination()
	refresh()

func check_destination() -> void:
	if level in [3,4] and not gate_clear and center.x>=445:
		if not gate_wait:
			gate_trial=true
			overlay.begin("relay")
			gate_wait=true
	elif level==5:
		var hit:=yard.obstacle(center,axis)
		if hit!="": fail_obstacle(hit)
		elif center.x>=562 and not outdoor_check:
			outdoor_check=true
			if not cat.alert:
				cat.mood = 1.2
				cat.cooldown = 0
		elif center.x>=867: complete_chapter()
	elif inside_target():
		complete_chapter()

func fail_obstacle(reason:String) -> void:
	hazard_reason=reason
	retry_needed=true
	sound("bump")
	refresh()

func attempt_jump(i:int) -> void:
	if won or falling or jump_time>=0 or bridge.support(center)<0: return
	last_press[i]=clock
	if absf(last_press[0]-last_press[1])<=.24:
		last_press=[-5.,-5.]
		jump_time=0
		sound("lift")

func move_bridge(first:Vector2,second:Vector2,dt:float) -> void:
	if falling:
		lift_height-=dt*4.8
		if lift_height< -1.45: fail_obstacle("Диван сорвался с мостков")
		return
	var support:=bridge.support(center)
	var old_z:=bridge.platforms[support].position.z if support>=0 else 0.
	bridge.update_stage(dt)
	if support>=0 and jump_time<0:
		center.y+=(bridge.platforms[support].position.z-old_z)*50
	var steer:=(first+second)*.5
	if jump_time>=0:
		jump_time+=dt
		center.x+=182*dt
		center.y+=steer.y*54*dt
		lift_height=.96*sin(PI*minf(1,jump_time/.70))
		if jump_time>=.70:
			jump_time=-1
			lift_height=0
			if bridge.support(center)<0: falling=true
			else: sound("woodstep")
	else:
		center+=steer*96*dt
		center.x=maxf(90,center.x)
		if bridge.support(center)<0: falling=true
	if not falling and jump_time<0 and center.x>=895: complete_chapter()

func complete_chapter() -> void:
	# Wait until airborne items settle so damage counts on the correct floor.
	for table in tables:
		if table.is_visible_in_tree():
			for it in table.items:
				if it.fallen and not it.settled: return
	clean_stops.append(retries==stage_retries and lost==0 and cat.meows==stage_meows)
	split_times.append(ceili(run_time - stage_started))
	if level<6:
		overlay.next_chapter=level+1
		overlay.begin("transition")
	else:
		won=true
		var seconds:=ceili(run_time)
		var points:=maxi(1,10000+250*cards.count()-350*(prior_lost+lost)-450*retries-150*cat.meows-seconds)
		var record_key:="card6_expert" if loss_limit()==1 else "card6_standard"
		menu.save_value(record_key,maxi(points,int(menu.value(record_key,0))))
		overlay.receipt = "%d очков   ·   Рекорд %d" % [points, int(menu.value(record_key, 0))]
		overlay.details = "Время %d:%02d   ·   Повторы %d   ·   Разбито %d   ·   Мяу %d" % [seconds / 60, seconds % 60, retries, prior_lost + lost, cat.meows]
		overlay.details += "   ·   Открытки %d/6" % cards.count()
		var clean_best := record_key + "_clean"
		menu.save_value(clean_best, maxi(clean_stops.count(true), int(menu.value(clean_best,0))))
		overlay.receipt += "   ·   Чистые этапы %d/6 (лучший %d)" % [clean_stops.count(true),menu.value(clean_best,0)]
		overlay.splits.clear()
		for i in split_times.size():
			overlay.splits.append("%s     %d с%s" % [STOPS[i], split_times[i], "   ·   Без происшествий" if clean_stops[i] else ""])
		overlay.begin("receipt")
		notice="Итог %d  ·  рекорд %d  ·  %d с" % [points,int(menu.value(record_key,0)),seconds]
	sound("clear")

func inside_target() -> bool:
	var side := axis.orthogonal() * 23.0
	for end in [center - axis * HALF, center + axis * HALF]:
		if not TARGET.grow(-14).has_point(end): return false
		if not TARGET.has_point(end + side) or not TARGET.has_point(end - side): return false
	return true

func near_door(i: int) -> bool:
	var end := center + axis * HALF * (2*i-1)
	return end.distance_to(Vector2(505, 324)) <= door.REACH

func holding_door() -> bool:
	return (parked[0] and near_door(0)) or (parked[1] and near_door(1))

func sofa_body(pos: Vector2, facing: Vector2) -> PackedVector2Array:
	return Shape.outline(pos, facing)

func fits(pos: Vector2, facing: Vector2) -> bool:
	collision_table=null
	var a := pos - facing * HALF
	var b := pos + facing * HALF
	var body := sofa_body(pos, facing)
	if level == 1 and door.touches(body, door.angle): return false
	for point in body:
		if not ROOM.has_point(point): return false
	for end in [a,b]:
		if not ROOM.grow(-14).has_point(end): return false
	var solids:Array = WALLS + [Rect2(570,488,118,14),Rect2(98,489,68,13),Rect2(307,150,67,9),Rect2(707,150,67,9)]
	if level in [3,4]: solids=Wings.WORK if level==3 else Wings.GLASS
	for table in tables:
		if table.is_visible_in_tree() and hits_rect(table.footprint,a,b,body):
			collision_table=table
			return false
	if level==5: solids=[]
	for wall:Rect2 in solids:
		if hits_rect(wall,a,b,body): return false
	return true


func hits_rect(wall:Rect2,a:Vector2,b:Vector2,body:PackedVector2Array) -> bool:
	if wall.grow(14).has_point(a) or wall.grow(14).has_point(b): return true
	var corners:=PackedVector2Array([wall.position,Vector2(wall.end.x,wall.position.y),wall.end,Vector2(wall.position.x,wall.end.y)])
	return not Geometry2D.intersect_polygons(body,corners).is_empty()

func place_table(parent:Node3D,rect:Rect2,chapter:int,height:=0.0) -> void:
	var table:=FragileTable.new()
	parent.add_child(table)
	table.setup(rect,chapter,height)
	tables.append(table)
	table.rattled.connect(func():
		sound("clink")
		notice="Зазвенела посуда. Следующий удар может её сбросить."
		notice_time=2)
	table.landed.connect(func():
		if won or retry_needed: return
		lost+=1
		sound("tumble")
		cat.startle(.95)
		notice="Предмет упал! Успокойте кота и обходите стол шире."
		notice_time=2.5
		if lost>=loss_limit():
			retry_needed=true
			overlay.begin("")
		refresh())

func loss_limit() -> int:
	return 1 if int(menu.value("contract",1))==0 else 3

func restart_room() -> void:
	retries+=1
	prior_lost += lost
	var noise: int = cat.meows
	var saves: int = cat.saves
	reset_level()
	cat.meows = noise
	cat.saves = saves
	refresh()


func _ready() -> void:
	for bus in ["Music","Effects"]:
		if AudioServer.get_bus_index(bus)<0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count-1,bus)
	add_child(original)
	Art.room(original, ROOM, WALLS, TARGET)
	original.add_child(door)
	Interior.corridor(original)
	# Environment and lighting serve both chapters.
	for child in original.get_children():
		if child is WorldEnvironment or child is DirectionalLight3D: child.reparent(self)
	add_child(attic)
	Interior.loft(attic)
	attic.hide()
	for chapter in [3,4]:
		var wing:=Node3D.new()
		add_child(wing)
		Wings.build(wing,chapter)
		wing.hide()
		wings.append(wing)
	for section in [yard,bridge]:
		add_child(section)
		section.build(section==bridge)
		section.hide()
	place_table(original,Rect2(320,163,95,59),1)
	place_table(original,Rect2(580,389,94,60),1)
	place_table(attic,Rect2(665,369,82,31),2,3.04)
	place_table(wings[0],Rect2(437,423,93,61),3)
	place_table(wings[0],Rect2(720,154,102,45),3)
	place_table(wings[1],Rect2(427,165,112,57),4)
	place_table(wings[1],Rect2(695,444,104,54),4)
	for fx in ["clink","tumble","step","woodstep","bump","clear","lift","latch","scare"]:
		var player := AudioStreamPlayer.new()
		player.bus = "Effects"
		player.max_polyphony = 3
		player.stream = load("res://audio/%s.wav" % fx)
		player.volume_db = -7 if fx=="scare" else -9
		add_child(player)
		effects[fx]=player
	add_child(sofa)
	Art.furniture(sofa)
	for part in sofa.get_children():
		if part.is_in_group("cushion"): cushions.append(part)
	sofa.add_child(cat)
	var layer := CanvasLayer.new()
	add_child(layer)
	var layout := VBoxContainer.new()
	layer.add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layout.add_theme_constant_override("separation", 0)
	var row := HBoxContainer.new()
	layout.add_child(row)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 3)
	for i in 2:
		var mover := Node3D.new()
		add_child(mover)
		Art.mover(mover, i)
		# Local hands stay with the carrier when the camera looks aside.
		for side in [-1, 1]:
			var cuff := Art.oval(mover, Vector3(side*.29,1.17,-.32),Vector3(.18,.20,.34),"#147e70" if i==0 else "#e16738")
			var glove := Art.oval(mover, Vector3(side*.29,1.12,-.48),Vector3(.17,.18,.22),"#eabd60")
			cuff.layers = 1 << (3+i)
			glove.layers = 1 << (3+i)
			cuff.add_to_group("hand")
			glove.add_to_group("hand")
		for part: MeshInstance3D in mover.get_children():
			poses[i].append([part,part.position,part.rotation,part.scale])
		movers.append(mover)
		var column := VBoxContainer.new()
		row.add_child(column)
		column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		column.add_theme_constant_override("separation", 0)
		var title := Label.new()
		column.add_child(title)
		panels.append(title)
		title.add_theme_color_override("font_color", Color("#85ebce") if i==0 else Color("#ffbd88"))
		var frame := SubViewportContainer.new()
		column.add_child(frame)
		frame.stretch = true
		frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var view := SubViewport.new()
		frame.add_child(view)
		view.world_3d = get_world_3d()
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		var cam := Camera3D.new()
		view.add_child(cam)
		cam.current = true
		cam.fov = 78
		cam.near = 0.06
		cam.set_cull_mask_value(2+i,false)
		cam.set_cull_mask_value(5-i,false)
		cameras.append(cam)
		var tip := Label.new()
		column.add_child(tip)
		tips.append(tip)
		tip.text = "  WASD · Q/E обзор · Пробел край" if i==0 else "  Стрелки · J/L обзор · Enter край"
	layout.add_child(status)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(message)
	message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.begin("")
	cards.prepare()
	add_child(menu)
	refresh()

func refresh() -> void:
	if cameras.size() != 2: return
	sofa.position = Vector3(center.x/50, 0.62, center.y/50)
	var gait: float = (sin(phase[0])*strides[0]+sin(phase[1])*strides[1])*.5
	sofa.rotation = Vector3(0,atan2(axis.x,axis.y),0)
	sofa.position.y += lift_height
	sofa.position.y += .012*gait-.133*(crouch[0]+crouch[1])
	sofa.rotate_object_local(Vector3.RIGHT,.095*(crouch[1]-crouch[0]))
	sofa.rotate_object_local(Vector3.BACK,.02*gait+.045*shock*sin(clock*38))
	for j in cushions.size():
		cushions[j].position.y = .2 + .05*shock*sin(clock*30+j) + .009*gait
	if level==2:
		var low := Attic.height((center.x-HALF)/50)
		var high := Attic.height((center.x+HALF)/50)
		sofa.position.y += (low+high)*.5
		sofa.rotate_object_local(Vector3.RIGHT,-atan2(high-low,2*HALF/50))
	for i in 2:
		var end := center + axis * HALF * (2*i-1)
		var m := movers[i]
		m.position = Vector3(end.x/50, 0, end.y/50)
		if level==2: m.position.y = Attic.tread_height(end.x/50)
		m.position.y+=lift_height
		m.look_at(Vector3(center.x/50,m.position.y,center.y/50))
		animate_mover(i)
		var cam := cameras[i]
		cam.global_transform = m.global_transform
		cam.position.y = m.position.y+1.67-.21*crouch[i]
		cam.position.y += .015*float(strides[i])*sin(float(phase[i])*2)
		if level>=5:
			cam.look_at(cam.global_position+Vector3(1,-.20,(1 if i==0 else -1)*.52))
		cam.rotate_y(glance[i])
		cam.rotate_object_local(Vector3.RIGHT,-0.18)
		panels[i].text = ("%d/6   " % level) + ("  01   БАТОН" if i==0 else "  02   КЕКС") + ("   •   край стоит" if parked[i] or (rear_down and i==0) else "   •   несёт")
		if can_pose(): panels[i].text += cards.clue(i)
	status.text = cat.caption(won)
	status.modulate = Color("#ffbd88") if cat.alert else Color("#85ebce")
	message.text = "Диван на месте!   R — сыграть ещё раз" if won else "Занесите диван на зелёный ковёр в квартире 7.     R — заново   ·   Esc — настройки"

	if level == 1 and not won:
		if holding_door():
			message.text = "Держишь дверь! Разверните диван носом в проём, поднимите край и проходите."
		elif (near_door(0) or near_door(1)) and door.angle < door.OPEN * .9:
			message.text = "Поставь ближний край у двери: Батон — Пробел, Кекс — Enter."
		elif center.x < 420:
			message.text = "Квартира 7. Один ставит край, второй идёт вбок и разворачивает диван."

	if level==2:
		if won:
			message.text="Доставка завершена!   R — повторить чердак"
		elif at_hatch() and not resumed:
			if not rear_down: message.text="Батон сзади: Shift — плавно опустить свой край"
			elif crouch[0]<.98: message.text="Опускаем диван…"
			elif not attic.opened: message.text="Батон: E — потянуть за шнур люка"
			elif attic.hatch_angle<1.49: message.text="Люк открывается…"
			else: message.text="Батон: Shift — поднять край. Теперь можно войти."
		else:
			message.text="Вверх по лестнице: Батон — W, Кекс — ↓ спиной вперёд.   R — заново   ·   Esc — настройки"

	if level in [3,4]:
		message.text = ("Швейный цех" if level==3 else "Зимний сад")+"   ·   Обойдите столы и донесите диван на ковёр"
		if won: message.text="Диван у окна. Кот дома!   R — новая доставка"

	if level==5:
		message.text="Двор · Перейдите две дороги и дойдите до дальнего тротуара."
	if level==6:
		message.text="На жёлтом краю: пробел + Enter вместе. В полёте направляйте диван вбок."
		var pad:=bridge.support(center)
		if pad>=0 and pad<3 and jump_time<0:
			var distance:float=bridge.SPANS[pad][1]-center.x/50
			var target_z:float=bridge.platforms[pad+1].position.z
			if distance<.42: message.text="Кромка! Пробел + Enter вместе. Следующая площадка "+("по центру" if absf(target_z-center.y/50)<.42 else ("правее по двору" if target_z>center.y/50 else "левее по двору"))
		if clock-maxf(last_press[0],last_press[1])<=.24: message.text="Сейчас! Второй грузчик тоже нажимает прыжок."
	if won:
		message.text="Доставка завершена! R — начать новый маршрут."
		status.text=notice
	elif retry_needed:
		status.text="Заказ повреждён. Нажмите R, чтобы повторить этаж."
		if hazard_reason!="": status.text=hazard_reason+" · R — повторить этап"
		message.text="Текущий этаж придётся пройти заново. Время доставки продолжается."
	else:
		status.text+="   ·   Упало %d/%d" % [lost,loss_limit()]
		if notice_time>0: message.text=notice
		elif can_pose(): message.text="Открытка «%s» · Назовите друг другу кнопки и нажмите в один счёт" % cards.TITLES[level-1]
		elif level==2 and not at_hatch() and not resumed: message.text="Батон — W, Кекс — ↓. Перед люком один отпускает движение, чтобы замедлиться."

func at_hatch() -> bool:
	return absf(center.x-Attic.STOP)<.1

func sound(fx:String) -> void:
	if fx=="step":
		var bank := int(menu.value("steps",0))
		if bank==2 or (bank==0 and level==2): fx="woodstep"
	if effects.has(fx):
		effects[fx].pitch_scale = randf_range(.92,1.07) if fx in ["step","woodstep","bump","lift"] else 1.0
		effects[fx].play()

func reset_level() -> void:
	cards.stamps = [-10.0,-10.0]
	door.reset()
	jump_time=-1
	falling=false
	lift_height=0
	last_press=[-5.,-5.]
	hazard_reason=""
	outdoor_check=false
	for section in [yard,bridge]:
		section.elapsed=0
		section.update_stage(0)
	lost=0
	retry_needed=false
	notice_time=0
	for table in tables:
		if table.is_visible_in_tree(): table.reset_items()
	velocity = Vector2.ZERO
	angular_speed = 0
	center = START
	axis = Vector2.DOWN if level in [1,5,6] else Vector2.RIGHT
	gate_clear=false
	gate_wait=false
	gate_trial=false
	parked = [false,false]
	glance = [0.0,0.0]
	crouch = [0.0,0.0]
	strides = [0.0,0.0]
	gesture = [0.0,0.0]
	blocked = false
	shock = 0
	won = false
	rear_down = false
	resumed = false
	attic.opened = false
	attic.hatch_angle = 0
	footsteps = 0
	cat.reset()
	refresh()

func finish_check(success: bool) -> void:
	check_success=success
	if overlay.verdict=="": overlay.verdict="Успели!" if success else "Время вышло"
	overlay.mode="result"
	overlay.elapsed=0
	overlay.queue_redraw()

func apply_check_result(success:bool) -> void:
	cat.settle()
	if gate_trial:
		gate_clear=success
		gate_trial=false
	if success:
		cat.saves += 1
		sound("clear")
		overlay.begin("")
	else:
		cat.meows += 1
		cat.hop = 1
		sound("scare")
		overlay.begin("scare")
	refresh()

func update_encounter(delta: float) -> void:
	overlay.elapsed += delta
	overlay.queue_redraw()
	match overlay.mode:
		"wheel":
			if overlay.elapsed>=overlay.SPIN_TIME: overlay.begin("check")
		"check","relay":
			if overlay.elapsed>=overlay.limit(): finish_check(false)
		"result":
			if overlay.elapsed>=.62: apply_check_result(check_success)
		"scare":
			if overlay.elapsed>=.9: overlay.begin("")
		"transition":
			if overlay.elapsed>=1.15 and level!=overlay.next_chapter:
				enter_level(overlay.next_chapter)
			if overlay.elapsed>=2.4: overlay.begin("")

func enter_level(chapter:int) -> void:
	if chapter==1:
		cards.collected = 0
		awakenings = 0
		overlay.wakes = 0
		split_times.clear()
		clean_stops.clear()
		prior_lost=0
		run_time=0
		retries=0
	else:
		prior_lost+=lost
	cards.prepare()
	stage_retries = retries
	stage_meows = 0 if chapter==1 else cat.meows
	stage_started = run_time
	level=chapter
	original.visible=level==1
	attic.visible=level==2
	yard.visible=level==5
	bridge.visible=level==6
	for i in wings.size(): wings[i].visible=level==i+3
	tips[0].text="  WASD · Q/E обзор · Shift край · E люк" if level==2 else "  WASD · Q/E обзор · Пробел край"
	tips[1].text="  Стрелки · J/L обзор · ↓ вверх по лестнице" if level==2 else "  Стрелки · J/L обзор · Enter край"
	if level==6:
		tips[0].text="  WASD · Пробел — прыжок Батона"
		tips[1].text="  Стрелки · Enter — прыжок Кекса"
	var saved:int=cat.saves
	var noise:int=cat.meows
	reset_level()
	if level>1:
		cat.saves=saved
		cat.meows=noise
	refresh()

func animate_mover(i: int) -> void:
	var wave := sin(float(phase[i]))
	var strength := float(strides[i])
	var dip := float(crouch[i])
	var blink := clampf(absf(fmod(clock+i*.81,3.6)-.15)*11,.08,1)
	var flinch := shock*sin(clock*32)
	for pose: Array in poses[i]:
		var part: MeshInstance3D = pose[0]
		var p: Vector3 = pose[1]
		var r: Vector3 = pose[2]
		var scale_base: Vector3 = pose[3]
		var step := wave*strength*signf(p.x)
		if part.is_in_group("leg") or part.is_in_group("shoe"):
			p.z += step*.13
			p.y += maxf(0,step)*.07
			r.x -= step*.28
			if part.is_in_group("leg"): p.y -= dip*.055
			p.z += dip*.09
			if part.is_in_group("shoe"):
				r.x += maxf(0,step)*.19
				p.y = maxf(p.y, scale_base.y*.5 + absf(sin(r.x))*scale_base.z*.5)
		else:
			p.y += absf(wave)*strength*.034 - dip*.21 + sin(clock*2+i)*.009
			if part.is_in_group("hand"):
				p.y -= dip*.11
				p.y += float(gesture[i])*.26
				p.z += .038*flinch
			var lean := clampf(angular_speed,-1,1)*.045
			p.x += lean*p.y + wave*strength*.014
			p.z -= dip*.07 + velocity.length()/SPEED*.028
			if p.y > 1.28:
				p.x += .025*flinch
			if part.is_in_group("eye"):
				scale_base.y *= blink*(1+.4*shock)
		part.position = p
		part.rotation = r
		part.scale = scale_base
