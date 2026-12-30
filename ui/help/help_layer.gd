class_name HelpLayer
extends Control
## Help that lies over every screen: the "?" button's explanations (Guide) and the cards for new
## players (Tips). It reads screens and never changes them, so a screen needs nothing for it.
## See "Help" in docs/UI.md.

const LOOK_EVERY := 0.15
const LIST_TALL := 1500.0

## Set by the tests and pictures of everything else, which are about the screens underneath.
static var muted := false

var app: UiApp
## Where cards go on most screens. The app puts it under the screen, so a card covers nothing.
var dock := MarginContainer.new()

var _seen: Array = []
var _on := true
var _tip := {}
var _card: Control
var _targets: Array[Button] = []
var _marked := Rect2()
var _wait := 0.0
var _holding := false
var _button: Tap  # the race has no header to put a "?" in
var _sheet: Sheet
var _page: VBoxContainer
var _found: Array[String] = []
## "list", "all" or a topic's id.
var _showing := "list"


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dock.visible = false


func _ready() -> void:
	var kept := UiSettings.get_all()
	_on = kept.tips
	_seen = kept.tips_seen
	_button = Tap.glyph("help", "Help").then(open_guide)
	_button.visible = false
	add_child(_button)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		look()
	_place()


# --- What the app tells it ---

## A screen has just opened.
func opened() -> void:
	_holding = false  # Only ever the race's, and leaving it ends the pause.
	if is_instance_valid(_sheet):
		_sheet.close()
	look()


## The player did something, before it takes effect.
func heard(action_name: String, payload: Dictionary) -> void:
	var what := action_name + (" " + str(payload.type) if payload.has("type") else "")
	if what in _tip.get("done", []):
		_finish_tip()


## Returns true if back closed something of ours.
func handle_back() -> bool:
	if not is_instance_valid(_sheet):
		return false
	if _showing == "list":
		_sheet.close()
	else:
		_show_page("list")
	return true


## From the settings. Turning tips on starts them again from the beginning.
func set_tips(on: bool) -> void:
	_on = on
	UiSettings.remember("tips", on)
	if on:
		_show_tip({})
		_seen = []
		UiSettings.remember("tips_seen", _seen)


# --- Cards ---

## Brings the card, its marks and the race's pause up to date with the screen.
func look() -> void:
	_wait = LOOK_EVERY
	if app == null or app.screen == null:
		return
	# A panel over the screen is the player's own business: change nothing until it closes.
	if _top_sheet() == null and not is_instance_valid(_sheet):
		var tip := Tips.next(app, _seen) if _on and not muted else {}
		if tip.get("id", "") != _tip.get("id", ""):
			if not _tip.is_empty() and not _tip.get("stays", false):
				_remember(_tip.id)
			_show_tip(tip)
		elif tip != _tip:
			_show_tip(tip)
	_find_targets()
	_hold()


func _show_tip(tip: Dictionary) -> void:
	_tip = tip
	if is_instance_valid(_card):
		_card.queue_free()
	_card = null
	dock.visible = false
	if tip.is_empty():
		return
	var options: Array = tip.get("options", [])
	var inside := Ui.col([Ui.col([Ui.text(tip.title, "head"), Ui.text(tip.text, "body", Look.MUTED)], 8)], 24)
	if not options.is_empty():
		var places := Ui.row([], 16)
		for o: Dictionary in options:
			var t := Tap.words(o.title).then(func() -> void: app.go(o.screen))
			t.custom_minimum_size.x = 10
			places.add_child(t)
		inside.add_child(places)
	# The way out is always there, and one press ends them all.
	var ok := Tap.words("Got it" if options.is_empty() else "Not now", "plain" if options.is_empty() else "bare").then(_finish_tip)
	var off := Tap.words("No more tips", "bare").then(func() -> void:
		set_tips(false)
		_show_tip({})
		_hold())
	for t: Tap in [ok, off]:
		t.custom_minimum_size.x = 10
	inside.add_child(Ui.row([ok, off], 16))
	var card := Ui.panel(inside)
	var box := Look.box(Look.PANEL, Look.RADIUS, 40, 32)
	box.border_color = Look.MUTED
	box.set_border_width_all(3)
	card.add_theme_stylebox_override("panel", box)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	_card = card
	if _on_pit_wall():
		# Over the picture, so the buttons under a thumb never move.
		add_child(card)
		move_child(card, 0)
	else:
		dock.add_theme_constant_override("margin_left", 32)
		dock.add_theme_constant_override("margin_right", 32)
		dock.add_theme_constant_override("margin_top", 0)
		dock.add_theme_constant_override("margin_bottom", 24 + (0 if app.screen.above_nav else roundi(UiScreen.safe_insets(self).y)))
		dock.add_child(card)
		dock.visible = true
	_place()
	_bring_into_view.call_deferred()


func _finish_tip() -> void:
	if _tip.is_empty():
		return
	_remember(_tip.id)
	_show_tip({})
	_hold()


func _remember(id: String) -> void:
	if id not in _seen:
		_seen.append(id)
		UiSettings.remember("tips_seen", _seen)


# --- Marks round the buttons a card is about ---

func _find_targets() -> void:
	_targets.clear()
	var names: Array = _tip.get("point", [])
	if names.is_empty() or _top_sheet() != null or is_instance_valid(_sheet):
		return
	for b: Button in app.screen.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and names.any(func(n: String) -> bool: return b.accessibility_name.begins_with(n)):
			_targets.append(b)
			# Keeping what is already chosen is an answer too, but the screen has no news to give of it.
			if _tip.get("tap", false) and not b.pressed.is_connected(_marked_pressed):
				b.pressed.connect(_marked_pressed)


