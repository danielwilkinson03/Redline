class_name FrameRecorder
extends RefCounted
## Collects how long each frame took and works out how smooth it was.
## Knows nothing about the screen, so it can be tested on its own.

## A frame counts as late when it takes half a frame longer than its slot.
const LATE_FACTOR := 1.5
## Share of frames that must be on time to call the result smooth.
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


func on_time_share(target_fps: float) -> float:
	if _frames.is_empty():
		return 0.0
	var on_time := 0
	for seconds in _frames:
		if seconds <= LATE_FACTOR / target_fps:
			on_time += 1
	return float(on_time) / _frames.size()


## Half a frame per second of slack, because a 60 Hz screen rarely measures as
## exactly 60.
func is_smooth(target_fps: float) -> bool:
	return average_fps() >= target_fps - 0.5 and on_time_share(target_fps) >= REQUIRED_ON_TIME
