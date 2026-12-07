extends RefCounted

# Coordinates are in floor-plan units (50 per metre).
const GRIP := 89.0
const BACK := 15.0
const SHOULDER := 21.0
const ARMREST := 75.0
const WIDTH := 24.0

static func outline(center: Vector2, axis: Vector2) -> PackedVector2Array:
	var across := axis.orthogonal()
	var points := PackedVector2Array()
	for local in [Vector2(-GRIP-BACK,-SHOULDER), Vector2(-ARMREST,-WIDTH),
		Vector2(ARMREST,-WIDTH), Vector2(GRIP+BACK,-SHOULDER),
		Vector2(GRIP+BACK,SHOULDER), Vector2(ARMREST,WIDTH),
		Vector2(-ARMREST,WIDTH), Vector2(-GRIP-BACK,SHOULDER)]:
		points.append(center + axis * local.x + across * local.y)
	return points
