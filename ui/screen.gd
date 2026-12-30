class_name UiScreen
extends Control
## What every screen shares. A screen is given everything it shows through
## show_data() and reports what the player did through `action`. It never reads
## the game's rules. See docs/UI.md.

const TEAM_TABS := [{"id": "staff", "title": "Staff"}, {"id": "base", "title": "Base"}, {"id": "sponsors", "title": "Sponsors"}, {"id": "money", "title": "Money"}]

signal action(name: String, payload: Dictionary)

## Set by the pictures and tests to stand in for a phone's camera and gesture bar.
static var pretend_insets := Vector2(-1, -1)

var data := {}
## True when the app shows its navigation bar under this screen.
var above_nav := false

var _root: VBoxContainer
var _scroll: ScrollContainer
var _times_shown := 0


## Space the phone keeps at the top (x) and bottom (y).
static func safe_insets(node: Node) -> Vector2:
	if pretend_insets.x >= 0.0:
		return pretend_insets
	if not OS.has_feature("mobile") or not node.is_inside_tree():
		return Vector2.ZERO
	var window := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	if window.y <= 0.0 or safe.size.y <= 0.0:
		return Vector2.ZERO
	var zoom := node.get_viewport().get_visible_rect().size.y / window.y
	return Vector2(maxf(safe.position.y, 0.0), maxf(window.y - safe.end.y, 0.0)) * zoom


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _ready() -> void:
	if not data.is_empty():
		_show()


## Replaces what the screen shows. Safe to call before or after it is on screen.
func show_data(new_data: Dictionary) -> void:
	data = new_data
	if is_node_ready():
		_show()


func _show() -> void:
	_times_shown += 1
	var at := _scroll.scroll_vertical if is_instance_valid(_scroll) else 0
	Ui.clear(self)
	_scroll = null
	_root = VBoxContainer.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_theme_constant_override("separation", 0)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	build()
	if at > 0 and _scroll != null:
		# The new page has no height until it has been laid out.
		await get_tree().process_frame
		if is_instance_valid(_scroll):
			_scroll.scroll_vertical = at


## Screens override this and add their parts from top to bottom.
func build() -> void:
	pass


## Rebuilds from inside a button press, once that press is finished.
func refresh() -> void:
	_show.call_deferred()


func act(action_name: String, payload := {}) -> void:
	action.emit(action_name, payload)


## For a decision that spends something: announces it, then redraws unless the app already did,
## so the button can't be pressed twice and any message the app opened stays up.
func decide(action_name: String, payload := {}) -> void:
	var before := _times_shown
	act(action_name, payload)
	if _times_shown == before:
		refresh()


func go(screen: String) -> void:
	act("go", {"screen": screen})


## Title at the top. right: optional control, such as the money.
func header(title: String, back := false, right: Control = null) -> void:
	var r := Ui.row([], 8)
	r.custom_minimum_size.y = Look.TAP
	if back:
		r.add_child(Tap.glyph("back", "Back").then(func() -> void: act("back")))
	var t := Ui.text(title, "title")
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(t)
	if right != null:
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(right)
	r.add_child(Tap.glyph("help", "Help").then(func() -> void: act("help")))
	var top := roundi(safe_insets(self).x)
	_root.add_child(Ui.pad(r, 16 if back else Look.MARGIN, top + 24, 24, 8))


func fixed(child: Control, top := 0, bottom := 24) -> void:
	_root.add_child(Ui.pad(child, Look.MARGIN, top, Look.MARGIN, bottom))


## The scrolling middle. Returns the column to add to.
func page(gap := 48) -> VBoxContainer:
	_scroll = ScrollContainer.new()
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_scroll.scroll_deadzone = 24
	var c := Ui.col([], gap)
	var padded := Ui.pad(c, Look.MARGIN, 24, Look.MARGIN, 72)
	_scroll.add_child(padded)
	_root.add_child(_scroll)
	return c


## Pinned under the page, in thumb reach: the screen's one main decision.
func footer(children: Array) -> void:
	var under := 32 if above_nav else 40 + roundi(safe_insets(self).y)
	_root.add_child(Ui.rule())
	_root.add_child(Ui.pad(Ui.col(children, 20), Look.MARGIN, 32, Look.MARGIN, under))


## The header and tabs shared by the four screens under Team.
func team_header(current: String) -> void:
	header("Team", false, balance(data.money))
	var t := Tabs.make(TEAM_TABS, current)
	t.picked.connect(go)
	fixed(t)


## The team's money, for the top right corner.
func balance(amount: float) -> Label:
	return Ui.text(Look.money(amount), "num", Look.LIMIT if amount < 0 else Look.CREAM, false)


## What a choice does to the team's money. effect: {now, expected, before}, where `expected`
## is the likely balance at the end of the season and `before` is that without the choice.
func money_effect(effect: Dictionary) -> Control:
	# Spending is normal, so it is only bad news when the season would end in debt.
	var tone := 0.0
	if effect.expected < 0:
		tone = -1.0
	elif effect.expected > effect.before:
		tone = 1.0
	return Ui.col([
		Ui.fact("Money left after this", Look.money(effect.now), Look.LIMIT if effect.now < 0 else Look.CREAM),
		Ui.shift("Likely at season's end", Look.money(effect.before), Look.money(effect.expected), tone),
	], 12)


## A short message with one button, such as why something can't be done.
func tell(title: String, words: String) -> void:
	var s := [null]
	s[0] = open_sheet(Ui.col([Ui.text(title, "head"), Ui.text(words, "body", Look.MUTED),
		Tap.words("OK", "main").then(func() -> void: s[0].close())], 32))


func open_sheet(inside: Control) -> Sheet:
	return Sheet.open(self, inside)


## Returns true if back closed something on this screen.
func handle_back() -> bool:
	for c in get_children():
		if c is Sheet and not c.is_queued_for_deletion():
			c.close()
			return true
	return false
