extends Control
# Full-screen encounter and chapter transition share one input-independent overlay.
var mode := ""
var elapsed := 0.0
var target := 2.4
const NAMES := ["Стрелка", "Парный такт", "Лапы в плед", "Перехват"]
const COLORS := [Color("#5cae97"), Color("#db9560"), Color("#8d85b8"), Color("#548cb0")]
const SPIN_TIME := 1.9
var wakes := 0
var difficulty := 0
var width := .9
var slots: Array = []
var chosen_slot := 0
var caught := [false, false]
var paw_shown := [-1.0, -1.0]
var sequence:Array=[]
const LEAD_IN := .85
const EDGE_MARGIN := .07
var shown_angle := -1.0
var receipt := ""
var details := ""
var splits: Array[String] = []
var verdict := ""
var cycle := 1.92
var variant := 0
var stage := 0
var next_chapter := 2
var title := ["", "", "Чердак", "Швейный цех", "Зимний сад","Двор","Мостки"]
var caption := ["","","Поднимитесь по лестнице и откройте люк.","Между верстаками эхо будит кота.","Пронесите диван через оранжерею.","Пересеките два проезда и пропустите прохожих.","Прыгайте вместе с жёлтой кромки на подвижные мостки."]
var font := ThemeDB.fallback_font

func spin(count: int) -> void:
	wakes = count
	difficulty = clampi(count - 1, 0, 5)
	slots = [0, 0, 0, 0, 0, 1, 2, 3]
	for i in difficulty:
		slots[i] = [1, 2, 1, 3, 3][i]
	slots.shuffle()
	chosen_slot = randi_range(0, slots.size()-1)
	variant = slots[chosen_slot]
	begin("wheel")

func begin(kind: String) -> void:
	mode = kind
	elapsed = 0
	shown_angle = -1
	if kind in ["check", "relay"]:
		if kind == "relay":
			variant = 2
			difficulty = clampi(wakes - 1, 0, 5)
		sequence.clear()
		for i in (6 if difficulty >= 3 else 4):
			sequence.append([KEY_F,KEY_G].pick_random() if i % 2 == 0 else [KEY_J,KEY_K].pick_random())
		target = randf_range(2.0,4.75)
		width = .98 - .075 * difficulty
		cycle = 2.5 - .09 * difficulty
		verdict = ""
		stage = 0
		caught = [false,false]
		paw_shown = [-1.0,-1.0]
	visible = kind!=""
	queue_redraw()

func limit() -> float:
	return 7.8 - .4*difficulty if variant==2 else (6.2 - .20*difficulty if variant==3 else cycle+LEAD_IN)

func respond(key:Key, pressed:bool) -> int:
	if key == KEY_KP_ENTER: key = KEY_ENTER
	# 0 continues the challenge, 1 succeeds, -1 misses.
	if variant==2:
		if not pressed or key not in [KEY_F,KEY_J]: return 0
		var i := 0 if key==KEY_F else 1
		if caught[i] or paw_shown[i]<0: return 0
		if absf(paw_shown[i] - .5) <= paw_radius():
			caught[i] = true
			if caught[0] and caught[1]:
				verdict = "Обе лапы в тепле!"
				return 1
		queue_redraw()
		return 0
	if variant==3:
		if not pressed or elapsed<LEAD_IN or key not in [KEY_F,KEY_G,KEY_J,KEY_K]: return 0
		if key!=sequence[stage]:
			verdict="Нарушен порядок"
			return -1
		stage+=1
		if stage==sequence.size():
			verdict="Перехватили!"
			return 1
		queue_redraw()
		return 0
	var accepted := key==KEY_SPACE or (variant==1 and stage==1 and key==KEY_ENTER)
	if not accepted or not pressed or shown_angle<=0: return 0
	var hit:=shown_angle>=target-EDGE_MARGIN and shown_angle<=target+width+EDGE_MARGIN
	if hit and variant==1 and stage==0:
		stage=1
		elapsed=0
		shown_angle=-1
		target=randf_range(2.0,4.65)
		queue_redraw()
		return 0
	verdict = "Попадание!" if hit else ("Слишком рано" if shown_angle<target else "Слишком поздно")
	return 1 if hit else -1

