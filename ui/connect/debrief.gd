extends UiConnector
## After the race: where each car's places were won and lost, and what other calls were likely to do.
## RaceDebrief explains the race at once. The "what if" answers re-run it in the background and
## appear as they are ready.

const EARNED := {"race_prizes": "Prize money", "sponsors": "Sponsors", "sponsor_bonuses": "Sponsor bonuses", "event_prizes": "Event prize", "repairs": "Repairs"}

var _debrief: RaceDebrief
var _tasks: Array[int] = []
## Answers still being worked out.
var _left := 0


func get_data() -> Dictionary:
	var race := app.game.last_race
	if race.is_empty():
		app.go.call_deferred("home")
		return app.sample("debrief")
	if _debrief == null:
		# Kept with the race, so coming back from a replay doesn't work out every answer again.
		_debrief = race.get("debrief")
		if _debrief == null:
			_debrief = RaceDebrief.create(race["setup"], race["result"])
			_ask()
	var data := _debrief.report()
	var points := 0
	for entry: Dictionary in RaceWeekend.mine(race["setup"]):
		points += int(race["points"].get(entry["driver"]["id"], 0))
	var earned := [{"title": "Points", "value": "+%d" % points}]
	var event := SpecialEvents.find(race.get("event", ""))
	if not event.is_empty():
		earned = [{"title": "Entry fee, already paid", "value": Look.money(-SpecialEvents.terms(event["id"], race["tier"])["fee"])}]
		if not race["earned"].has("event_prizes"):
			earned.append({"title": "Event prize", "value": "None"})
	for source: String in EARNED:
		if race["earned"].has(source):
			earned.append({"title": EARNED[source], "value": Look.money(race["earned"][source])})
	data.merge({"learned": "", "earned": earned})
	return data


func on_action(name: String, _payload: Dictionary) -> bool:
	if name == "debrief_done":
		app.game.last_race = {}
		return true
	return false


func closing() -> void:
	if not _tasks.is_empty():
		app.tree_exiting.disconnect(_stop)
		_stop()


## Nothing may still be running when the screen goes, even if the whole game is closing.
func _stop() -> void:
	_debrief.what_if.cancelled = true
	for task in _tasks:
		WorkerThreadPool.wait_for_task_completion(task)
	_tasks.clear()


func _ask() -> void:
	var what_if := _debrief.what_if
	if what_if.questions.is_empty():
		_all_answered()
		return
	app.tree_exiting.connect(_stop)
	what_if.waiting = true
	_tasks.append(WorkerThreadPool.add_task(func() -> void:
		_prepared.call_deferred(what_if.prepare())))


func _prepared(worked: bool) -> void:
	var what_if := _debrief.what_if
	if what_if.cancelled:
		return
	if not worked:
		what_if.waiting = false
		_all_answered()
		app.refresh()
		return
	_left = what_if.questions.size()
	for i in what_if.questions.size():
		_tasks.append(WorkerThreadPool.add_task(func() -> void:
			_answered.call_deferred(i, what_if.work_out(i))))


func _answered(i: int, found: Dictionary) -> void:
	if not _debrief.what_if.cancelled:
		_debrief.what_if.put(i, found)
		_left -= 1
		if _left == 0:
			_all_answered()
		app.refresh()


func _all_answered() -> void:
	app.game.last_race["debrief"] = _debrief
