class_name UiApp
extends Control
## The main scene: shows one screen at a time and moves between them.

## Screen id: true for the places the home hub leads to, whose Back always returns there.
const SCREENS := {
	"menu": false,
	"home": false,
	"drivers": true,
	"car": true,
	"staff": true,
	"base": true,
	"sponsors": true,
	"money": true,
	"mail": true,
	"calendar": true,
	"standings": true,
	"event": false,
	"prep": false,
	"qualifying": false,
	"race": false,
	"debrief": false,
	"what_if": false,
	"replay": false,
	"settings": false,
	"new_career": false,
	"season_end": false,
	"job_offers": false,
}

## The music for each screen; see assets/audio/sound.gd.
const MUSIC := {"prep": "weekend", "qualifying": "weekend", "settings": "", "race": "race", "replay": "race", "debrief": "", "what_if": "", "season_end": ""}

## Sounds for decisions that spend money or start work, in place of the button's own.
const ACTION_SOUNDS := {
	"sign_sponsor": "ui_money", "hire_staff": "ui_money", "renew_staff": "ui_money", "make_offer": "ui_money",
	"release_driver": "ui_money", "join_academy": "ui_money", "take_loan": "ui_money",
	"build_part": "ui_upgrade", "expand_building": "ui_upgrade", "enter_event": "ui_money", "fit_part": "ui_upgrade",
}

var game: UiGame
var current := ""
var screen: UiScreen
var connector: UiConnector

var _history: Array[String] = []
var _host := Control.new()
var _sample_note := MarginContainer.new()
var help := HelpLayer.new()


static func new_screen(id: String) -> UiScreen:
	var made: UiScreen = load("res://ui/screens/%s.gd" % id).new()
	made.from_home = SCREENS[id]
	return made


static func sample(id: String) -> Dictionary:
	return load("res://ui/sample/%s.gd" % id).get_data()


