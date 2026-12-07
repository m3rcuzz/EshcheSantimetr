extends RefCounted
const A = preload("res://Art.gd")

static func lamp(root: Node3D, p: Vector3, hue: Color, reach: float) -> void:
	A.box(root,p+Vector3.UP*.10,Vector3(.72,.09,.46),"#524a43")
	var bulb := A.box(root,p,Vector3(.59,.14,.35),"#fff0b7")
	var mat := StandardMaterial3D.new()
	mat.emission_enabled = true
	mat.emission = hue
	mat.emission_energy_multiplier = 1.35
	bulb.material_override = mat
	var light := OmniLight3D.new()
	root.add_child(light)
	light.position = p-Vector3.UP*.22
	light.light_color = hue
	light.omni_range = reach
	light.light_energy = 1.5
	light.shadow_enabled = true
	light.add_to_group("fixture")

static func corridor(root: Node3D) -> void:
	for x in [3.2,8.0,13.7,17.0]:
		lamp(root,Vector3(x,3.15,6.45),Color("#ffd5a0"),6.3)
	# Flush doors, glazed transom, frames and metal handles.
	for x in [6.8,14.8]:
		A.box(root,Vector3(x,1.13,3.025),Vector3(1.30,2.26,.05),"#534a41")
		A.box(root,Vector3(x,1.10,3.06),Vector3(1.15,2.16,.04),"#99684c")
		A.box(root,Vector3(x,1.65,3.093),Vector3(.79,.56,.025),"#80a4a6")
		A.box(root,Vector3(x+.39,1.00,3.13),Vector3(.17,.046,.10),"#dfb16e")
	for x in [2.2,2.62,3.04]:
		for h in [1.35,1.67]:
			A.box(root,Vector3(x,h,9.96),Vector3(.40,.30,.12),"#536369")
			A.box(root,Vector3(x,h+.055,9.885),Vector3(.25,.025,.025),"#242a31")
	for j in 12:
		A.box(root,Vector3(12+j*.11,.47,9.90),Vector3(.075,.74,.24),"#d6c6ae")
	A.box(root,Vector3(12.6,.5,9.94),Vector3(2.15,.072,.09),"#8f7666")

	# Wall clock with a bezel, dial, ticks and two hands.
	var dial:=Vector3(8.4,2.34,3.10)
	A.oval(root,dial,Vector3(.63,.63,.09),"#524a43")
	A.oval(root,dial+Vector3.BACK*.045,Vector3(.54,.54,.044),"#f5dfaf")
	for j in 12:
		var a:=TAU*j/12
		var tick:=A.box(root,dial+Vector3(.22*sin(a),.22*cos(a),.08),Vector3(.017,.049,.013),"#494345")
		tick.rotation.z=-a
	A.box(root,dial+Vector3(.051,.0,.096),Vector3(.12,.018,.015),"#494345")
	A.box(root,dial+Vector3(0,.086,.099),Vector3(.018,.18,.015),"#494345")

static func loft(root: Node3D) -> void:
	for z in [4.29,8.71]:
		A.box(root,Vector3(6.56,3.02,z),Vector3(12.18,6.14,.15),"#a18369")
		for x in [1,4,7,10,13,16,19]:
			A.box(root,Vector3(x,3.1,z+(0.12 if z<6 else -.12)),Vector3(.15,6.2,.18),"#685047")
	for side in [-1,1]:
		var roof := A.box(root,Vector3(10.25,6.93,6.5+side*1.18),Vector3(20,.17,2.68),"#73645a")
		roof.rotation.x = side*.38
	for x in [3.4,8.7,16.7]:
		var h := 3.6 if x<5 else (5.35 if x<12 else 6.36)
		A.box(root,Vector3(x,h+.48,6.5),Vector3(.034,.90,.034),"#524a43")
		lamp(root,Vector3(x,h,6.5),Color("#ffbc79"),7)
	# Workshop storage tucked alongside the landing.
	for x in [16.6,18.55]:
		for y in [3.23,3.91,4.66]:
			A.box(root,Vector3(x,y,8.11),Vector3(1.64,.08,.51),"#99684c")
		for dx in [-.78,.78]:
			A.box(root,Vector3(x+dx,4.03,8.11),Vector3(.07,1.97,.53),"#495155")
		for j in 3:
			A.box(root,Vector3(x-.48+j*.45,4.13,8.12),Vector3(.39,.36,.39),"#af8461")
			A.box(root,Vector3(x-.48+j*.45,4.13,7.916),Vector3(.20,.09,.012),"#e6d5b0")
	for x in [16.7,17.8]:
		A.box(root,Vector3(x,4.1,4.63),Vector3(.09,2.02,.09),"#685047")
	for j in 7:
		A.box(root,Vector3(17.25,3.28+j*.27,4.64),Vector3(1.12,.07,.10),"#99684c")

	# Stored film reels and an old projector on the top shelf.
	A.box(root,Vector3(16.65,4.89,8.09),Vector3(.64,.39,.38),"#445354")
	for x in [16.44,16.83]:
		A.oval(root,Vector3(x,5.16,8.08),Vector3(.38,.38,.09),"#ab9b82")
		A.oval(root,Vector3(x,5.16,8.016),Vector3(.09,.09,.03),"#423c36")
	A.oval(root,Vector3(16.38,4.9,7.87),Vector3(.18,.18,.19),"#768d91")
