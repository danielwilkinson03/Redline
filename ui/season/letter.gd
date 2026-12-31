class_name Letter
## A message as a card: who it is from on a strip in the team's color, and the words below.
## item: {from, title?, text, when?, kind?, face?}. See Avatar for `kind` and `face`.


static func make(item: Dictionary, extra: Control = null, quiet := false) -> Control:
	var band := Look.RAISED if quiet else Look.lit(Look.accent).darkened(0.35)
	var ink := Look.ink_on(band)
	var names := Ui.col([Ui.text(item.get("title", item.from) if item.get("title", "") != "" else item.from, "head", ink)], 0)
	var under := [item.from] if item.get("title", "") != "" else []
	if item.get("when", "") != "":
		under.append(item.when)
	if not under.is_empty():
		names.add_child(Ui.text(", ".join(under), "small", ink))
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	var top := PanelContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_stylebox_override("panel", Look.box(band, 0, 28, 16))
	top.add_child(Ui.row([Avatar.make(item.get("kind", ""), item.from, Look.accent, 130, item.get("face", "")), names], 28))
	var inside := Ui.col([], 28)
	if item.text != "":
		inside.add_child(Ui.text(item.text, "body", Look.MUTED if quiet else Look.CREAM))
	if extra != null:
		inside.add_child(extra)
	return Ui.col([top, Ui.panel(inside, Look.PANEL, 40, 28)] if inside.get_child_count() > 0 else [top], 0)
