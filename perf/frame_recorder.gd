class_name FrameRecorder
extends RefCounted
## Collects how long each frame took and works out how smooth it was.
## Knows nothing about the screen, so it can be tested on its own.

## A frame counts as late when it takes half a frame longer than its slot.
const LATE_FACTOR := 1.5
## Share of the time that must be free of late frames to call the result smooth.
const REQUIRED_ON_TIME := 0.99

var _frames := PackedFloat32Array()
var _moments := PackedStringArray()


## `moment` says what was on screen, to show where the slow frames came from.
func add(seconds: float, moment := "") -> void:
	_frames.append(seconds)
	_moments.append(moment)


func count() -> int:
	return _frames.size()


func longest() -> float:
	var most := 0.0
	for seconds in _frames:
		most = maxf(most, seconds)
	return most


## Number of late frames for each moment that had any.
func late_by_moment(target_fps: float) -> Dictionary:
	var late := {}
	for index in _frames.size():
		if _is_late(_frames[index], target_fps):
			late[_moments[index]] = late.get(_moments[index], 0) + 1
	return late


func average_fps() -> float:
	var total := 0.0
	for seconds in _frames:
		total += seconds
	return _frames.size() / total if total > 0.0 else 0.0


## Frame rate over the slowest 1% of frames.
func low_fps() -> float:
	if _frames.is_empty():
		return 0.0
	var sorted := _frames.duplicate()
	sorted.sort()
	var count := maxi(1, sorted.size() / 100)
	var total := 0.0
	for index in range(sorted.size() - count, sorted.size()):
		total += sorted[index]
	return count / total if total > 0.0 else 0.0


## Share of the time, not of the frames. Otherwise a long freeze would count as one
## frame among thousands, and a 120 Hz screen would hide it further.
func on_time_share(target_fps: float) -> float:
	var on_time := 0.0
	var total := 0.0
	for seconds in _frames:
		total += seconds
		if not _is_late(seconds, target_fps):
			on_time += seconds
	return on_time / total if total > 0.0 else 0.0


## Half a frame per second of slack, because a 60 Hz screen rarely measures as
## exactly 60.
func is_smooth(target_fps: float) -> bool:
	return average_fps() >= target_fps - 0.5 and on_time_share(target_fps) >= REQUIRED_ON_TIME


func _is_late(seconds: float, target_fps: float) -> bool:
	return seconds > LATE_FACTOR / target_fps
