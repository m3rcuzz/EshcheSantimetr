extends RefCounted
const A = preload("res://Art.gd")
const I = preload("res://Interior.gd")
const WORK := [Rect2(325,150,65,172),Rect2(605,329,80,173)]
const GLASS := [Rect2(325,324,65,178),Rect2(600,150,85,179)]

static func build(root:Node3D, chapter:int) -> void:
	var garden := chapter==4
	A.box(root,Vector3(9.6,-.08,6.52),Vector3(17.6,.16,7.04),"#99684c" if not garden else "#688681")
	for z in [2.91,10.13]:
		A.box(root,Vector3(9.6,1.68,z),Vector3(17.9,3.36,.18),"#b69b7a" if not garden else "#aecace")
		for j in 8:
			var x := 1.85+j*2.17
			var inside:float=z+(.13 if z<6 else -.13)
			A.box(root,Vector3(x,1.8,inside),Vector3(.10,3.35,.1),"#524a43")
			if garden:
				A.box(root,Vector3(x+.91,2.05,inside),Vector3(1.65,1.58,.06),"#8bb2b3")
				A.box(root,Vector3(x+.91,2.05,inside+(.06 if z<6 else -.06)),Vector3(1.70,.055,.05),"#536d6b")
			elif j%2==0:
				A.box(root,Vector3(x+.9,1.85,inside),Vector3(1.55,.85,.07),"#685047")
				for tool in 5:
					var tz:float=inside+(.08 if z<6 else -.08)
					A.box(root,Vector3(x+.35+tool*.23,1.79,tz),Vector3(.052,.38,.055),"#ceb283")
					A.box(root,Vector3(x+.35+tool*.23,1.99,tz),Vector3(.16,.075,.07),"#526069")
	for x in [.70,18.50]:
		A.box(root,Vector3(x,1.68,6.52),Vector3(.20,3.36,7.04),"#b69b7a")
	for x in [3,9,15]:
		A.box(root,Vector3(x,3.48,6.52),Vector3(.17,.19,7.14),"#685047")
		I.lamp(root,Vector3(x,3.3,6.52),Color("#d0ffd9" if garden else "#ffd09b"),6.5)
	for rect:Rect2 in (GLASS if garden else WORK):
		var p := rect.get_center()/50
		var s := rect.size/50
		A.box(root,Vector3(p.x,.41,p.y),Vector3(s.x-.10,.82,s.y-.10),"#688681" if garden else "#685047")
		A.box(root,Vector3(p.x,.88,p.y),Vector3(s.x,.12,s.y),"#99684c")
		if garden:
			for j in 4:
				for k in 2:
					var pos:=Vector3(p.x-.37+k*.65,1,p.y-s.y*.32+j*.46)
					A.oval(root,pos,Vector3(.38,.34,.38),"#b86747")
					for leaf in 4:
						var angle:=leaf*1.57+j
						var sprig:=A.oval(root,pos+Vector3(sin(angle)*.11,.34,cos(angle)*.11),Vector3(.17,.57,.22),"#58885d" if leaf%2 else "#88a85c")
						sprig.rotation.z=.55*sin(angle)
						sprig.rotation.x=.55*cos(angle)
		else:
			for j in 3:
				var pos:=Vector3(p.x,1.03,p.y-.75+j*.70)
				A.box(root,pos,Vector3(.85,.16,.42),"#475457")
				A.box(root,pos+Vector3(.26,.22,0),Vector3(.22,.38,.3),"#729389")
				A.box(root,pos+Vector3(.02,.37,0),Vector3(.66,.15,.30),"#729389")
				A.box(root,pos+Vector3(-.25,.23,0),Vector3(.028,.24,.03),"#c1c8be")
	A.box(root,Vector3(15.4,.018,6.5),Vector3(4.8,.036,4.8),"#378875")
	A.signboard(root,"ЗИМНИЙ САД" if garden else "ШВЕЙНЫЙ ЦЕХ",Vector3(18.36,2.15,6.5),-PI/2)
