class_name HelpCase
extends TestCase
## What the tests of help for new players share: the real app with its cards turned on.

const PHONE := Vector2i(1280, 2856)
const Game := preload("res://ui/connect/game.gd")
const ROOT := "user://test_help"
var _frame: SubViewport
var _app: UiApp


func before_each() -> void:
	UiScreen.pretend_insets = UiStage.INSETS
	Look.reduce_motion = true
	UiSettings.path = "user://settings_help.cfg"
	DirAccess.remove_absolute(UiSettings.path)
	Game.root = ROOT
	Game.fixed_seed = 5
	SaveStore.new(ROOT).erase(Game.SLOT)
	HelpLayer.muted = false
	_frame = SubViewport.new()
	_frame.size = PHONE
	tree.root.add_child(_frame)
	await tree.process_frame  # Nothing is ready before the very first frame.
	_open_app()


func after_each() -> void:
	_app.game.save_now()  # Waits for any save still being written.
	_frame.queue_free()
	await tree.process_frame
	SaveStore.new(ROOT).erase(Game.SLOT)
	Game.root = "user://saves"
	Game.fixed_seed = -1
	HelpLayer.muted = true
	UiScreen.pretend_insets = Vector2(-1, -1)
	Look.reduce_motion = false
	Look.text_scale = 1.0
	DirAccess.remove_absolute(UiSettings.path)
	UiSettings.path = "user://settings.cfg"


# --- Helpers ---

func _open_app() -> void:
	if _app != null:
		_app.game.save_now()
		_app.free()
	_app = UiApp.new()
	_frame.add_child(_app)
	Look.reduce_motion = true


func _to_the_race_week() -> void:
	_app.game.start_career("copper_finch")
	while _app.game.session.career.phase == Career.MANAGE:
		_app.game.next_week()
	await _settle()


func _start_race() -> void:
	await _to_the_race_week()
	_app.go("prep")
	_app.go("qualifying")
	var cars: Array = _app.screen.data.cars
	_app.screen.act("start_qualifying", {"windows": {cars[0].car_id: "late", cars[1].car_id: "middle"}})
	await _settle()
	_app.go("race")
	await _settle()  # The 3D race opens on the first frames, and later would pause the race.


## Runs the race without drawing it, as if this many seconds passed.
func _run(seconds: float) -> void:
	for i in roundi(seconds * 10.0):
		_app.connector.step(0.1)
		if i % 2 == 0:
			_look()
	_look()


func _look() -> void:
	_app.help.look()


func _tip() -> String:
	return _app.help._tip.get("id", "")


func _settle() -> void:
	for i in 3:
		await tree.process_frame


func _press(spoken: String, inside: Node = null) -> void:
	await _settle()
	# Panels lie over the screen, so the last match is the one in front.
	var match_: Button = null
	for b: Button in (inside if inside != null else _app).find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and not b.disabled and b.accessibility_name.begins_with(spoken) and not b.is_queued_for_deletion():
			match_ = b
	check(match_ != null, "no button called %s on %s" % [spoken, _app.current])
	if match_ != null:
		match_.pressed.emit()
	await _settle()
	_look()


func _press_card(spoken: String) -> void:
	await _settle()
	check(is_instance_valid(_app.help._card), "no card on %s" % _app.current)
	if is_instance_valid(_app.help._card):
		await _press(spoken, _app.help._card)


func _has(spoken: String) -> bool:
	return _app.find_children("*", "Button", true, false).any(func(b: Button) -> bool:
		return b.is_visible_in_tree() and b.accessibility_name.begins_with(spoken))


func _labels() -> Array:
	return _app.find_children("*", "Label", true, false).filter(func(l: Label) -> bool: return l.is_visible_in_tree()).map(func(l: Label) -> String: return l.text)
