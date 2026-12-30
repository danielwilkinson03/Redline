extends TestCase
## The screens make the right sound at the right moment.

const Refusing := preload("res://tests/audio/refusing_connector.gd")

var app: UiApp
var sound: Node


func before_each() -> void:
	await tree.process_frame
	sound = tree.root.get_node("Sound")
	Look.reduce_motion = true
	app = UiApp.new()
	tree.root.add_child(app)
	await tree.process_frame
	_hush()


func after_each() -> void:
	app.free()
	sound.play_music(&"")
	_hush()
	Look.reduce_motion = false


func test_music_follows_the_screens() -> void:
	for step: Array in [["menu", &"menu"], ["home", &"menu"], ["prep", &"weekend"], ["qualifying", &"weekend"], ["race", &"race"], ["home", &"menu"]]:
		app.go(step[0])
		check_equal(sound.current_music(), step[1], step[0])


func test_debrief_music_depends_on_the_result() -> void:
	app.go("debrief")
	check_equal(sound.current_music(), &"result")
	check(UiApp._won({"cars": [{"status": "finished", "position": 4}, {"status": "finished", "position": 1.0}]}), "a win was missed")
	check(not UiApp._won({"cars": [{"status": "out", "position": 1}]}), "a car that stopped cannot win")
	check(not UiApp._won({}), "no cars is not a win")


func test_back_sounds_once() -> void:
	app.go("settings")
	_press("Back")
	check_equal(_heard(), ["ui_back"])


func test_switch_and_buttons() -> void:
	app.go("settings")
	var settings_path := UiSettings.path
	UiSettings.path = "user://test_screen_sounds.cfg"
	_press("Less motion")
	check_equal(_heard(), ["ui_toggle"])
	DirAccess.remove_absolute(UiSettings.path)
	UiSettings.path = settings_path


func test_decisions_have_their_own_sounds() -> void:
	app.go("sponsors")
	_press_when_asked("sign_sponsor")
	check_equal(_heard(), ["ui_money"])
	_hush()
	app.screen.act("build_part", {"id": "made_up"})
	check_equal(_heard(), ["ui_upgrade"])


func test_refusal_replaces_the_money_sound() -> void:
	app.go("sponsors")
	app.connector = Refusing.new()
	_press_when_asked("sign_sponsor")
	check_equal(_heard(), ["ui_error"])


func test_main_button_confirms() -> void:
	var tap := Tap.words("Made up", "main")
	app.add_child(tap)
	tap.button.pressed.emit()
	check_equal(_heard(), ["ui_confirm"])


## Presses a main button that asks the app for this decision, as the real ones do.
func _press_when_asked(decision: String) -> void:
	var tap := Tap.words("Made up", "main").then(func() -> void: app.screen.act(decision, {"id": "made_up"}))
	app.screen.add_child(tap)
	tap.button.pressed.emit()


func _heard() -> Array:
	return sound._players.filter(func(p: AudioStreamPlayer) -> bool: return p.playing) \
			.map(func(p: AudioStreamPlayer) -> String: return p.stream.resource_path.get_file().get_basename())


func _hush() -> void:
	for player: AudioStreamPlayer in sound._players:
		player.stop()


func _press(spoken: String) -> void:
	for button: Button in app.screen.find_children("*", "Button", true, false):
		if button.accessibility_name.begins_with(spoken):
			button.pressed.emit()
			return
	check(false, "no button called %s" % spoken)
