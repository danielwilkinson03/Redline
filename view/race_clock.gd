class_name RaceClock
extends RefCounted
## Turns real time into race time. Pausing and changing speed ease in and out, so the
## cars glide to a stop instead of freezing. Pass what tick() returns to RaceSim.advance().

const EASE_SECONDS := 0.35
## After a stall, such as the phone coming back from sleep, the race must not leap ahead.
const LONGEST_FRAME := 0.1

## Race seconds per real second right now.
var rate := 0.0

var _speed := 1.0
var _paused := true
var _from := 0.0
var _progress := 1.0


func set_speed(speed: float) -> void:
	_speed = maxf(speed, 0.0)
	_retarget()


func pause() -> void:
	_paused = true
	_retarget()


func resume() -> void:
	_paused = false
	_retarget()


func is_paused() -> bool:
	return _paused


## Stops at once, for leaving the screen.
func halt() -> void:
	_paused = true
	rate = 0.0
	_from = 0.0
	_progress = 1.0


func tick(delta: float) -> float:
	var seconds := clampf(delta, 0.0, LONGEST_FRAME)
	var before := rate
	_progress = minf(_progress + seconds / EASE_SECONDS, 1.0)
	rate = lerpf(_from, _target(), smoothstep(0.0, 1.0, _progress)) if _progress < 1.0 else _target()
	return seconds * (before + rate) / 2.0


func _target() -> float:
	return 0.0 if _paused else _speed


func _retarget() -> void:
	_from = rate
	_progress = 0.0
