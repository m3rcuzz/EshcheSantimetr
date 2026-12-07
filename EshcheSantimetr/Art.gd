extends RefCounted

static var paints := {}

static func part(parent: Node3D, mesh: Mesh, pos: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	if not paints.has(color):
		var paint := StandardMaterial3D.new()
		paint.albedo_color = Color(color)
		var surface := ""
		if color in ["#99684c","#b4987c","#685047","#73645a","#e3b886","#af8461"]: surface="timber"
		elif color in ["#b86747","#d38753","#378875","#824734"]: surface="linen"
		elif color in ["#e7d0af","#688681","#a18369","#b69b7a"]: surface="plaster"
		if surface!="":
			paint.albedo_texture = load("res://materials/%s.png" % surface)
			paint.normal_enabled = true
			paint.normal_texture=load("res://materials/%s_normal.png" % surface)
			paint.normal_scale=.46
			paint.uv1_triplanar = true
			paint.uv1_world_triplanar = false
			paint.uv1_scale = Vector3.ONE*(2.4 if surface=="linen" else .65)
			paint.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			paint.roughness = .84
		if color in ["#508b95","#779fbb","#668c72","#cc8759"]:
			paint.roughness=.27
		paints[color] = paint
	var obj := MeshInstance3D.new()
	obj.mesh = mesh
	obj.material_override = paints[color]
	obj.position = pos
	obj.scale = size
	parent.add_child(obj)
	return obj

static func box(parent: Node3D, pos: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	return part(parent, BoxMesh.new(), pos, size, color)

static func oval(parent: Node3D, pos: Vector3, size: Vector3, color: String) -> MeshInstance3D:
	var sphere := SphereMesh.new()
	sphere.radial_segments = 18
	sphere.rings = 10
	return part(parent, sphere, pos, size, color)

static func mover(root: Node3D, id: int) -> void:
	var jacket := "#147e70" if id==0 else "#e16738"
	var skin := "#f2b68b" if id==0 else "#c78563"
	var hat := "#edb53a" if id==0 else "#773b62"
	oval(root,Vector3(0,1.10,0),Vector3(.67,.82,.43),jacket)
	box(root,Vector3(0,1.02,-.03),Vector3(.58,.09,.42),"#ffe19c")
	for hand in [-1,1]:
		oval(root,Vector3(hand*.16,.47,0),Vector3(.22,.77,.26),"#32444c").add_to_group("leg")
		oval(root,Vector3(hand*.16,.12,-.07),Vector3(.27,.20,.42),"#483630").add_to_group("shoe")
		var sleeve := oval(root,Vector3(hand*.29,1.04,-.15),Vector3(.24,.48,.25),jacket)
		sleeve.rotation.x = .65
		sleeve.add_to_group("hand")
		oval(root,Vector3(hand*.30,.89,-.32),Vector3(.20,.23,.22),"#f2bc58").add_to_group("hand")
	oval(root,Vector3(0,1.61,0),Vector3(.59,.58,.48),skin)
	for side in [-1,1]:
		oval(root,Vector3(side*.29,1.60,0),Vector3(.13,.19,.13),skin).add_to_group("ear")
		var y := 1.69 + (.045 if side==1 and id==1 else 0.0)
		oval(root,Vector3(side*.133,y,-.202),Vector3(.205,.22,.14),"#fff5db").add_to_group("eye")
		oval(root,Vector3(side*.133+.036*side*(1 if id else -1),y,-.267),Vector3(.076,.092,.038),"#30262e").add_to_group("eye")
		var brow := box(root,Vector3(side*.138,y+.127,-.209),Vector3(.18,.035,.043),"#45302c")
		brow.rotation.z = .22*side if id==0 else .24
	oval(root,Vector3(0,1.60,-.265),Vector3(.17,.14,.18),"#e59576")
	if id==0:
		for side in [-1,1]:
			var moustache := oval(root,Vector3(side*.084,1.53,-.221),Vector3(.21,.075,.086),"#56352c")
			moustache.rotation.z = side*.22
		oval(root,Vector3(0,1.86,0),Vector3(.66,.24,.54),hat)
		box(root,Vector3(0,1.84,-.20),Vector3(.55,.055,.32),hat)
	else:
		oval(root,Vector3(0,1.49,-.21),Vector3(.21,.123,.06),"#5a3337")
		box(root,Vector3(.035,1.52,-.244),Vector3(.063,.057,.025),"#ffedd0")
		oval(root,Vector3(0,1.91,.015),Vector3(.64,.39,.52),hat)
		oval(root,Vector3(.065,2.13,.02),Vector3(.16,.16,.16),"#ffbc70")
	# Bib, shoulder straps, pocket stitching and brass fasteners.
	box(root,Vector3(0,1.08,-.214),Vector3(.35,.29,.043),"#354d58")
	box(root,Vector3(0,1.09,-.245),Vector3(.20,.12,.027),"#577080")
	for side in [-1,1]:
		var strap:=box(root,Vector3(side*.175,1.27,-.177),Vector3(.066,.26,.055),"#354d58")
		strap.rotation.z=side*.24
		oval(root,Vector3(side*.15,1.19,-.227),Vector3(.043,.043,.016),"#e4ae55")
		var sole:=oval(root,Vector3(side*.16,.064,-.096),Vector3(.29,.078,.44),"#302d32")
		sole.add_to_group("shoe")
		for k in 2:
			var lace:=box(root,Vector3(side*.16,.19,-.14-k*.05),Vector3(.13,.022,.022),"#d2b09a")
			lace.add_to_group("shoe")
	for child: MeshInstance3D in root.get_children(): child.layers = 1 << (id+1)

static func furniture(root: Node3D) -> void:
	box(root,Vector3.ZERO,Vector3(.86,.28,2.83),"#824734")
	for i in 3:
		var pad := box(root,Vector3(.04,.20,(i-1)*.87),Vector3(.73,.17,.83),"#d38753")
		pad.add_to_group("cushion")
		for side in [-1,1]:
			oval(pad, Vector3(side*.477,.48,0),Vector3(.025,.13,.93),"#f2bd84")
		box(root,Vector3(-.35,.40,(i-1)*.87),Vector3(.18,.52,.83),"#b86747")
	for j in 3:
		for k in [-1,1]:
			oval(root,Vector3(-.246,.43,(j-1)*.87+k*.21),Vector3(.028,.05,.05),"#824734")
	for side in [-1,1]:
		oval(root,Vector3(0,.407,side*1.36),Vector3(.90,.16,.24),"#d38753")
		box(root,Vector3(0,.22,side*1.36),Vector3(.90,.36,.16),"#b86747")
		for leg in [-1,1]:
			box(root,Vector3(leg*.30,-.23,side*1.24),Vector3(.11,.21,.11),"#553e39")

static func wall(root: Node3D, rect: Rect2) -> void:
	var p := rect.get_center()/50
	var d := rect.size/50
	box(root,Vector3(p.x,2.28,p.y),Vector3(d.x,2.04,d.y),"#e7d0af")
	box(root,Vector3(p.x,.63,p.y),Vector3(d.x+.012,1.26,d.y+.012),"#688681")
	box(root,Vector3(p.x,1.26,p.y),Vector3(d.x+.021,.07,d.y+.021),"#d5ad74")

static func signboard(root: Node3D, words: String, pos: Vector3, turn: float) -> void:
	var sign_node := Node3D.new()
	root.add_child(sign_node)
	sign_node.position = pos
	sign_node.rotation.y = turn
	box(sign_node,Vector3.ZERO,Vector3(1.56,.46,.05),"#244845")
	var label := Label3D.new()
	label.text = words
	label.font_size = 56
	label.pixel_size = .0028
	sign_node.add_child(label)
	label.position.z = .031

static func room(root: Node3D, bounds: Rect2, barriers: Array, rug: Rect2) -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#30353a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff0de")
	env.ambient_light_energy = .54
	var world := WorldEnvironment.new()
	world.environment = env
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	root.add_child(sun)
	sun.rotation_degrees = Vector3(-64,-32,0)
	sun.light_energy = .33
	var mid := bounds.get_center()/50
	box(root,Vector3(mid.x,-.06,mid.y),Vector3(bounds.size.x/50,.12,bounds.size.y/50),"#b4987c")
	for r: Rect2 in barriers: wall(root,r)
	wall(root,Rect2(40,140,880,10))
	wall(root,Rect2(40,502,880,10))
	wall(root,Rect2(30,150,10,352))
	wall(root,Rect2(920,150,10,352))
	box(root,Vector3(mid.x,3.36,mid.y),Vector3(17.8,.12,7.2),"#f0dfc5")
	var c := rug.get_center()/50
	box(root,Vector3(c.x,.016,c.y),Vector3(4.8,.024,4.8),"#378875")
	for side in [-1,1]:
		box(root,Vector3(c.x+side*2.27,.032,c.y),Vector3(.05,.008,4.49),"#f2d699")
		box(root,Vector3(c.x,.032,c.y+side*2.27),Vector3(4.56,.008,.05),"#f2d699")
	signboard(root,"КВ. 7   →",Vector3(4.4,1.9,3.04),0)
	signboard(root,"←   КВ. 7",Vector3(4.4,1.9,9.99),PI)
	signboard(root,"07",Vector3(9.65,2.05,5.0),-PI/2)
	signboard(root,"КВАРТИРА 7",Vector3(18.35,2.0,6.45),-PI/2)
