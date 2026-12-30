extends TestCase
## Saving and reopening the real race and the real teams together.
##
## tests/career/saves/game_*.sav are whole games made by the real parts, halfway through a race.
## When any saved format changes, add one: run this file with REDLINE_WRITE_FIXTURE=<new name>.
## Never replace or delete an old one.

const ROOT := "user://test_real_race"
const FIXTURES := "res://tests/career/saves"
static var parts := {"team": TeamWorld, "race": RaceSim, "qualifying": QualifyingSim}

var store: SaveStore
var data: Dictionary


func before_each() -> void:
	store = SaveStore.new(ROOT)
	store.erase("one")
	data = GameData.load_all()


func after_each() -> void:
	store.erase("one")


func test_a_real_weekend_can_be_closed_at_any_point() -> void:
	var straight := _at_the_race()
	var stopped := _at_the_race()
	for kind: String in ["qualifying", "race"]:
		straight.start_live(kind)
		stopped.start_live(kind)
		var mine: String = stopped.live.setup["entries"].filter(func(e: Dictionary) -> bool: return e["is_player"])[0]["car_id"]
		var step := 0
		while not straight.live.is_finished():
			straight.live.advance(7.3)
			stopped.live.advance(7.3)
			if step == 12 and kind == "race":
				for s: GameSession in [straight, stopped]:
					s.live.command({"type": "pit", "car_id": mine, "tire": "steady", "crew": "careful"})
			if step % 9 == 0:
				check_equal(stopped.save(step, "test", true), OK)
				stopped = _resume()
				check(stopped.live != null, "%s was lost at step %d" % [kind, step])
				if stopped.live == null:
					return
				check(stopped.live.state() == straight.live.state(), "%s changed by reopening at step %d" % [kind, step])
			step += 1
		check(step > 10, "too short to mean anything")
		var a := straight.finish_live()
		var b := stopped.finish_live()
		check(a["result"] == b["result"], "%s ended differently" % kind)
		stopped.save(999, "test")
		stopped = _resume()
		check_equal(stopped.live, null, "%s came back after it had counted" % kind)
	check(straight.career.to_dict() == stopped.career.to_dict(), "the careers differ")
	check(straight.team.to_dict() == stopped.team.to_dict(), "the teams differ")


func test_whole_games_from_every_version_still_load() -> void:
	var wanted := OS.get_environment("REDLINE_WRITE_FIXTURE")
	if wanted.begins_with("game_"):
		var made := _at_the_race()
		made.start_live("race")
		made.live.advance(150.0)
		made.save(1, "test")
		var target := "%s/%s.sav" % [FIXTURES, wanted]
		if not FileAccess.file_exists(target):
			DirAccess.copy_absolute(store.read_all("one")[0]["path"], target)
	var games := Array(DirAccess.get_files_at(FIXTURES)).filter(func(f: String) -> bool:
		return f.begins_with("game_") and f.ends_with(".sav"))
	check(not games.is_empty(), "no saved games to try")
	for game: String in games:
		store.erase("one")
		DirAccess.make_dir_recursive_absolute(ROOT + "/one")
		DirAccess.copy_absolute(FIXTURES + "/" + game, ROOT + "/one/live_0.sav")
		var result := GameSession.resume(store, "one", parts, data["tracks"])
		check_equal(result["error"], "", game)
		check_equal(result["notices"], [], game)
		var session: GameSession = result["session"]
		check(session != null and session.live != null, "%s lost its race" % game)
		if session == null or session.live == null:
			continue
		check(session.live.state()["lap"] > 1, "%s went back to the start" % game)
		session.live.run_to_end()
		session.finish_live()
		check(session.career.phase != Career.RACE, "the race in %s did not count" % game)
		session.career.advance_week(session.team)
		check_equal(session.team.validate(), [], game)


## qualifying_1.sav was closed in the middle of the first kind of qualifying, with one lap for each car,
## and qualifying_2.sav during the timed session. Add one when QualifyingSim.SAVE_VERSION goes up.
func test_games_closed_in_qualifying_still_load() -> void:
	var newest := "%s/qualifying_%d.sav" % [FIXTURES, QualifyingSim.SAVE_VERSION]
	if OS.get_environment("REDLINE_WRITE_FIXTURE") == "qualifying" and not FileAccess.file_exists(newest):
		var made := _at_the_race()
		made.start_live("qualifying")
		made.live.advance(300.0)
		made.save(1, "test")
		DirAccess.copy_absolute(store.read_all("one")[0]["path"], newest)
	for version in range(1, QualifyingSim.SAVE_VERSION + 1):
		store.erase("one")
		_check_qualifying("qualifying_%d.sav" % version, [131.5, 300.0][version - 1])


func _check_qualifying(game: String, at: float) -> void:
	check(FileAccess.file_exists(FIXTURES + "/" + game), "missing " + game)
	DirAccess.make_dir_recursive_absolute(ROOT + "/one")
	DirAccess.copy_absolute(FIXTURES + "/" + game, ROOT + "/one/live_0.sav")
	var result := GameSession.resume(store, "one", parts, data["tracks"])
	check_equal(result["error"], "")
	check_equal(result["notices"], [])
	var session: GameSession = result["session"]
	check(session != null and session.live is QualifyingSim, "qualifying was lost")
	if session == null or not session.live is QualifyingSim:
		return
	check_near(session.live.t, at, 1.0, "it went back to the start")
	check_shape("qualifying_state", session.live.state())
	session.live.run_to_end()
	var rows: Array = session.finish_live()["result"]["classification"]
	check(rows.all(func(r: Dictionary) -> bool: return r["time"] > 20.0), "a car has no time")
	var race: RaceSim = session.start_live("race")
	check_equal(race.state()["cars"][0]["car_id"], rows[0]["car_id"], "pole")


func _at_the_race() -> GameSession:
	var series: Array = data["series"].map(func(s: Dictionary) -> Dictionary:
		return s.merged({"team_count": 10, "races": SeasonFormat.RACES[s["id"]]}))
	var team := TeamWorld.create(5, series, data)
	var career := Career.create(5, "copper_finch", data["tracks"], team)
	while career.phase == Career.MANAGE:
		career.advance_week(team)
	# Not GameSession.start's business: two of these run side by side in one slot.
	var session := GameSession.new()
	session._store = store
	session._slot = "one"
	session._parts = parts
	session.career = career
	session.team = team
	return session


func _resume() -> GameSession:
	return GameSession.resume(store, "one", parts, data["tracks"])["session"]
