extends Control
## Shows a real race weekend, stopped at one moment, for a picture.

@export_enum("prep", "practice", "cars", "plan", "qualifying", "grid", "race", "call", "driver", "results", "debrief", "what_if", "replay", "compare") var moment := "prep"
## Which page of the results to show, from 0.
@export var page := 0
## Which made-up career to use, so a picture can be of a race worth seeing.
@export var career_seed := 5
## Race seconds to run before the picture.
@export var seconds := 100.0

var _app := UiApp.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiScreen.pretend_insets = UiStage.INSETS
	var game := WeekendGame.make(career_seed)
	_app.current = "stage"
	add_child(_app)
	Look.reduce_motion = true
	_app.game = game
	game.app = _app
	_app.go("prep")
	if moment == "practice":
		_app.screen._scroll.set_deferred.call_deferred("scroll_vertical", 9999)
		return
	if moment in ["cars", "plan"]:
		_app.screen._to(moment)
	if moment in ["prep", "cars", "plan"]:
		return
	_app.go("qualifying")
	if moment == "qualifying":
		return
	var cars: Array = _app.screen.data.cars
	_app.screen.act("start_qualifying", {"windows": {cars[0].car_id: "late", cars[1].car_id: "middle"}})
	if moment == "grid":
		return
	_app.go("race")
	# Run without the 3D race, which then opens on the moment wanted.
	for i in 6000:
		_app.connector.step(0.1)
		var call_: Variant = _app.screen.data.call
		if moment == "race" and game.session.live.t >= seconds and call_ == null:
			break
		if call_ != null:
			if (moment == "call" or (moment == "driver" and call_.kind == "driver")) and game.session.live.t >= seconds:
				break
			_app.screen.act("call", {"id": call_.id, "option": call_.options[0].id, "car_id": call_.car_id})
		if _app.screen.data.state.phase == "finished":
			break
	if moment in ["what_if", "replay", "compare"]:
		_replay(game)
		return
	if moment == "results":
		_app.screen.act("race_done")
		_app.go("results")
		_app.screen.set("_page", page)
		_app.refresh()
		return
	if moment == "debrief":
		_app.screen.act("race_done")
		_app.go("debrief")
		# The picture is taken at once, so work out the background answers here.
		var what_if: RaceWhatIf = _app.connector._debrief.what_if
		_app.connector.closing()
		what_if.cancelled = false
		what_if.waiting = false
		what_if.work_out_all()
		_app.refresh()
		return
	_app.connector.away_ms = 1 << 40  # Drawing without a graphics chip takes seconds a frame.
	_app.connector._open_view()
	if is_instance_valid(_app.screen._pause_sheet):
		_app.screen._pause_sheet.close()


## Finishes the race, then replays it from partway with an early stop for the first car.
func _replay(game: WeekendGame) -> void:
	_app.screen.act("race_done")
	_app.go("debrief")
	_app.go("what_if")
	# The picture is taken at once, so stop the background work and rebuild the race here.
	_app.connector.closing()
	var race: Dictionary = game.last_race
	var replay := RaceReplay.create(race["setup"], race["result"])
	replay.put(replay.prepare())
	race["replay"] = replay
	_app.connector._replay = replay
	_app.refresh()
	if moment == "what_if":
		return
	_app.screen.act("start_replay", {"lap": 6})
	if moment == "replay":
		_app.connector.away_ms = 1 << 40
		_app.connector._open_view()
		return
	_app.connector.step(0.1)
	_app.screen.act("command", {"type": "pit", "car_id": _app.screen.car, "tire": "sprint", "crew": "careful"})
	_app.screen.act("skip")
	while _app.screen.data.state.phase != "finished":
		_app.connector.step(0.1)
	_app.screen._done()


func _exit_tree() -> void:
	_app.game.save_now()  # Waits for any save still being written.
	WeekendGame.clean_up()
	UiScreen.pretend_insets = Vector2(-1, -1)
	Look.reduce_motion = false
