class_name StintBar
extends Control
## A race plan as a strip of laps: one block per set of tires.
## stints: [{tire, laps}], window: optional [from_lap, to_lap] for the pit stop.

const FILL := {"sprint": Color("e9d9b0"), "steady": Color("8fae9f"), "wet": Color("82ccf5")}

var stints: Array = []
var lap := 0


static func make(list: Array, lap_now := 0) -> StintBar:
	var s := StintBar.new()
	s.stints = list
	s.lap = lap_now
	s.custom_minimum_size.y = 128
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return s


func _draw() -> void:
	var total := 0.0
	for s: Dictionary in stints:
		total += s.laps
	if total <= 0.0:
		return
	var f := Look.font("small")
	var fs := Look.size("small")
	var bar := size.y - fs * 1.3
	var x := 0.0
	var done := 0
	for i in stints.size():
		var s: Dictionary = stints[i]
		var w: float = size.x * s.laps / total
		var r := Rect2(x, 0, w - (8 if i < stints.size() - 1 else 0), bar)
		draw_style_box(Look.box(FILL.get(s.tire, Look.MUTED), 10), r)
		draw_string(Look.font("strong"), r.position + Vector2(24, bar / 2.0 + fs * 0.36), TireMark.NAMES.get(s.tire, s.tire), HORIZONTAL_ALIGNMENT_LEFT, w - 32, fs, Look.INK)
		done += int(s.laps)
		x += w
		var label := "Lap %d" % done
		var lw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(clampf(x - lw / 2.0, 0, size.x - lw), size.y - 4), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Look.MUTED)
	if lap > 0:
		var lx := size.x * lap / total
		draw_rect(Rect2(lx - 5, -8, 10, bar + 16), Look.LIMIT)
