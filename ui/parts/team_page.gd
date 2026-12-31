class_name TeamPage
extends UiScreen
## What the team screens share: a page of cards the full width of the phone, each a face with
## its name beside a dark panel of facts, and a sheet that shows what a choice does before it is made.

const FACE := 272
const SIDE := 330


## A scrolling page that reaches both edges. Put anything that is not a card or strip in loose().
func wide_page() -> VBoxContainer:
	var c := page(16)
	for side: String in ["left", "top", "right"]:
		c.get_parent().add_theme_constant_override("margin_" + side, 0)
	return c


func loose(child: Control) -> Control:
	return Ui.pad(child, Look.MARGIN, 24, Look.MARGIN, 24)


## Goes to another part of the same screen, starting at its top.
func turn() -> void:
	if is_instance_valid(_scroll):
		_scroll.scroll_vertical = 0
	refresh()


## A pale band that names what follows.
func strip(title: String, note := "") -> Control:
	var lines := Ui.col([Ui.text(title, "head", Look.INK)], 0)
	if note != "":
		lines.add_child(Ui.text(note, "small", Look.INK))
	for l: Label in lines.get_children():
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var p := Ui.panel(lines)
	p.add_theme_stylebox_override("panel", Look.box(Look.CREAM, 0, Look.MARGIN, 16))
	return p


## face: from face_of() or emblem(). about: all optional but `name`:
## - under: a line below the name
## - icon, title: what the panel is about
## - rows: controls inside the panel
## - facts: [[label, value, color?]], in the darker foot of the panel
## - buttons: under the panel, by the thumb
func card(face: Control, about: Dictionary) -> Control:
	var name_label := Ui.text(about.name, "strong")
	var left := Ui.col([face, name_label], 10)
	if about.get("under", "") != "":
		left.add_child(Ui.text(about.under, "small", Look.MUTED))
	for l: Control in left.get_children():
		if l is Label:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	face.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	left.custom_minimum_size.x = SIDE
	left.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN

	var body := Ui.col([], 14)
	if about.has("title"):
		var top := Ui.row([], 20)
		if about.has("icon"):
			top.add_child(Ui.icon(about.icon, 64, Look.lit(Look.accent)))
		top.add_child(Ui.text(about.title, "strong", Look.lit(Look.accent)))
		body.add_child(top)
	for r: Control in about.get("rows", []):
		if r != null:
			body.add_child(r)
	var panel := Ui.col([_box(body, Look.DEEP, 24)], 0)
	var foot := Ui.col([], 6)
	for f: Array in about.get("facts", []):
		# Unlike in Ui.fact, a long value wraps.
		var value := Ui.text(f[1], "strong", f[2] if f.size() > 2 else Look.CREAM)
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		foot.add_child(Ui.row([Ui.text(f[0], "body", Look.MUTED, false), value]))
	if foot.get_child_count() > 0:
		panel.add_child(_box(foot, Look.DEEP.darkened(0.45), 16))

	var whole := Ui.col([Ui.row([left, panel], 28)], 20)
	var buttons: Array = about.get("buttons", [])
	if not buttons.is_empty():
		var r := Ui.row([Ui.stretch()], 24)
		for t: Tap in buttons:
			t.size_flags_horizontal = Control.SIZE_SHRINK_END
			t.custom_minimum_size.x = 440 if buttons.size() < 3 else 370
			r.add_child(t)
		whole.add_child(r)
	return _box(whole, Color(Look.lit(Look.accent), 0.13), 28)


func _box(child: Control, fill: Color, pad_y: int) -> Control:
	var p := Ui.panel(child)
	p.add_theme_stylebox_override("panel", Look.box(fill, 0, 36, pad_y))
	return p


func face_of(id: String, job := "driver") -> Control:
	return Portrait.make(id, Look.accent, FACE, job)


## A ring like a portrait's, holding an icon or, for a company, its first letters.
func emblem(icon_name := "", letters := "", faint := false) -> Control:
	var ring := PanelContainer.new()
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.custom_minimum_size = Vector2(FACE, FACE)
	ring.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var b := Look.box(Look.DEEP, roundi(FACE / 2.0), 0, 0)
	var color := Look.LINE if faint else Look.lit(Look.accent)
	b.border_color = color
	b.set_border_width_all(12)
	ring.add_theme_stylebox_override("panel", b)
	if letters != "":
		var l := Ui.text(letters, "bignum", color)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ring.add_child(l)
	else:
		var i := Ui.icon(icon_name, 140, color)
		i.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ring.add_child(i)
	return ring


## A slanted red button whose spoken name also says who or what it is about.
func button(label: String, about: String, what: Callable, kind := "main") -> Tap:
	var t := Tap.words(label, kind).then(what)
	t.button.accessibility_name = "%s %s" % [label, about]
	return t


## Shorter than Ui.stat, so several fit in a panel.
func score(label: String, value: float, change := 0.0, high := -1.0) -> Control:
	var top := Ui.row([Ui.text(label, "small", Look.MUTED)], 12)
	if absf(change) >= 0.5:
		top.add_child(Ui.text("%+d" % roundi(change), "small", Look.GAIN if change > 0 else Look.LIMIT, false))
	top.add_child(Ui.text(str(roundi(value)), "strong", Look.CREAM, false))
	return Ui.col([top, Gauge.make(value / 100.0, high / 100.0, -1, false, 26)], 0)


## Two to a row.
func pairs(items: Array) -> Control:
	var c := Ui.col([], 10)
	for i in range(0, items.size(), 2):
		var two: Array = items.slice(i, i + 2)
		if two.size() == 1:
			two.append(Ui.space())
		for one: Control in two:
			one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			one.custom_minimum_size.x = 10
		c.add_child(Ui.row(two, 40))
	return c


## [[what, now, after, good or bad]]
func shifts(changes: Array) -> Array:
	return changes.map(func(c: Array) -> Control: return Ui.shift(c[0], c[1], c[2], c[3]))


## Shows what a choice costs and changes, with one button that makes it. blocked: why it can't be made.
func ask(title: String, words: String, rows: Array, yes: String, what: Callable, blocked := "", kind := "main") -> void:
	var s := [null]
	var used := [false]  # So a second tap cannot pay twice.
	var inside := Ui.col([Ui.text(title, "head")], 32)
	if words != "":
		inside.add_child(Ui.text(words, "body", Look.MUTED))
	for r: Control in rows:
		if r != null:
			inside.add_child(r)
	inside.add_child(Tap.words(yes if blocked == "" else blocked, kind if blocked == "" else "plain").set_enabled(blocked == "").then(func() -> void:
		if used[0]:
			return
		used[0] = true
		s[0].close()
		what.call()))
	inside.add_child(Tap.words("Not now", "bare").then(func() -> void: s[0].close()))
	s[0] = open_sheet(inside)
