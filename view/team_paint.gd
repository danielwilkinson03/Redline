class_name TeamPaint
extends RefCounted
## A team's three colors. Entries always have `color`; `paint` and `trim` are optional.

var primary: Color
var secondary: Color
var ribbon: Color


func _init(entry: Dictionary) -> void:
	ribbon = Color(str(entry["color"]))
	primary = Color(str(entry.get("paint", entry["color"])))
	secondary = Color(str(entry["trim"])) if entry.has("trim") else primary.darkened(0.75)
