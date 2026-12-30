class_name FrameRecorder
extends RefCounted
## Collects how long each frame took and works out how smooth it was.
## Knows nothing about the screen, so it can be tested on its own.

## A frame counts as late when it takes half a frame longer than its slot.
const LATE_FACTOR := 1.5
## Share of the time that must be free of late frames to call the result smooth.
const REQUIRED_ON_TIME := 0.99

var _frames := PackedFloat32Array()


func add(seconds: float) -> void:
	_frames.append(seconds)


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
		if seconds <= LATE_FACTOR / target_fps:
			on_time += seconds
	return on_time / total if total > 0.0 else 0.0


## Half a frame per second of slack, because a 60 Hz screen rarely measures as
## exactly 60.
func is_smooth(target_fps: float) -> bool:
	return average_fps() >= target_fps - 0.5 and on_time_share(target_fps) >= REQUIRED_ON_TIME
