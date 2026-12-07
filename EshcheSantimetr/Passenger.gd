extends Node3D

const Art := preload("res://Art.gd")
var body := Node3D.new()
var whiskers:Array[Node3D]=[]
var tail := Node3D.new()
var eyes: Array[Node3D] = []
var mood := 0.0
var alert := false
var patience := 0.0
var meows := 0
var saves := 0
var t := 0.0
var hop := 0.0
var cooldown := 0.0
var voice := AudioStreamPlayer.new()

func _ready() -> void:
	add_child(body)
	Art.oval(body,Vector3.ZERO,Vector3(.45,.35,.60),"#dc8845")
	Art.oval(body,Vector3(0,.11,-.22),Vector3(.39,.35,.34),"#efa05d")
	for sign_x in [-1,1]:
		var ear := PrismMesh.new()
		ear.size = Vector3(.14,.20,.09)
		Art.part(body,ear,Vector3(sign_x*.12,.29,-.23),Vector3.ONE,"#c87248")
		var eye := Art.oval(body,Vector3(sign_x*.081,.15,-.378),Vector3(.044,.055,.024),"#352e30")
		eyes.append(eye)
		Art.oval(body,Vector3(sign_x*.13,-.12,-.19),Vector3(.12,.09,.19),"#ffe4b5")
	Art.oval(body,Vector3(0,.083,-.392),Vector3(.054,.035,.025),"#924e47")
	for side in [-1,1]:
		Art.oval(body,Vector3(side*.063,.095,-.365),Vector3(.125,.083,.075),"#ffe4b5")
		for j in 3:
			var hair:=Art.box(body,Vector3(side*.184,.085+j*.024,-.372),Vector3(.19,.008,.008),"#f6d4ac")
			hair.rotation.z=side*(j-1)*.15
			whiskers.append(hair)
		for j in 3:
			var stripe:=Art.oval(body,Vector3(side*.189,.047,.11-j*.094),Vector3(.060,.16,.040),"#aa6037")
			stripe.rotation.z=side*.32
	body.add_child(tail)
	tail.position = Vector3(.09,.01,.22)
	var tip := Art.oval(tail,Vector3(.06,.14,.08),Vector3(.11,.38,.12),"#b66437")
	tip.rotation.z = -.45
	Art.oval(tail,Vector3(.14,.29,.082),Vector3(.12,.15,.13),"#ffe4b5")
	voice.bus = "Effects"
	voice.stream = preload("res://audio/meow.wav")
	add_child(voice)
	reset()

func reset() -> void:
	mood = 0
	alert = false
	saves = 0
	meows = 0
	hop = 0
	cooldown = 0
	voice.stop()
	position = Vector3(.07,.49,0)

func startle(strength:float) -> void:
	if not alert and cooldown <= 0: mood += .24+.54*strength

func soothe() -> void:
	if not alert: return
	saves += 1
	settle()

func settle() -> void:
	alert = false
	mood = 0
	cooldown = 1.8

func tick(dt: float, turn: float, finished: bool) -> void:
	t += dt
	hop = move_toward(hop,0,dt*1.7)
	cooldown = maxf(0,cooldown-dt)
	if not finished:
		if alert:
			patience = maxf(0, patience - dt)
		elif cooldown <= 0:
			mood = maxf(0,mood+turn*.85-dt*.045)
			if mood >= 1:
				alert = true
				patience = 7.0
	position.y = .49 + .012*sin(3*t) + .32*sin(PI*hop)
	body.scale = Vector3(1.0+.018*sin(t*3),1.0+.035*sin(t*3),1.0)
	body.rotation.z = .045*sin(t*7) if alert else .025*sin(t*1.4)
	body.rotation.y = sin(t*8)*.26 if alert else .35*sin(t*.65)
	tail.rotation.x = sin(t*(10 if alert else 2.5))*.56
	for w in whiskers: w.rotation.y=.06*sin(t*(12 if alert else 3)+w.position.y*12)
	for eye in eyes: eye.scale.y = .068 if alert or hop>0 else .012

func caption(finished: bool) -> String:
	if finished:
		return ("Тихая доставка!" if meows==0 else "Жильцы слышали мяу: %d" % meows) + "    Вместе успокоили: %d" % saves
	if alert: return "Кот проснулся!   F — крути колесо, чтобы успокоить кота.   %.1f с" % patience
	if hop>0: return "МЯУ!   Весь подъезд в курсе."
	return "Тихая доставка   •   Кот %s   •   Мяу: %d" % [("ворочается" if mood>.52 else "дремлет"),meows]
