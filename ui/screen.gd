class_name UiScreen
extends Control
## What every screen shares. A screen is given everything it shows through
## show_data() and reports what the player did through `action`. It never reads
## the game's rules. See docs/UI.md.

signal action(name: String, payload: Dictionary)

## Set by the pictures and tests to stand in for a phone's camera and gesture bar.
static var pretend_insets := Vector2(-1, -1)

var data := {}
## True when the app shows its navigation bar under this screen.
var above_nav := false

var _root: VBoxContainer
var _scroll: ScrollContainer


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


func go(screen: String) -> void:
	act("go", {"screen": screen})


## Title at the top. right: optional control, such as the money.
func header(title: String, back := false, right: Control = null) -> void:
	var r := Ui.row([], 8)
	r.custom_minimum_size.y = Look.TAP
	if back:
		var tap := Tap.glyph("back", "Back").then(func() -> void: act("back"))
		tap.sound = ""  # The app plays the back sound, for this and Android's back gesture alike.
		r.add_child(tap)
	var t := Ui.text(title, "title")
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(t)
	if right != null:
		right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		r.add_child(right)
	var top := roundi(safe_insets(self).x)
	_root.add_child(Ui.pad(r, 16 if back else Look.MARGIN, top + 24, Look.MARGIN, 8))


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


func open_sheet(inside: Control) -> Sheet:
	return Sheet.open(self, inside)


## Returns true if back closed something on this screen.
func handle_back() -> bool:
	for c in get_children():
		if c is Sheet and not c.is_queued_for_deletion():
			c.close()
			return true
	return false
