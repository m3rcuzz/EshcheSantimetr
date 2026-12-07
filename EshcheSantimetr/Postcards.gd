extends RefCounted

const ZONES := [Vector2(265,375),Vector2(440,555),Vector2(270,390),
	Vector2(270,390),Vector2(225,315),Vector2(232,306)]
const TITLES := ["У лифта", "Между пролётами", "После смены", "Среди листьев", "До зебры", "Над двором"]
const KEYS := [[KEY_Z,KEY_X], [KEY_N,KEY_M]]
var collected := 0
var poses := [0,0]
var stamps := [-10.0,-10.0]

func prepare() -> void:
	poses = [randi_range(0,1),randi_range(0,1)]
	stamps = [-10.0,-10.0]

func available(level: int, x: float) -> bool:
	var zone: Vector2 = ZONES[level-1]
	return (collected & (1 << (level-1))) == 0 and x >= zone.x and x <= zone.y

func clue(player: int) -> String:
	var other := 1-player
	return "  Подскажи %s: %s" % ["Кексу" if other==1 else "Батону", OS.get_keycode_string(KEYS[other][poses[other]])]

func pose(key: Key, now: float, level: int) -> bool:
	for i in 2:
		if key in KEYS[i]:
			stamps[i] = now if key==KEYS[i][poses[i]] else -10.0
			if absf(stamps[0]-stamps[1])<=.55 and stamps[0]>=0 and stamps[1]>=0:
				collected |= 1 << (level-1)
				return true
	return false

func count() -> int:
	var total := 0
	for i in 6: total += (collected >> i) & 1
	return total
