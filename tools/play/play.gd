extends SceneTree
## Plays the real app a step at a time, by touching the screen where its buttons are.
## Used by tools/play.sh, which says what can be asked.
##
## Reads commands from a file, one per line, and adds what happened to another:
##   PLAY_IN and PLAY_OUT name the files, PLAY_NAME the game, so each keeps its own saves.

const Game := preload("res://ui/connect/game.gd")
const SIZE := Vector2i(1280, 2856)
## Space for the phone's camera and gesture bar.
const PHONE_INSETS := Vector2(150, 60)

var _in := OS.get_environment("PLAY_IN")
var _out := OS.get_environment("PLAY_OUT")
var _done := 0
var _app: UiApp
var _log := ErrorLog.new()


func _initialize() -> void:
	OS.add_logger(_log)
	root.size = SIZE
	var name := OS.get_environment("PLAY_NAME")
	Game.root = "user://play_%s" % name
	UiSettings.path = "user://play_%s.cfg" % name
	if OS.get_environment("PLAY_SEED") != "":
		Game.fixed_seed = OS.get_environment("PLAY_SEED").to_int()
	UiScreen.pretend_insets = PHONE_INSETS
	_loop()


func _open() -> void:
	if _app != null:
		_app.free()
	_app = UiApp.new()
	root.add_child(_app)
	await _frames(4)


func _loop() -> void:
	await process_frame
	await _open()
	_say("ready")
	while true:
		await process_frame
		# Drawing without a graphics chip is slow enough to look like the phone being put away.
		if _app.connector != null and "away_ms" in _app.connector:
			_app.connector.away_ms = 1 << 40
		var lines := FileAccess.get_file_as_string(_in).split("\n", false)
		while _done < lines.size():
			var line := lines[_done]
			_done += 1
			_say("> " + line)
			if line == "quit":
				_app.game.save_now()
				quit()
				return
			await _do(line)
			for problem: String in _log.take():
				_say("  ERROR " + problem)
			_say("done %d" % _done)


func _say(words: String) -> void:
	var f := FileAccess.open(_out, FileAccess.READ_WRITE)
	f.seek_end()
	f.store_line(words)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _do(line: String) -> void:
	var word := line.get_slice(" ", 0)
	var rest := line.substr(word.length() + 1).strip_edges()
	match word:
		"tap":
			await _tap(rest)
		"back":
			_app.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
			await _frames(6)
		"see":
			_see()
		"shot":
			await _frames(6)
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png(rest)
		"scroll":
			if _app.screen._scroll != null:
				_app.screen._scroll.scroll_vertical += rest.to_int()
			await _frames(3)
		"wait":
			await create_timer(rest.to_float()).timeout
		"run":
			_run(rest)
			await _frames(3)
		"type":
			for box: LineEdit in _app.find_children("*", "LineEdit", true, false):
				if box.is_visible_in_tree():
					box.grab_focus()
					box.clear()
					for letter in rest:
						var key := InputEventKey.new()
						key.unicode = letter.unicode_at(0)
						key.pressed = true
						root.push_input(key)
			await _frames(3)
		"reopen":
			# As if Android had ended the game without a word: whatever was saved is all there is.
			await _open()
		"week":
			await _weeks(rest.to_int())
		"eval":
			var e := Expression.new()
			if e.parse(rest, ["app", "career", "team", "game"]) != OK:
				_say("  " + e.get_error_text())
			else:
				var s: GameSession = _app.game.session
				_say("  %s" % [e.execute([_app, s.career if s else null, s.team if s else null, _app.game], self)])
		_:
			_say("  don't know " + word)


## Everything readable on screen, from top to bottom. Buttons are in [brackets].
func _see() -> void:
	_say("  -- %s --" % _app.current)
	_list(_app, false)


func _list(n: Node, inside_button: bool) -> void:
	for c in n.get_children():
		if c is Control and not c.is_visible_in_tree():
			continue
		if c is Tap:
			var words: Array = c.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree()).map(func(l: Label) -> String: return l.text)
			_say("  [%s]%s%s %s" % [c.button.accessibility_name, " (off)" if c.button.disabled else "", " (chosen)" if c.kind == "chosen" else "", " | ".join(words)])
			continue
		if c is LineEdit:
			_say("  typed: \"%s\"" % c.text)
		if c is Label and c.text != "" and not inside_button:
			_say("  " + c.text.replace("\n", "\n  "))
		_list(c, inside_button)


