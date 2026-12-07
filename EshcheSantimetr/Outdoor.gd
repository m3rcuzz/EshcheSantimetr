extends Node3D
const A=preload("res://Art.gd")
const SPANS=[[.8,6.6],[7.8,10.8],[12.15,15.2],[16.6,19.7]]
var roof:=false
var actors:Array[Node3D]=[]
var platforms:Array[Node3D]=[]
var elapsed:=0.0

func build(is_roof:bool) -> void:
	roof=is_roof
	var wall_color:="#778c92" if roof else "#b69982"
	for i in 6:
		for side in [-1,1]:
			var z:float=6.5+side*(8.5 if roof else 12.)
			var x:=i*4.
			var height:=6.+(i%3)*.8
			A.box(self,Vector3(x,height*.5-3,z),Vector3(3.9,height,2.),wall_color)
			for j in 3:
				for k in 2:
					A.box(self,Vector3(x+(k-.5)*1.5,j*1.5-1,z-side*1.02),Vector3(.78,.93,.08),"#a8c6ca" if (i+j+k)%3 else "#e3bd79")
	if roof:
		for i in SPANS.size():
			var platform:=Node3D.new()
			add_child(platform)
			platforms.append(platform)
			var start:float=SPANS[i][0]
			var end:float=SPANS[i][1]
			platform.position=Vector3((start+end)*.5,0,6.5)
			A.box(platform,Vector3.DOWN*.17,Vector3(end-start,.34,6.12),"#536369")
			for sign_x in [-1,1]:
				A.box(platform,Vector3(sign_x*((end-start)*.5-.12),.011,0),Vector3(.17,.022,6.10),"#edb53a")
			for side in [-1,1]:
				A.box(platform,Vector3(0,-1.5,side*2.15),Vector3(.19,2.7,.18),"#685047")
		A.box(self,Vector3(10,-4,6.5),Vector3(22,.24,20),"#495155")
	else:
		A.box(self,Vector3(10,-.15,6.5),Vector3(20,.30,22),"#788382")
		for x in [8.0,13.6]:
			A.box(self,Vector3(x,.009,6.5),Vector3(2.8,.016,22),"#404950")
			for i in 8:
				A.box(self,Vector3(x,.03,4.3+.6*i),Vector3(2.56,.022,.25),"#ddd4ad")
		for i in 4:
			var actor:=Node3D.new()
			add_child(actor)
			actors.append(actor)
			if i<2:
				A.box(actor,Vector3(0,.53,0),Vector3(1.45,.58,2.85),"#a85245" if i==0 else "#487a84")
				A.box(actor,Vector3(0,1.00,.05),Vector3(1.23,.48,1.45),"#83a7af")
				A.box(actor,Vector3(0,1.27,.05),Vector3(1.28,.08,1.55),"#536369")
				for side in [-1,1]:
					A.box(actor,Vector3(side*.47,.62,1.44),Vector3(.26,.16,.05),"#ffdf98")
					for end in [-1,1]:
						A.oval(actor,Vector3(side*.69,.27,end*.91),Vector3(.27,.56,.56),"#302d32")
			else:
				A.mover(actor,i-2)
				for mesh in actor.get_children(): mesh.layers=1
				actor.rotation.y=PI if i==2 else 0.
	update_stage(0)

func update_stage(dt:float) -> void:
	elapsed+=dt
	if roof:
		for i in [1,2]:
			platforms[i].position.z=6.5+1.28*sin(elapsed*(1.22 if i==1 else 1.55)+i)
	else:
		for i in actors.size():
			var u:=fposmod(elapsed*[.145,.135,.085,.10][i]+i*.29,1.)
			var z:=lerpf(-4,17,u if i%2==0 else 1.-u)
			var actor:=actors[i]
			actor.position=Vector3([8.,13.6,10.8,16.6][i],absf(sin(elapsed*5+i))*.035 if i>=2 else 0.,z)
			if i==1: actor.rotation.y=PI
			if i>=2:
				for limb in actor.get_children():
					if limb.is_in_group("leg") or limb.is_in_group("shoe"):
						limb.rotation.x=signf(limb.position.x)*sin(elapsed*7+i)*.25

func obstacle(center:Vector2,axis:Vector2) -> String:
	var sofa := preload("res://CarryShape.gd").outline(center,axis)
	for j in sofa.size(): sofa[j] /= 50.0
	for i in actors.size():
		var a:=actors[i].position
		var s:=Vector2(.78,1.49) if i<2 else Vector2(.36,.38)
		var rect:=Rect2(Vector2(a.x,a.z)-s,s*2)
		var corners:=PackedVector2Array([rect.position,Vector2(rect.end.x,rect.position.y),rect.end,Vector2(rect.position.x,rect.end.y)])
		if not Geometry2D.intersect_polygons(sofa,corners).is_empty():
			return "Машина перегородила путь" if i<2 else "Задели пешехода"
	return ""

func support(pos:Vector2) -> int:
	for i in SPANS.size():
		if pos.x/50>=SPANS[i][0] and pos.x/50<=SPANS[i][1] and absf(pos.y/50-platforms[i].position.z)<=.94: return i
	return -1
