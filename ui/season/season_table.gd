class_name SeasonTable
extends VBoxContainer
## A table of drivers or teams: place, color, places won or lost, name, then columns of figures.
##
## columns: [{title, wide}], one for each of a row's `cells`.
## rows: [{pos, name, color, mine?, moved?, cells: [text], out?, opens?, spoken?, after?}]
## - moved: places gained (above 0) or lost. The arrows' column shows only when some row has it.
## - out: no place to show, so the row is quiet
## - opens: an id sent with `picked` when the row is pressed. Then every row is tall enough for a thumb.
## - after: {text, bad} a line drawn under the row, such as where promotion ends

signal picked(id: String)

const TALL := 84


static func make(title: String, columns: Array, rows: Array, tall := TALL) -> SeasonTable:
	var t := SeasonTable.new()
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	t.add_theme_constant_override("separation", 0)
	var arrows := rows.any(func(r: Dictionary) -> bool: return r.has("moved"))
	var top := {"pos": "Pos", "name": title, "cells": columns.map(func(c: Dictionary) -> String: return c.title)}
	t.add_child(Line.make(top, columns, arrows, 64, true))
	if rows.any(func(r: Dictionary) -> bool: return r.has("opens")):
		tall = maxi(tall, Look.TAP)
	for i in rows.size():
		var row: Dictionary = rows[i]
		var line := Line.make(row, columns, arrows, tall)
		line.striped = i % 2 == 0
		if row.has("opens"):
			var tap := Tap.make(line, "bare", row.get("spoken", row.name))
			tap.tapped.connect(func() -> void: t.picked.emit(row.opens))
			t.add_child(tap)
		else:
			t.add_child(line)
		if row.has("after"):
			t.add_child(Ui.pad(Ui.text(row.after.text, "small", Look.LIMIT if row.after.bad else Look.GAIN), 0, 10, 0, 10))
	return t


class Line:
	extends HBoxContainer

	var mine := false
	var striped := false
	var heading := false
	var color := Color.TRANSPARENT

	static func make(row: Dictionary, columns: Array, arrows: bool, tall: int, is_heading := false) -> Line:
		var l := Line.new()
		l.heading = is_heading
		l.mine = row.get("mine", false)
		l.color = Look.col(row.get("color"), Color.TRANSPARENT)
		l.custom_minimum_size.y = tall
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.add_theme_constant_override("separation", 16)
		var ink := Look.ink_on(l.color) if l.mine else Look.MUTED if is_heading or row.get("out", false) else Look.CREAM
		l._word(str(row.pos) if row.pos is String else "%d" % row.pos, 84, ink, HORIZONTAL_ALIGNMENT_CENTER, is_heading)
		var ribbon := Panel.new()
		ribbon.custom_minimum_size = Vector2(34, tall * 0.6)
		ribbon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ribbon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ribbon.add_theme_stylebox_override("panel", StyleBoxEmpty.new() if is_heading else SlantBox.make(ink if l.mine else l.color, 18, 18))
		l.add_child(ribbon)
		if arrows:
			l.add_child(Arrow.make(int(row.get("moved", 0)), ink if l.mine else Color.TRANSPARENT))
		var name_label := l._word(row.name, 10, ink, HORIZONTAL_ALIGNMENT_LEFT, is_heading)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for i in columns.size():
			l._word(row.cells[i], columns[i].wide, ink, HORIZONTAL_ALIGNMENT_RIGHT, is_heading)
		l.add_child(Ui.space(0, 4))
		return l

	func _word(words: String, wide: float, ink: Color, side: HorizontalAlignment, small: bool) -> Label:
		var l := Ui.text(words, "small" if small else "strong", ink, false)
		l.custom_minimum_size.x = wide
		l.horizontal_alignment = side
		l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		l.clip_text = true
		add_child(l)
		return l

	func _draw() -> void:
		var all := Rect2(Vector2(-20, 1), size + Vector2(40, -2))
		if mine:
			draw_style_box(SlantBox.make(color, 14, 14), all)
		elif heading:
			draw_rect(Rect2(-20, size.y - 3, size.x + 40, 3), Look.LINE)
		else:
			draw_rect(all, Color(Look.PANEL if striped else Look.DEEP, 0.75))


## Points up in green for places won, down in pale red for places lost.
class Arrow:
	extends Control

	var moved := 0
	var ink := Color.TRANSPARENT

	static func make(places: int, one_ink: Color) -> Arrow:
		var a := Arrow.new()
		a.moved = places
		a.ink = one_ink
		a.custom_minimum_size.x = 40
		a.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return a

	func _draw() -> void:
		if moved == 0:
			return
		var up := -1.0 if moved > 0 else 1.0
		var c := size / 2.0
		var fill := ink if ink.a > 0.0 else Look.GAIN if moved > 0 else Look.LIMIT
		draw_polyline(PackedVector2Array([c + Vector2(-15, -7 * up), c + Vector2(0, 8 * up), c + Vector2(15, -7 * up)]), fill, 6.0, true)
