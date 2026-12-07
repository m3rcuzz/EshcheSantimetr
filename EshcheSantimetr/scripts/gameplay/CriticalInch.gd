class_name CriticalInch
extends RefCounted

const BALANCE := 0
const TOGETHER := 1
const TIMING := 2
const TILT := 3
const WEIGHT := 4
const QUIET := 5
const ICE := 6
const DURATIONS := [4.6, 4.0, 3.8, 5.2, 5.0, 5.0, 4.8]

var kind := -1
var remaining := 0.0
var progress := 0.0
var clue_slot := 1
var timer := 7.0
var pace := 0.0
var _attempts: Dictionary
var _last_kind := -1
var _plan: Array[int]

func setup(level: int) -> void:
	match level:
		1: _plan.assign([BALANCE, TOGETHER, TIMING])
		2: _plan.assign([TILT, WEIGHT, ICE])
		3: _plan.assign([QUIET, TIMING, TOGETHER])
	timer = 7.0

func press(slot: int) -> bool:
	if kind == TOGETHER:
		_attempts[slot] = remaining
	elif kind == TIMING and slot == clue_slot and not _attempts.has(slot):
		_attempts[slot] = remaining
	else:
		return false
	return true

# Returns 1 on success, -1 on failure. Only the host advances this clock.
func step(delta: float, two_grips: bool, incline: float, speed: float, height_offset: float, tension: float) -> int:
	pace = speed
	if kind < 0:
		if not two_grips or _plan.is_empty():
			return 0
		timer -= delta
		if timer > 0.0:
			return 0
		kind = _plan.pick_random()
		if kind == _last_kind:
			kind = _plan[(_plan.find(kind) + 1) % _plan.size()]
		_last_kind = kind
		remaining = DURATIONS[kind]
		clue_slot = randi_range(1, 2)
		progress = 0.0
		_attempts.clear()
		return 0
	if not two_grips:
		return _finish(false)
	remaining -= delta
	var stable := false
	match kind:
		BALANCE: stable = incline < 0.18 and tension < 0.62
		TOGETHER:
			if _attempts.size() == 2 and absf(_attempts[1] - _attempts[2]) < 0.55:
				return _finish(true)
		TIMING:
			if _attempts.has(clue_slot):
				return _finish(absf(float(_attempts[clue_slot]) - 1.5) < 0.42)
		TILT: stable = incline > 0.20 and incline < 0.55
		WEIGHT: stable = height_offset > 0.3 and tension < 0.88
		QUIET: stable = speed < 0.85 and tension < 0.54
		ICE: stable = speed < 1.35 and incline < 0.24
	if stable:
		progress += delta
		if progress >= 1.25:
			return _finish(true)
	return _finish(false) if remaining <= 0.0 else 0

func _finish(success: bool) -> int:
	kind = -1
	timer = randf_range(14.0, 19.0)
	return 1 if success else -1

func snapshot() -> Array:
	return [kind, remaining, progress, clue_slot, pace]