func _marked_pressed() -> void:
	if _tip.get("tap", false):
		_finish_tip()


## Scrolls to what the card is about, if it is off the page.
func _bring_into_view() -> void:
	for i in 2:
		await get_tree().process_frame
	if not _tip.get("scroll", true) or _tip.is_empty() or not is_instance_valid(app.screen) or not is_instance_valid(app.screen._scroll):
		return
	_find_targets()
	for b: Button in [_targets.back(), _targets.front()] if not _targets.is_empty() else []:
		if app.screen._scroll.is_ancestor_of(b):
			app.screen._scroll.ensure_control_visible(b)


func _place() -> void:
	var racing := app != null and _on_pit_wall() and app.screen is UiScreen
	var clear := racing and _top_sheet() == null and not is_instance_valid(_sheet)
	_button.visible = clear
	if racing:
		var view: Rect2 = app.screen.view_rect()
		_button.position = Vector2(view.position.x, view.get_center().y - _button.size.y / 2.0)
		if is_instance_valid(_card):
			_card.visible = clear
			_card.size = Vector2(view.size.x - 64.0, 0.0)
			# Low enough to hide the camera button behind it, rather than cut it in half.
			_card.position = Vector2(32.0, maxf(view.position.y + app.screen.strip_height() + 24.0, view.get_center().y + 96.0 - _card.size.y))
			_button.visible = false  # It would be behind the card.
	var mark := Rect2()
	for b in _targets:
		if not is_instance_valid(b) or not b.is_visible_in_tree():
			continue
		var r := b.get_global_rect()
		var scroll := app.screen._scroll
		if is_instance_valid(scroll) and scroll.is_ancestor_of(b):
			r = r.intersection(scroll.get_global_rect())
		if r.size.y > 40.0:
			mark = r if mark.size == Vector2.ZERO else mark.merge(r)
	if mark != _marked:
		_marked = mark
		queue_redraw()


func _draw() -> void:
	if _marked.size == Vector2.ZERO:
		return
	# Corner marks, because a full outline already means "chosen".
	var r := _marked.grow(14.0)
	var arm := 64.0
	for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
		var at := r.position + r.size * corner
		var inward := Vector2(1, 1) - corner * 2.0
		draw_polyline([at + Vector2(arm * inward.x, 0), at, at + Vector2(0, arm * inward.y)], Look.CREAM, 9.0)


# --- The race waits while something of ours is being read ---

func _hold() -> void:
	if not _on_pit_wall():
		return
	var reading := is_instance_valid(_sheet) or (is_instance_valid(_card) and _top_sheet() == null)
	if reading and not app.screen.data.get("paused", false):
		_holding = true
		app.screen.act("pause", {"on": true})
	elif not reading and _holding:
		_holding = false
		# The pause panel does its own waking up.
		if not is_instance_valid(app.screen._pause_sheet) or app.screen._pause_sheet.is_queued_for_deletion():
			app.screen.act("pause", {"on": false})


## A what-if replay is the race screen too.
func _on_pit_wall() -> bool:
	return app.current in ["race", "replay"]


func _top_sheet() -> Sheet:
	var top: Sheet = null
	for c in app.screen.get_children():
		if c is Sheet and not c.is_queued_for_deletion():
			top = c
	return top


# --- Explanations ---

func open_guide() -> void:
	if is_instance_valid(_sheet):
		return
	var over := _top_sheet()
	_found = Guide.find(over if over != null else app.screen, app.current)
	_page = Ui.col([], 28)
	_sheet = Sheet.open(self, _page)
	_sheet.closed.connect(func() -> void:
		_sheet = null
		_find_targets()
		_hold())
	_show_page("list")
	_find_targets()
	_hold()


func _show_page(what: String) -> void:
	_showing = what
	Ui.clear(_page)
	if Guide.TOPICS.has(what):
		var topic: Dictionary = Guide.TOPICS[what]
		_page.add_child(Ui.text(topic.title, "title"))
		_page.add_child(Ui.text(topic.text))
		_page.add_child(_after_press(Tap.words("Back to the list"), "list"))
	else:
		_page.add_child(Ui.text("What do you want explained?" if what == "list" else "Everything explained", "title"))
		if what == "list" and Guide.ABOUT.has(app.current):
			_page.add_child(Ui.text(Guide.ABOUT[app.current], "body", Look.MUTED))
		_page.add_child(_list(what == "all"))
		_page.add_child(_after_press(Tap.words("Show everything"), "all") if what == "list" else _after_press(Tap.words("Only this screen"), "list"))
	_page.add_child(Tap.words("Close", "main").then(func() -> void: _sheet.close()))


func _list(all: bool) -> Control:
	var rows := Ui.col([], 0)
	if all:
		for group in Guide.GROUPS:
			rows.add_child(Ui.pad(Ui.text(group, "strong"), 0, 40, 0, 12))
			for id in Guide.in_group(group):
				_add_topic(rows, id)
	else:
		for id in _found:
			_add_topic(rows, id)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.scroll_deadzone = 24
	scroll.add_child(rows)
	scroll.custom_minimum_size.y = minf(rows.get_combined_minimum_size().y, LIST_TALL)
	return scroll


func _add_topic(rows: VBoxContainer, id: String) -> void:
	rows.add_child(Ui.rule())
	var line := Ui.row([Ui.text(Guide.TOPICS[id].title, "button"), Ui.icon("next", 60, Look.MUTED)])
	rows.add_child(_after_press(Tap.make(line, "bare", Guide.TOPICS[id].title), id))


## Changing the page frees the button being pressed, so wait until the press is over.
func _after_press(tap: Tap, page: String) -> Tap:
	return tap.then(func() -> void: _show_page.call_deferred(page))
