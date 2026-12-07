extends Node3D

const Art := preload("res://Art.gd")
const HINGE := Vector2(505, 278)
const LENGTH := 90.0
const REACH := 113.0
const OPEN := PI * 0.5
var angle := 0.0
var grace := 0.0

func _ready() -> void:
	position = Vector3(HINGE.x / 50, 0, HINGE.y / 50)
	Art.box(self, Vector3(0, 1.09, .90), Vector3(.08, 2.18, 1.80), "#9c694f")
	Art.box(self, Vector3(-.05, 1.55, .90), Vector3(.025, .72, 1.38), "#9bb9b4")
	for side in [-1, 1]:
		Art.box(self, Vector3(side * .09, .98, 1.56), Vector3(.13, .05, .28), "#e6bc70")

func reset() -> void:
	angle = 0
	grace = 0
	rotation.y = 0

func touches(body: PackedVector2Array, opening: float) -> bool:
	var along := Vector2(sin(opening), cos(opening))
	var across := along.orthogonal() * 7.8
	var tip := HINGE + along * LENGTH
	var leaf := PackedVector2Array([HINGE + across, tip + across, tip - across, HINGE - across])
	return not Geometry2D.intersect_polygons(body, leaf).is_empty()

func step(dt: float, held: bool, body: PackedVector2Array) -> void:
	if held:
		grace = 2.5
	else:
		grace = maxf(0, grace - dt)
	var opening := held or grace > 0
	var next := move_toward(angle, OPEN if opening else 0.0, dt * (1.9 if opening else .52))
	if not touches(body, next):
		angle = next
		rotation.y = angle
