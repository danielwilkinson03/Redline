class_name ActionBar
extends PanelContainer
## The bar along the bottom of a screen: Back on the left, the next step on the right,
## running down behind the phone's gesture bar.

const TALL := 176


## main: the next step, or null. back: what Back does, or an empty Callable for no Back.
static func make(main: Tap, back: Callable, under: int) -> ActionBar:
	var bar := ActionBar.new()
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size.y = TALL + under
	bar.add_theme_stylebox_override("panel", Look.box(Look.DEEP, 0, 0, 0))
	var r := Ui.row([], 0)
	if back.is_valid():
		var b := Tap.words("Back", "main" if main == null else "bare").then(back)
		b.sound = "ui_tap"
		if main == null:
			b.fill_corner(false, under)
		else:
			b.size_flags_stretch_ratio = 0.42
			b.pad_bottom(under)
		b.custom_minimum_size.x = 10
		r.add_child(b)
	else:
		r.add_child(_mark(under))
	if main != null:
		main.fill_corner(true, under)
		r.add_child(main)
	bar.add_child(r)
	return bar


## Redline's mark where there is nothing to go back to: a rev needle crossing the line.
static func _mark(under: int) -> Control:
	var c := Ui.space(TALL + under, 300)
	c.draw.connect(func() -> void:
		var y := TALL / 2.0
		for i in 5:
			var x := 74.0 + i * 34.0
			var tall := 22.0 + i * 9.0
			c.draw_line(Vector2(x, y + tall / 2.0), Vector2(x + tall * 0.4, y - tall / 2.0), Look.ACTION.lightened(0.15) if i > 2 else Look.CREAM, 11.0, true))
	return c