func paw_radius() -> float:
	return .18 - difficulty * .013

func wheel_draw(c: Vector2) -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("#172728f5"))
	var t := clampf(elapsed / 1.5, 0, 1)
	var arc := TAU / slots.size()
	var stop := -(chosen_slot+.5)*arc
	var rotation_angle := stop - TAU*3*pow(1-t,3)
	for i in slots.size():
		var a := rotation_angle+i*arc
		var id: int = slots[i]
		draw_arc(c,91,a-PI/2,a+arc-PI/2,28,COLORS[id],55,true)
		var pos := c + Vector2.UP.rotated(a+arc*.5)*91
		draw_string(font,pos+Vector2(-7,7),str(id+1),HORIZONTAL_ALIGNMENT_LEFT,-1,22,Color.WHITE)
	draw_colored_polygon(PackedVector2Array([c+Vector2(-10,-136),c+Vector2(10,-136),c+Vector2(0,-111)]),Color.WHITE)
	title_at(c-Vector2(0,164),"Кот проснулся · раз %d" % wakes,30)
	title_at(c+Vector2(0,8),"Ур. %d" % (difficulty+1),20)
	title_at(c+Vector2(0,163),NAMES[variant] if t>=1 else "Что успокоит кота?",26)
	title_at(c+Vector2(0,203),"1  Стрелка     2  Парный такт     3  Лапы в плед     4  Перехват",17)

func needle_angle() -> float:
	return clampf((elapsed-LEAD_IN)/cycle,0,1)*TAU

func half_text(i:int,y:float,words:String,px:int,col:Color) -> void:
	draw_string(font,Vector2(size.x*.5*i,y),words,HORIZONTAL_ALIGNMENT_CENTER,size.x*.5,px,col)

func title_at(p:Vector2,s:String,px:int) -> void:
	draw_string(font,Vector2(0,p.y),s,HORIZONTAL_ALIGNMENT_CENTER,size.x,px,Color.WHITE)

