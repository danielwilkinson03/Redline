class_name Avatar
extends Control
## Who a message is from. Drivers, staff and fans have faces. Papers, sponsors and offices have
## their initials in a ring.
## kind: "driver", "staff", "fan", or anything else for initials.

const INKS := ["#b5502f", "#2f6db5", "#2f8f6b", "#7a4fb0", "#a8842a", "#a33d63"]

var words := ""
var fill := Look.RAISED


## face: the person's id, so they look the same as on every other screen.
static func make(kind: String, from: String, color: Color, px := 150, face := "") -> Control:
	if kind in ["driver", "staff", "fan"]:
		# Fans wear a cap in the team's color, as drivers do.
		return Portrait.make(face if face != "" else from, color, px, "staff" if kind == "staff" else "driver")
	var a := Avatar.new()
	a.words = initials(from)
	a.fill = Look.col(INKS[absi(from.hash()) % INKS.size()])
	a.custom_minimum_size = Vector2(px, px)
	a.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	a.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return a


## "PL" from "The Paddock Lantern".
static func initials(from: String) -> String:
	var found := ""
	for word: String in from.trim_prefix("The ").trim_prefix("the ").split(" ", false):
		var first := word.left(1).to_upper()
		if first.to_lower() != first and found.length() < 2:
			found += first
	return found


func _draw() -> void:
	var r := minf(size.x, size.y) / 2.0
	var c := size / 2.0
	draw_circle(c, r * 0.96, Look.CREAM, true, -1.0, true)
	draw_circle(c, r * 0.87, fill, true, -1.0, true)
	var font := Look.font("head")
	var px := roundi(r * 0.8)
	var wide := font.get_string_size(words, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, c + Vector2(-wide / 2.0, px * 0.36), words, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Look.CREAM)
