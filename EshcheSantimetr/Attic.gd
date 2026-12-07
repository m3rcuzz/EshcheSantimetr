extends Node3D
const Art := preload("res://Art.gd")
const STOP := 605.0
const END := 855.0
var hatch_roots:Array[Node3D] = []
var folds:Array[Node3D] = []
var opened := false
var hatch_angle := 0.0

static func height(x: float) -> float:
	return clampf((x-5.0)*.38,0,3.04)

static func tread_height(x: float) -> float:
	return clampf((floorf((x - 5.0) / .4) + 1.0) * .152, 0, 3.04)

func _ready() -> void:
	var wood := "#99684c"
	Art.box(self,Vector3(2, -.15,6.5),Vector3(6,.30,3.8),"#73645a")
	for i in 20:
		var h := (i+1)*.152
		Art.box(self,Vector3(5.2+i*.4,h*.5,6.5),Vector3(.4,h,3.4),wood)
		Art.box(self,Vector3(5.02+i*.4,h+.012,6.5),Vector3(.04,.015,3.4),"#e4b676")
	for side in [-1,1]:
		var z: float = 6.5+side*1.76
		for x in range(2,20,2):
			Art.box(self,Vector3(x,height(x)+.58,z),Vector3(.12,1.16,.12),wood)
		var rail := Art.box(self,Vector3(9,2.65,z),Vector3(8.55,.12,.12),"#e3b886")
		rail.rotation.z=atan(.38)
		Art.box(self,Vector3(16.5,4.17,z),Vector3(7,.12,.12),"#e3b886")
		Art.box(self,Vector3(3,1.13,z),Vector3(4,.12,.12),"#e3b886")
	Art.box(self,Vector3(16.5,2.89,6.5),Vector3(7,.30,3.55),wood)
	Art.box(self,Vector3(17.15,3.06,6.5),Vector3(3.6,.03,2.8),"#378875")
	for z in [4.45,8.55]:
		Art.box(self,Vector3(16.6,4.92,z),Vector3(7.6,3.8,.16),"#b69b7a")
	for x in [13.6,16.2,19.1]:
		Art.box(self,Vector3(x,6.54,6.5),Vector3(.23,.27,4.5),wood)
	Art.box(self,Vector3(20,4.7,6.5),Vector3(.18,3.5,4.3),"#a18369")
	Art.signboard(self,"ЧЕРДАК",Vector3(19.8,4.85,6.5),-PI/2)
	# Two folding leaves rise beside the carriers; the pull stays at the rear rail.
	for side in [-1,1]:
		var root:=Node3D.new()
		add_child(root)
		root.position=Vector3(13.48,5.49,6.5+side*1.68)
		hatch_roots.append(root)
		Art.box(root,Vector3(0,0,-side*.42),Vector3(2.8,.085,.83),"#685047")
		var fold:=Node3D.new()
		root.add_child(fold)
		fold.position.z=-side*.84
		folds.append(fold)
		Art.box(fold,Vector3(0,0,-side*.42),Vector3(2.8,.085,.83),"#99684c")
	var pull_x := (STOP-82.0)/50.0+.24
	Art.box(self,Vector3(pull_x,4.25,7.13),Vector3(.036,1.62,.036),"#f4db92")
	Art.oval(self,Vector3(pull_x,3.42,7.13),Vector3(.14,.15,.14),"#f9be4e")
	Art.box(self,Vector3(pull_x,5.10,7.65),Vector3(.075,.085,1.13),wood)

func _process(delta: float) -> void:
	hatch_angle = move_toward(hatch_angle,1.52 if opened else 0.0,delta*1.8)
	for i in hatch_roots.size():
		var turn:=hatch_angle*(2*i-1)
		hatch_roots[i].rotation.x=turn
		folds[i].rotation.x=-2*turn
