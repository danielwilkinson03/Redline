class_name LivePage
extends VBoxContainer
## A page over a live screen, with the same header and bottom bar as any other page.

## What to add to, from top to bottom.
var body := VBoxContainer.new()
var scroll: ScrollContainer


## back: what Back does. An empty Callable leaves out the bottom bar.
func setup(title: String, over: UiScreen, back: Callable, main: Tap = null) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_theme_constant_override("separation", 0)
	draw.connect(func() -> void: draw_rect(Rect2(Vector2.ZERO, size), Look.NIGHT))
	var insets := UiScreen.safe_insets(over)
	var words := Ui.text(title, "title")
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	add_child(Ui.pad(Ui.row([Tap.glyph("help", "Help").then(func() -> void: over.act("help")), words, Ui.space(0, Look.TAP)], 8),
		24, roundi(insets.x) + 8, 24, 8))
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 28)
	add_child(body)
	if back.is_valid():
		add_child(ActionBar.make(main, back, roundi(insets.y)))


## Fills what is left of the page with something that scrolls.
func scrolling(inside: Control, bottom := 24) -> void:
	scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 24
	scroll.add_child(Ui.pad(inside, 0, 0, 0, bottom))
	body.add_child(scroll)
