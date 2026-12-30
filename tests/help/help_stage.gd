extends Control
## Shows the help for new players over a real first week or race weekend, for a picture.

@export_enum("home", "car", "car_way", "sponsors", "drivers", "next_week", "track", "cars", "plan", "qualifying", "race", "call", "debrief") var moment := "home"
## Open the "?" list, and then one of its topics.
@export var guide := false
@export var topic := ""
## Open the pit stop panel first.
@export var pit := false
@export var text_scale := 1.0

const Game := preload("res://ui/connect/game.gd")
const ROOT := "user://help_pictures"

var _app := UiApp.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiScreen.pretend_insets = UiStage.INSETS
	UiSettings.path = "user://settings_help_pictures.cfg"
	DirAccess.remove_absolute(UiSettings.path)
	Game.root = ROOT
	Game.fixed_seed = 7
	SaveStore.new(ROOT).erase(Game.SLOT)
	HelpLayer.muted = false
	add_child(_app)
	Look.reduce_motion = true
	Look.text_scale = text_scale
	_app.game.start_career("copper_finch")
	if moment in ["home", "car", "sponsors", "drivers"]:
		_app.go(moment)
	elif moment == "car_way":
		_app.go("car")
		_app.screen._pick = "power"
		_app.screen.refresh()
	elif moment == "next_week":
		UiSettings.remember("tips_seen", ["first_week"])
		_app.help._seen = ["first_week"]
		_app.go("home")
	else:
		_weekend()
	if pit:
		_app.help._seen = ["race_pace"]
		_app.help.look()
		_app.screen._open_pit()
	if guide:
		_app.help.open_guide()
	if topic != "":
		_app.help._show_page(topic)


func _weekend() -> void:
	while _app.game.session.career.phase == Career.MANAGE:
		_app.game.next_week()
	_app.go("prep")
	if moment in ["track", "cars", "plan"]:
		_app.screen._to(moment)
		return
	_app.go("qualifying")
	if moment == "qualifying":
		return
	var cars: Array = _app.screen.data.cars
	_app.screen.act("start_qualifying", {"windows": {cars[0].car_id: "late", cars[1].car_id: "middle"}})
	_app.go("race")
	if moment != "race":
		_app.help._seen = ["race_pace"]
	# Run without the 3D race, which then opens on the moment wanted.
	for i in 9000:
		_app.connector.step(0.1)
		if moment == "race" and _app.game.session.live.t >= 30.0:
			break
		var call_: Variant = _app.screen.data.call
		if call_ != null:
			if moment == "call":
				break
			_app.screen.act("call", {"id": call_.id, "option": call_.options[0].id, "car_id": call_.car_id})
		if _app.screen.data.state.phase == "finished":
			break
	if moment == "debrief":
		_app.screen.act("race_done")
		_app.go("debrief")
		return
	_app.connector.away_ms = 1 << 40  # Drawing without a graphics chip takes seconds a frame.
	_app.connector._open_view()
	if is_instance_valid(_app.screen._pause_sheet):
		_app.screen._pause_sheet.close()


func _exit_tree() -> void:
	_app.game.save_now()
	SaveStore.new(ROOT).erase(Game.SLOT)
	Game.root = "user://saves"
	Game.fixed_seed = -1
	HelpLayer.muted = true
	DirAccess.remove_absolute(UiSettings.path)
	UiSettings.path = "user://settings.cfg"
	UiScreen.pretend_insets = Vector2(-1, -1)
	Look.reduce_motion = false
	Look.text_scale = 1.0
