class_name TireMark
extends Control
## A tire as a lettered disc: S for soft, H for hard, W for wet. The ring around the letter
## empties as the tire wears. A life below 0 means it is not known, and leaves out the ring.

## The rules call soft tires "sprint" and hard ones "steady", and saved games do too.
const NAMES := {"sprint": "Soft", "steady": "Hard", "wet": "Wet"}
const COLORS := {"sprint": Color("f2574d"), "steady": Color("f4f1ea"), "wet": Color("4ea9e8")}

var tire := "steady"
## Share of its life left, 0 to 1.
var left := 1.0


static func make(kind: String, px := 60, life := 1.0) -> TireMark:
	var t := TireMark.new()
	t.tire = kind
	t.left = life
	t.custom_minimum_size = Vector2(px, px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func put(kind: String, life := 1.0) -> void:
	# Small steps, so a live race does not redraw every tire on every frame.
	life = snappedf(clampf(life, 0.0, 1.0), 0.02) if life >= 0.0 else -1.0
	if kind != tire or life != left:
		tire = kind
		left = life
		queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var r := minf(size.x, size.y) * 0.5
	var ink: Color = COLORS.get(tire, Look.MUTED)
	draw_circle(c, r, Look.DEEP, true, -1.0, true)
	if left >= 0.0:
		draw_arc(c, r * 0.8, 0, TAU, 48, Color(ink, 0.25), r * 0.24, true)
	if left > 0.0:
		draw_arc(c, r * 0.8, -PI / 2.0, -PI / 2.0 + TAU * left, 48, ink, r * 0.24, true)
	var letter: String = NAMES.get(tire, "?").left(1)
	var font := Look.font("num")
	var px := roundi(r * (1.02 if left >= 0.0 else 1.5))
	var wide := font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, c + Vector2(-wide / 2.0, px * 0.36), letter, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
