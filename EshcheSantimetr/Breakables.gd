extends Node3D
const A := preload("res://Art.gd")
var footprint:Rect2
var top := .93
var ground := 0.0
var items:Array[Dictionary]=[]
var age:=0.0
var shelf_side:=1.0
signal landed
signal rattled

func cylinder(parent:Node3D,p:Vector3,bottom:float,upper:float,h:float,color:String) -> void:
	var m:=CylinderMesh.new()
	m.radial_segments=16
	m.rings=1
	m.bottom_radius=bottom
	m.top_radius=upper
	m.height=h
	A.part(parent,m,p,Vector3.ONE,color)

func setup(rect:Rect2,chapter:int,floor_height:=0.0) -> void:
	footprint=rect
	ground=floor_height
	var mid:=rect.get_center()/50
	position=Vector3(mid.x,ground,mid.y)
	shelf_side=1 if mid.y<6.5 else -1
	var span:=rect.size/50
	A.box(self,Vector3(0,top-.06,0),Vector3(span.x,.12,span.y),"#99684c")
	A.box(self,Vector3(0,.78,0),Vector3(span.x-.08,.16,span.y-.1),"#685047")
	for x in [-1,1]:
		for z in [-1,1]:
			A.box(self,Vector3(x*(span.x*.5-.09),.40,z*(span.y*.5-.09)),Vector3(.10,.80,.10),"#685047")
	for i in 3:
		var obj:=Node3D.new()
		add_child(obj)
		var origin:=Vector3((i-1)*span.x*.28,top,shelf_side*(span.y*.5-.18))
		obj.position=origin
		if i==0 or (chapter==4 and i==2):
			var hue: String=["#508b95","#cc8759","#668c72","#779fbb"][chapter-1]
			cylinder(obj,Vector3(0,.11,0),.085,.16,.22,hue)
			cylinder(obj,Vector3(0,.27,0),.16,.068,.10,hue)
			cylinder(obj,Vector3(0,.345,0),.068,.081,.05,"#e4be82")
			for j in 3:
				var a:=j*TAU/3
				var stem:=A.box(obj,Vector3(sin(a)*.042,.47,cos(a)*.042),Vector3(.014,.28,.014),"#60794e")
				stem.rotation.z=-sin(a)*.28
				stem.rotation.x=cos(a)*.28
				var bud:=Vector3(sin(a)*.084,.59+j*.026,cos(a)*.084)
				for k in 5:
					var b:=k*TAU/5
					A.oval(obj,bud+Vector3(sin(b)*.033,0,cos(b)*.033),Vector3(.057,.04,.06),"#e5a2a1" if j%2 else "#edd39a")
				A.oval(obj,bud+Vector3.UP*.018,Vector3(.044,.03,.044),"#ba8138")
		elif i==1:
			cylinder(obj,Vector3(0,.09,0),.09,.125,.18,"#508b95")
			cylinder(obj,Vector3(0,.181,0),.103,.103,.004,"#604438")
			var handle:=TorusMesh.new()
			handle.inner_radius=.043
			handle.outer_radius=.068
			var ring:=A.part(obj,handle,Vector3(.13,.10,0),Vector3.ONE,"#508b95")
			ring.rotation.x=PI/2
		else:
			cylinder(obj,Vector3(0,.13,0),.12,.12,.26,"#779fbb")
			cylinder(obj,Vector3(0,.28,0),.125,.125,.04,"#b88f65")
			A.box(obj,Vector3(0,.13,shelf_side*.116),Vector3(.13,.082,.016),"#eed8ae")
		items.append({"node":obj,"origin":origin,"strain":0.0,"wobble":0.0,"fallen":false,"settled":false,"vz":0.0,"vy":0.0,"threshold":1.04+i*.48})

func reset_items() -> void:
	for it in items:
		it.strain=0.0
		it.wobble=0.0
		it.fallen=false
		it.settled=false
		it.node.position=it.origin
		it.node.rotation=Vector3.ZERO

func strike(force:float) -> void:
	var moved:=false
	for it in items:
		if it.fallen: continue
		moved=true
		it.strain+=clampf(force,.25,1.16)
		it.wobble=minf(1,it.wobble+force)
		if it.strain>=it.threshold:
			it.fallen=true
			it.vy=.65
			it.vz=shelf_side*(1.05+.46*force)
			it.node.position.z=shelf_side*(footprint.size.y/100+.06)
	if moved: rattled.emit()

func _physics_process(dt:float) -> void:
	if not is_visible_in_tree(): return
	age+=dt
	for it in items:
		var node:Node3D=it.node
		if it.settled: continue
		if it.fallen:
			it.vy-=9.8*dt
			node.position.y+=it.vy*dt
			node.position.z+=it.vz*dt
			node.rotation.x+=shelf_side*3.5*dt
			if node.position.y<=.11:
				node.position.y=.11
				node.rotation.x=shelf_side*PI*.5
				it.settled=true
				landed.emit()
		else:
			it.wobble=move_toward(it.wobble,0,dt*.79)
			node.rotation.x=sin(age*19)*it.wobble*.29
			node.position.z=it.origin.z+shelf_side*.13*minf(1,it.strain/it.threshold)