func _draw() -> void:
	var c := size*.5
	if mode == "wheel":
		wheel_draw(c)
		return
	if mode == "receipt":
		draw_rect(Rect2(Vector2.ZERO,size), Color("#172728f5"))
		title_at(c-Vector2(0,183), "Диван доставлен!", 40)
		title_at(c-Vector2(0,130), receipt, 27)
		title_at(c-Vector2(0,84), details, 20)
		for i in splits.size():
			title_at(c+Vector2(0,-37+i*29), splits[i], 18)
		title_at(c+Vector2(0,182), "R — принять новый заказ", 22)
		return
	if mode in ["check","relay","result"]:
		draw_rect(Rect2(Vector2.ZERO,size),Color(0.05,.06,.08,.85))
		if variant==2:
			title_at(c-Vector2(0,130),"Лапы в плед",32)
			title_at(c-Vector2(0,85),"Лови свою лапу, когда она над зелёной складкой пледа",19)
			for i in 2:
				var left := Vector2(size.x*(.25+i*.5)-120,c.y)
				draw_rect(Rect2(left,Vector2(240,20)),Color("#606c70"))
				draw_rect(Rect2(left+Vector2(240*(.5-paw_radius()),0),Vector2(480*paw_radius(),20)),Color("#79cb9d"))
				if mode!="result" and elapsed>=LEAD_IN:
					paw_shown[i] = .5 if caught[i] else .5+.47*sin((elapsed-LEAD_IN)*(2.5+i*.5+difficulty*.2)+i*1.9-1)
				var paw := left + Vector2(240*maxf(0,paw_shown[i]),9)
				draw_circle(paw,9,Color("#f9cd9c"))
				for toe in 3: draw_circle(paw+Vector2((toe-1)*7,-10-2*(toe%2)),3.6,Color("#f9cd9c"))
				half_text(i,c.y+55,"В тепле!" if caught[i] else ("Батон · F" if i==0 else "Кекс · J"),22,Color.WHITE)
			title_at(c+Vector2(0,106),verdict if mode=="result" else ("Готовьтесь" if elapsed<LEAD_IN else "%.1f с" % maxf(0,limit()-elapsed)),22)
			return
		if variant==3:
			title_at(c-Vector2(0,105),"ПЕРЕХВАТ   /   Батон и Кекс по очереди",26)
			for j in sequence.size():
				var x:=c.x-(sequence.size()-1)*35-12+j*70
				var col:=Color("#8edab3") if j==stage else Color("#89939b")
				draw_string(font,Vector2(x,c.y),OS.get_keycode_string(sequence[j]),HORIZONTAL_ALIGNMENT_LEFT,-1,40,col)
			title_at(c+Vector2(0,80),verdict if mode=="result" else ("Готовьтесь" if elapsed<LEAD_IN else "Нажимайте подсвеченную букву слева направо"),21)
			return
		var origin := c-Vector2(0,15)
		draw_arc(origin,88,-PI/2,TAU-PI/2,96,Color("#6a6866"),10,true)
		draw_arc(origin,88,target-PI/2,target+width-PI/2,24,Color("#9ff59b"),16,true)
		if mode!="result": shown_angle = needle_angle()
		var dir := Vector2.UP.rotated(maxf(0,shown_angle))
		draw_line(origin,origin+dir*98,Color("#ffc77a"),5,true)
		draw_circle(origin,8,Color.WHITE)
		title_at(c-Vector2(0,150),("ПАРНЫЙ ТАКТ   ·   %d / 2" % (stage+1) if variant==1 else "КОТ ОТКРЫЛ ГЛАЗА"),28)
		title_at(c+Vector2(0,127),verdict if mode=="result" else ("Второй такт: Пробел или Enter" if variant==1 and stage==1 else "Батон: пробел в зелёном секторе"),22)
		if mode!="result" and elapsed<LEAD_IN: title_at(c,"Готовься",18)

	elif mode=="scare":
		draw_rect(Rect2(Vector2.ZERO,size),Color("#200f17"))
		draw_set_transform(c+Vector2(sin(elapsed*34)*4,0),0,Vector2.ONE*lerpf(.28,1.5,minf(1,elapsed*6)))
		var fur := Color("#bb6b42")
		for side in [-1,1]:
			draw_colored_polygon(PackedVector2Array([Vector2(side*155,-80),Vector2(side*148,-178),Vector2(side*55,-105)]),fur)
		draw_circle(Vector2.ZERO,146,fur)
		for side in [-1,1]:
			draw_circle(Vector2(side*58,-35),35,Color("#ffde83"))
			draw_line(Vector2(side*58,-61),Vector2(side*58,-12),Color("#251621"),8,true)
			for k in 3: draw_line(Vector2(side*88,27+k*9),Vector2(side*180,k*19),Color("#322029"),3,true)
		draw_circle(Vector2(0,57),52,Color("#321420"))
		for side in [-1,1]:
			draw_colored_polygon(PackedVector2Array([Vector2(side*34,23),Vector2(side*14,21),Vector2(side*26,61)]),Color.IVORY)
		draw_circle(Vector2(0,12),12,Color("#733d43"))
	elif mode=="transition":
		var fade := minf(1,minf(elapsed/.45,(2.4-elapsed)/.45))
		draw_rect(Rect2(Vector2.ZERO,size),Color(.09,.12,.14,clampf(fade,0,1)))
		draw_set_transform(Vector2(0,24*exp(-4*elapsed)),0,Vector2.ONE)
		title_at(c,"%02d   /   %s" % [next_chapter,title[next_chapter]],36)
		title_at(c+Vector2(0,41),caption[next_chapter],21)
