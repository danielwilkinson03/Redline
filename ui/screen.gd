class_name UiScreen
extends Control
## What every screen shares. A screen is given everything it shows through
## show_data() and reports what the player did through `action`. It never reads
## the game's rules. See docs/UI.md.

signal action(name: String, payload: Dictionary)

## Set by the pictures and tests to stand in for a phone's camera and gesture bar.
static var pretend_insets := Vector2(-1, -1)

var data := {}
## True when this screen was opened from the home hub, so its bottom bar leads back there.
var from_home := false
## False for screens that paint their own background.
var backdrop := true

var _root: VBoxContainer
var _scroll: ScrollContainer
var _times_shown := 0
var _has_back := false
var _has_bar := false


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
	_has_back = from_home
	_has_bar = false
	if backdrop:
		add_child(Backdrop.new())
	_root = VBoxContainer.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_theme_constant_override("separation", 0)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	build()
	if _has_back and not _has_bar:
		footer([])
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


## The title, with help on the left. back: puts Back in the bottom bar. strip: something the
## full width of the screen under the title, such as balance(). corner: a button on the right.
func header(title: String, back := false, strip: Control = null, corner: Control = null) -> void:
	_has_back = _has_back or back
	var t := Ui.text(title, "title")
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var r := Ui.row([
		Tap.glyph("help", "Help").then(func() -> void: act("help")), t,
		corner if corner != null else Ui.space(0, Look.TAP),
	], 8)
	r.custom_minimum_size.y = Look.TAP
	_root.add_child(Ui.pad(r, 24, roundi(safe_insets(self).x) + 8, 24, 8))
	if strip != null:
		_root.add_child(strip)
		_root.add_child(Ui.space(24))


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


## Pinned under the page, in thumb reach. The last thing given, if it is a button, becomes the
## bottom bar: the screen's one main decision, with Back beside it.
func footer(children: Array) -> void:
	_has_bar = true
	var rest := children.duplicate()
	var main: Tap = rest.pop_back() if not rest.is_empty() and rest[-1] is Tap else null
	if not rest.is_empty():
		_root.add_child(Ui.rule())
		_root.add_child(Ui.pad(Ui.col(rest, 20), Look.MARGIN, 32, Look.MARGIN, 32))
	_root.add_child(ActionBar.make(main, _go_back if _has_back else Callable(), roundi(safe_insets(self).y)))


func _go_back() -> void:
	act("back")


## The strip with the team's money, for under the title.
func balance(amount: float) -> MoneyBar:
	return MoneyBar.make(amount, data.get("a_month"))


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