func _ready() -> void:
	UiSettings.apply()
	get_tree().quit_on_go_back = false
	get_tree().auto_accept_quit = false
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = Look.NIGHT
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	var stack := VBoxContainer.new()
	stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stack.add_theme_constant_override("separation", 0)
	add_child(stack)
	_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_host.clip_contents = true
	stack.add_child(_host)
	var note := Ui.text("Still being built: this screen shows made-up data.", "small", Look.MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sample_note.add_child(Ui.pad(note, Look.MARGIN, 16, Look.MARGIN, 16 + roundi(UiScreen.safe_insets(self).y)))
	_sample_note.visible = false
	stack.add_child(_sample_note)
	stack.add_child(help.dock)
	help.app = self
	add_child(help)
	if ResourceLoader.exists("res://ui/connect/game.gd"):
		game = load("res://ui/connect/game.gd").new()
		game.app = self
		game.opened()
	if current == "":
		go("menu")


## view: the part of the screen to open at, such as "academy" on the drivers screen.
func go(id: String, view := "") -> void:
	if not SCREENS.has(id):
		push_error("No screen called %s" % id)
		return
	if _route(id) == current:
		return
	if _route(id) == "menu":
		id = "menu"
	# These are places, not steps: back from any of them leads home, then out.
	if id == "home":
		_history.assign(["menu"])
	elif SCREENS[id]:
		_history.assign(["menu", "home"])
	elif id == "menu":
		_history.clear()
	elif id == "debrief":
		# The race is over, so back must not reopen it.
		_history.assign(["menu"])
	elif id in _history:
		# Going round between two screens, such as the grid and the plan, is going back.
		_history.resize(_history.find(id))
	elif current != "":
		_history.append(current)
	_open(id, view)


func back() -> void:
	UiSound.play("ui_back")
	if help.handle_back():
		return
	if screen != null and screen.handle_back():
		return
	if _history.is_empty():
		_leave()
		return
	_open(_history.pop_back())


## Shows the current screen again with fresh data.
func refresh() -> void:
	var data := connector.get_data() if connector != null else sample(current)
	if connector != null and game != null and game.session != null:
		Look.accent = game.color()
		if data.has("money"):
			data.a_month = game.money_a_month()
	else:
		Look.accent = Look.col(SampleWorld.COLOR)
	screen.show_data(data)


## Home gives way to the season's end or job offers when one of those is due.
func _route(id: String) -> String:
	return game.route(id) if game != null else id


func _open(asked: String, view := "") -> void:
	var id := _route(asked)
	if connector != null:
		connector.closing()
	if game != null:
		game.entering(id)
	var old := screen
	current = id
	connector = null
	var next := new_screen(id)
	screen = next
	if view != "":
		next.set("_view", view)
	_host.add_child(next)
	var piece: String = MUSIC.get(id, "menu")
	if piece != "":
		UiSound.music(piece)
	var path := "res://ui/connect/%s.gd" % id
	if ResourceLoader.exists(path):
		var found: UiConnector = load(path).new()
		if not found.needs_career() or (game != null and game.session != null):
			connector = found
			connector.app = self
			connector.screen = next
	# In a real career, never pass sample data off as real.
	_sample_note.visible = connector == null and game != null and game.session != null
	next.action.connect(_on_action.bind(next))
	refresh()
	help.opened()
	if id == "debrief":
		UiSound.music("win" if _won(next.data) else "result")
	elif id == "season_end":
		UiSound.music("win" if next.data.good else "result")
	if old != null:
		old.queue_free()
	if not Look.reduce_motion:
		next.modulate.a = 0.0
		next.create_tween().tween_property(next, "modulate:a", 1.0, 0.12)


static func _won(debrief: Dictionary) -> bool:
	return debrief.get("cars", []).any(func(car: Dictionary) -> bool:
		return car.status == "finished" and int(car.position) == 1)


func _on_action(action_name: String, payload: Dictionary, from: UiScreen) -> void:
	if from != screen:
		return
	help.heard(action_name, payload)
	var handled := false
	var refused := false
	if connector != null:
		var asked := connector  # on_action may move to another screen
		asked.refused = false
		handled = asked.on_action(action_name, payload)
		refused = asked.refused
	if refused:
		UiSound.play("ui_error")
	elif ACTION_SOUNDS.has(action_name):
		UiSound.play(ACTION_SOUNDS[action_name])
	if handled:
		return
	match action_name:
		"go":
			go(payload.screen, payload.get("view", ""))
		"back":
			back()
		"text_size":
			UiSettings.put("text_scale", payload.value)
			refresh.call_deferred()
		"reduce_motion", "slow_for_calls":
			UiSettings.put(action_name, payload.on)
		"tips":
			help.set_tips(payload.on)
		"help":
			help.open_guide()
		"volume":
			UiSound.set_volume(payload.which, payload.value)
		# These three are only reached with sample data.
		"continue_career":
			go("home")
		"new_career":
			go("new_career")
		"next_step", "quick_race":
			go("prep")
		"start_qualifying":
			# Only reached while qualifying shows sample data.
			screen.show_data.call_deferred(load("res://ui/sample/qualifying.gd").get_results())
		"smoothness_test":
			_save()
			get_tree().change_scene_to_file("res://perf/smoothness_test.tscn")


func _exit_tree() -> void:
	# A race can start a background save in the moment after _leave().
	if game != null:
		game.finish_saving()
	# Whatever follows, such as the smoothness test, gets the normal back button.
	get_tree().quit_on_go_back = true
	get_tree().auto_accept_quit = true


func _process(delta: float) -> void:
	if connector != null:
		connector.tick(delta)


func _save() -> void:
	if game != null:
		game.save_now()


func _leave() -> void:
	_save()
	get_tree().quit()


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_WM_GO_BACK_REQUEST:
			_save()
			back()
		NOTIFICATION_WM_CLOSE_REQUEST:
			_leave()
		NOTIFICATION_APPLICATION_PAUSED:
			_save()