## Touches the middle of the last button whose name starts this way. "2:Name" takes the second.
func _tap(name: String) -> void:
	await _frames(2)
	var which := -1
	if name.length() > 2 and name[1] == ":" and name[0].is_valid_int():
		which = name[0].to_int() - 1
		name = name.substr(2)
	var found: Array[Button] = []
	for b: Button in _app.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.accessibility_name.begins_with(name):
			found.append(b)
	if found.is_empty():
		_say("  NO BUTTON called %s on %s" % [name, _app.current])
		return
	if which >= found.size():
		_say("  only %d buttons called %s" % [found.size(), name])
		return
	var b := found[which]
	if b.disabled:
		_say("  %s is switched off" % name)
	var p := b.get_parent()
	while p != null and not p is ScrollContainer:
		p = p.get_parent()
	if p != null:
		p.ensure_control_visible(b)
		await _frames(3)
	var hit := [false]
	var heard := func() -> void: hit[0] = true
	b.pressed.connect(heard)
	var at := b.get_global_rect().get_center()
	for down in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = down
		e.position = at
		e.global_position = at
		root.push_input(e, true)
		await _frames(1)
	if is_instance_valid(b) and b.pressed.is_connected(heard):
		b.pressed.disconnect(heard)
	if not hit[0] and not (is_instance_valid(b) and b.disabled):
		_say("  BLOCKED: touching %s at %s did nothing" % [name, at])
	await _frames(5)


## "run 30": that many seconds of the race on screen. "run call": until a question or the end,
## "run end": to the end, answering with the first option.
func _run(how: String) -> void:
	var c := _app.connector
	if c == null or not c.has_method("step"):
		_say("  no race on this screen")
		return
	if _app.screen.data.get("paused", false):
		_say("  the race is paused, by the pause panel or a card. Close that first")
		return
	c.away_ms = 1 << 40  # Running on takes a while, and must not look like the phone being put away.
	var steps := how.to_int() * 10 if how.is_valid_int() else 20000
	var heard := ""
	for i in steps:
		c.step(0.1)
		var radio: Variant = _app.screen.data.radio
		if radio != null and str(radio.text) != heard:
			heard = radio.text
			_say("  %d:%02d radio: %s" % [int(c._sim.t) / 60, int(c._sim.t) % 60, heard])
		if _app.screen.data.state.phase == "finished":
			_say("  finished: %s" % _app.screen.data.finish)
			return
		var call_: Variant = _app.screen.data.get("call")
		if call_ != null and how == "call":
			_say("  %d:%02d lap %d call: %s / %s" % [int(c._sim.t) / 60, int(c._sim.t) % 60, _app.screen.data.state.lap, call_.text, call_.options.map(func(o: Dictionary) -> String: return "%s (%s)" % [o.title, o.note])])
			return
		if call_ != null and how == "end":
			_say("  lap %d call: %s -> %s" % [_app.screen.data.state.lap, call_.text, call_.options[0].title])
			_app.screen.act("call", {"id": call_.id, "option": call_.options[0].id, "car_id": call_.car_id})
	if not how.is_valid_int():
		_say("  the race never got there")


## Lets weeks pass from the home screen, settling any race from the ratings.
func _weeks(n: int) -> void:
	if _app.game.session == null or _app.game.session.live != null:
		_say("  no career is open, or its race is under way: finish that first")
		return
	for i in n:
		var career: Career = _app.game.session.career
		if career.phase == Career.RACE:
			var setup := career.race_setup(_app.game.session.team)
			var result := QuickRace.run(career.due_race(), setup.entries, setup.laps, str(setup.seed))
			career.finish_race(result, _app.game.session.team)
			_app.game.save()
		if career.phase != Career.MANAGE:
			break
		_app.game.next_week()
	_app.go("home")
	if _app.current == "home":
		_app.refresh()
	await _frames(3)
