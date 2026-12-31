class_name PlaybackBar
extends PanelContainer
## The bottom of a live screen: Live timings on the left, pause and three speeds in the middle, and
## Swap on the right, which moves the view to the player's other car.

signal timings
signal paused
signal played(speed: int)
signal swapped

const TALL := 184
const SIDE := 304

## What the three play buttons run at, against real time.
var speeds: Array = [1, 2, 4]
var _marks: Array[SpeedMark] = []


static func make(play_speeds: Array, can_swap: bool, under: int) -> PlaybackBar:
	var bar := PlaybackBar.new()
	bar.speeds = play_speeds
	bar.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size.y = TALL + under
	bar.add_theme_stylebox_override("panel", Look.box(Look.DEEP, 0, 0, 0))
	bar._build(can_swap, under)
	return bar


func _build(can_swap: bool, under: int) -> void:
	var left := _side("Live timings", false, under)
	left.tapped.connect(func() -> void: timings.emit())
	var middle := Ui.row([], 0)
	for i in 4:
		var mark := SpeedMark.new()
		mark.bars = i
		mark.under = under
		_marks.append(mark)
		var t := Tap.make(mark, "bare", "Pause" if i == 0 else "Play at %dx" % speeds[i - 1])
		t.custom_minimum_size.x = 150
		if i == 0:
			t.tapped.connect(func() -> void: paused.emit())
		else:
			t.tapped.connect(func() -> void: played.emit(speeds[i - 1]))
		middle.add_child(t)
	var right := _side("Swap", true, under)
	right.tapped.connect(func() -> void: swapped.emit())
	right.set_enabled(can_swap)
	add_child(Ui.row([left, middle, right], 0))


static func _side(words: String, on_right: bool, under: int) -> Tap:
	var l := Ui.text(words, "strong")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# Kept clear of the leaning edge.
	var t := Tap.make(Ui.pad(l, 88 if on_right else 24, 0, 24 if on_right else 88), "bare", words)
	t.pad_bottom(under)
	var lean := Look.SLANT * 2.0
	for state in ["normal", "hover", "disabled", "pressed", "hover_pressed"]:
		var fill := Look.ACTION_PRESSED if state.contains("pressed") else Look.ACTION
		t.button.add_theme_stylebox_override(state, SlantBox.make(fill, lean if on_right else 0.0, 0.0 if on_right else lean))
	t.custom_minimum_size.x = SIDE
	t.size_flags_horizontal = Control.SIZE_FILL
	return t


func put(is_paused: bool, speed: int) -> void:
	for i in 4:
		_marks[i].put(is_paused if i == 0 else not is_paused and speed == speeds[i - 1])


## Two bars for pause, or one to three arrows for how fast. The one in force is solid red.
class SpeedMark extends Control:
	const REACH := 58.0
	var bars := 0
	var under := 0
	var _on := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		size_flags_vertical = Control.SIZE_EXPAND_FILL

	func put(on: bool) -> void:
		if on != _on:
			_on = on
			queue_redraw()

	func _draw() -> void:
		var c := Vector2(size.x, size.y - under) / 2.0
		if _on:
			draw_circle(c, REACH, Look.ACTION, true, -1.0, true)
		else:
			draw_arc(c, REACH, 0, TAU, 48, Look.MUTED, 5.0, true)
		var ink := Look.CREAM if _on else Look.MUTED
		if bars == 0:
			for side: float in [-1.0, 1.0]:
				draw_rect(Rect2(c.x + side * 13.0 - 6.0, c.y - 22, 12, 44), ink)
			return
		var wide := 34.0 if bars == 1 else 26.0
		var from := c.x - wide * bars / 2.0 + 3.0
		for i in bars:
			var x := from + i * wide
			draw_colored_polygon(PackedVector2Array([Vector2(x, c.y - 21), Vector2(x + wide - 4, c.y), Vector2(x, c.y + 21)]), ink)
