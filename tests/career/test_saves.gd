extends TestCase
## Saved games: closing at any moment, damage, and updates.

const ROOT := "user://test_saves"
const FIXTURES := "res://tests/career/saves"

var store: SaveStore
var parts := {"team": FakeTeam, "race": FakeRace, "qualifying": FakeQualifying}


func before_each() -> void:
	store = SaveStore.new(ROOT)
	store.erase("one")


func after_each() -> void:
	store.erase("one")


func test_a_race_resumes_exactly_where_it_was() -> void:
	var session := _in_race(5)
	check_equal(session.save(100, "1.0"), OK)
	session.live.run_to_end()
	var expected: Dictionary = session.live.result()
	var again := _resume()
	check_equal(again.live.lap, 5)
	check_equal(again.live.run_to_end(), expected)
	check_equal(again.career.to_dict(), session.career.to_dict())
	again.finish_live()
	check(again.career.phase != Career.RACE, "the race did not count")


func test_a_race_that_has_counted_never_comes_back() -> void:
	var session := _in_race(2)
	session.save(1, "1.0")
	# As if the app stopped after scoring the race but with the race still in the save.
	var content := _content(session)
	session.live.run_to_end()
	session.finish_live()
	check_equal(session.live, null)
	check_equal(session.finish_live()["events"], [])
	content["career"]["data"] = session.career.to_dict()
	store.write("one", "live", content)
	var result := GameSession.resume(store, "one", parts, CareerWorld.tracks())
	check_equal(result["session"].live, null)
	check_equal(result["notices"], [])


func test_qualifying_sets_the_grid_and_can_be_resumed() -> void:
	var session := _new_session()
	check_equal(session.start_live("qualifying"), null, "no race is due yet")
	CareerWorld.play_to_phase(session.career, session.team, Career.RACE)
	session.start_live("qualifying")
	session.save(1, "1.0")
	session = _resume()
	check(session.live is FakeQualifying, "came back as something else")
	check_equal(session.finish_live()["result"], {}, "not finished yet")
	session.live.done = true
	session.finish_live()
	session.save(2, "1.0")
	session = _resume()
	var race: FakeRace = session.start_live("race")
	check_equal(race.setup["entries"][-1]["grid"], 1)
	check_equal(race.setup["entries"][0]["grid"], 20)


func test_reopening_keeps_last_weeks_backup() -> void:
	var session := _new_session()
	for week in 2:
		session.career.advance_week(session.team)
		session.save(week, "1.0")
	for i in 4:
		session = _resume()
		session.save(10 + i, "1.0")
	var weeks: Array = store.read_all("one").filter(func(c: Dictionary) -> bool:
		return store.is_week_copy(c["path"])).map(func(c: Dictionary) -> int: return c["content"]["about"]["week"])
	check_equal(weeks, [2, 1])


func test_reloading_every_week_changes_nothing() -> void:
	var straight := _new_session()
	CareerWorld.play_season(straight.career, straight.team)
	store.erase("one")
	var session := _new_session()
	var career := session.career
	while career.phase != Career.SEASON_OVER:
		if career.phase == Career.RACE:
			career.finish_race(CareerWorld.quick_result(career, session.team), session.team)
		else:
			career.advance_week(session.team)
		check_equal(session.save(1, "1.0"), OK)
		session = _resume()
		career = session.career
	career.start_next_season(session.team)
	check_equal(career.to_dict(), straight.career.to_dict())


func test_the_career_survives_json() -> void:
	var session := _in_race(0)
	var text := JSON.stringify(session.career.to_dict(), "", true, true)
	var again := Career.from_dict(JSON.parse_string(text), CareerWorld.tracks())
	CareerWorld.play_season(again, session.team)
	check_equal(again.validate(), [])


func test_a_save_cut_off_at_any_point_leaves_the_last_one() -> void:
	var session := _new_session()
	session.save(1, "1.0")
	session.career.advance_week(session.team)
	session.save(2, "1.0")
	var newest: Dictionary = store.read_all("one")[0]
	var whole := FileAccess.get_file_as_bytes(newest["path"])
	for size in [0, 1, 7, 8, 11, 12, 43, 44, 45, whole.size() / 2, whole.size() - 1]:
		_put(newest["path"], whole.slice(0, size))
		var result := GameSession.resume(store, "one", parts, CareerWorld.tracks())
		check_equal(result["error"], "", "cut at %d" % size)
		check_equal(result["session"].career.week, 1, "cut at %d" % size)
	var live: Dictionary = store.read_all("one").filter(func(c: Dictionary) -> bool:
		return not store.is_week_copy(c["path"]))[0]
	_put(live["path"], PackedByteArray([1]))
	var told := GameSession.resume(store, "one", parts, CareerWorld.tracks())
	check_equal(told["notices"], ["damaged_save_found"])


func test_saving_in_the_background_keeps_the_moment_it_was_asked() -> void:
	var session := _in_race(3)
	check_equal(session.save(1, "1.0", true), OK)
	session.live.run_lap()
	check_equal(_resume().live.lap, 3)
	session.save(2, "1.0", true)
	store.erase("one")
	check(not store.exists("one"), "a late write brought back an erased career")


func test_a_failed_background_save_is_reported_by_the_next() -> void:
	var session := _in_race(1)
	session.save(1, "1.0")
	var target := ROOT + "/one/live_1.sav"
	DirAccess.make_dir_absolute(target)
	session.save(2, "1.0", true)
	check(session.save(3, "1.0", true) != OK, "the failure was hidden")
	DirAccess.remove_absolute(target)
	check_equal(session.save(4, "1.0"), OK)
	check_equal(session.save(5, "1.0", true), OK, "an old failure was told again")


func test_a_flipped_bit_is_noticed() -> void:
	var session := _new_session()
	session.save(1, "1.0")
	var path: String = store.read_all("one")[0]["path"]
	var bytes := FileAccess.get_file_as_bytes(path)
	bytes[bytes.size() / 2] ^= 1
	_put(path, bytes)
	check(store.read_all("one").all(func(c: Dictionary) -> bool: return c["path"] != path), "damage missed")


func test_a_damaged_copy_is_replaced_before_a_good_one() -> void:
	var session := _new_session()
	for i in 6:
		session.save(i, "1.0")
	var newest: Dictionary = store.read_all("one")[0]
	_put(newest["path"], PackedByteArray([1, 2, 3]))
	store = SaveStore.new(ROOT)
	session = _resume()
	var kept: Array = store.read_all("one").map(func(c: Dictionary) -> int: return c["sequence"])
	session.save(9, "1.0")
	var now: Array = store.read_all("one").map(func(c: Dictionary) -> int: return c["sequence"])
	check(kept.all(func(n: int) -> bool: return n in now), "a good copy was replaced: %s then %s" % [kept, now])


func test_a_full_disk_never_costs_the_last_good_save() -> void:
	var session := _new_session()
	for i in 4:
		session.save(i, "1.0")
	var newest: Dictionary = store.read_all("one")[0]
	# A folder in place of the next file to be written makes every write to it fail.
	var target := ROOT + "/one/live_1.sav"
	DirAccess.remove_absolute(target)
	DirAccess.make_dir_absolute(target)
	for i in 3:
		check(store.write("one", "live", newest["content"]) != OK, "the failure was hidden")
	check_equal(store.read_all("one")[0]["sequence"], newest["sequence"])
	DirAccess.remove_absolute(target)


func test_a_race_that_will_not_load_restarts_and_keeps_the_career() -> void:
	var session := _in_race(3)
	var content := _content(session)
	content["race"]["data"]["broken"] = true
	store.write("one", "live", content)
	var result := GameSession.resume(store, "one", parts, CareerWorld.tracks())
	check_equal(result["notices"], ["race_restarted"])
	check_equal(result["session"].live, null)
	check_equal(result["session"].career.phase, Career.RACE)
	check(not result["session"].career.race_setup(result["session"].team).is_empty(), "race can't restart")
	# Closing again before the next save must not lose the career.
	check_equal(_resume().career.to_dict(), session.career.to_dict())


func test_an_earlier_lap_beats_restarting_the_race() -> void:
	var session := _in_race(3)
	session.save(1, "1.0")
	session.live.run_lap()
	var content := _content(session)
	content["race"]["data"]["broken"] = true
	store.write("one", "live", content)
	var result := GameSession.resume(store, "one", parts, CareerWorld.tracks())
	check_equal(result["session"].live.lap, 3)
	check_equal(result["notices"], ["older_save_used"])


func test_an_unusable_career_falls_back_and_is_kept_for_later() -> void:
	var session := _new_session()
	session.save(1, "1.0")
	var content := _content(session)
	content["career"]["data"].erase("tables")
	store.write("one", "live", content)
	var result := GameSession.resume(store, "one", parts, CareerWorld.tracks())
	check_equal(result["notices"], ["older_save_used"])
	check(FileAccess.file_exists(ROOT + "/one/unused_0.sav"), "the unusable save was thrown away")


func test_a_save_from_a_newer_game_is_left_alone() -> void:
	var session := _new_session()
	session.save(1, "1.0")
	for part: String in ["format", "career", "team"]:
		var content := _content(session)
		if part == "format":
			content["format"] = 99
		else:
			content[part]["version"] = 99
		store.write("one", "live", content)
		var before := _files()
		check_equal(GameSession.resume(store, "one", parts, CareerWorld.tracks())["error"], GameSession.NEWER_VERSION)
		check_equal(_files(), before)


func test_nothing_readable_is_reported_and_never_overwritten() -> void:
	check_equal(GameSession.resume(store, "one", parts, [])["error"], GameSession.NOT_FOUND)
	var session := _new_session()
	session.save(1, "1.0")
	for copy: Dictionary in store.read_all("one"):
		_put(copy["path"], PackedByteArray([0]))
	check_equal(GameSession.resume(store, "one", parts, [])["error"], GameSession.UNREADABLE)
	var fresh := GameSession.start(store, "one", parts, session.career, session.team)
	check_equal(fresh["error"], GameSession.SLOT_IN_USE)


func test_an_older_part_is_migrated() -> void:
	var session := _new_session()
	var content := _content(session)
	content["team"]["version"] = 1
	content["team"]["data"]["mine"] = content["team"]["data"]["player"]
	content["team"]["data"].erase("player")
	store.write("one", "live", content)
	check_equal(_resume().team.player, "team_1_5")


func test_a_removed_track_does_not_end_a_career() -> void:
	var session := _new_session()
	session.save(1, "1.0")
	var fewer := CareerWorld.tracks().slice(4)
	var result := GameSession.resume(store, "one", parts, fewer)
	check_equal(result["error"], "")
	CareerWorld.play_to_phase(result["session"].career, result["session"].team, Career.SEASON_OVER)
	check_equal(result["session"].career.phase, Career.SEASON_OVER)


func test_the_continue_screen_summary() -> void:
	var session := _in_race(2)
	session.save(1234, "1.0")
	var about := GameSession.describe(store, "one")
	check_equal(about["saved_at"], 1234)
	check_equal(about["in_race"], true)
	check_equal(about["team_name"], "Team 1-5")
	check_equal(store.slots(), ["one"])


## Every released save version has a file here that must keep loading. If this fails because the
## career's saved shape changed: raise Career.SAVE_VERSION, add the step to Career.migrate(), and
## run this test once with REDLINE_WRITE_FIXTURE=1 to add the new file. Never replace an old one.
func test_saves_from_every_version_still_load() -> void:
	var newest := "%s/career_v%d.sav" % [FIXTURES, Career.SAVE_VERSION]
	if OS.get_environment("REDLINE_WRITE_FIXTURE") == "1" and not FileAccess.file_exists(newest):
		var made := _in_race(4, 1)
		made.save(1, "test")
		DirAccess.copy_absolute(store.read_all("one")[0]["path"], newest)
	for version in range(1, Career.SAVE_VERSION + 1):
		store.erase("one")
		DirAccess.make_dir_recursive_absolute(ROOT + "/one")
		var fixture := "%s/career_v%d.sav" % [FIXTURES, version]
		check(FileAccess.file_exists(fixture), "missing " + fixture)
		DirAccess.copy_absolute(fixture, ROOT + "/one/live_0.sav")
		var result := GameSession.resume(store, "one", parts, CareerWorld.tracks())
		check_equal(result["error"], "", "version %d" % version)
		check_equal(result["notices"], [], "version %d" % version)
		var session: GameSession = result["session"]
		check_equal(session.career.season, 2)
		check_equal(session.live.lap, 4)
		if version == Career.SAVE_VERSION:
			var saved: Dictionary = store.read_all("one")[0]["content"]["career"]["data"]
			check_equal(_outline(session.career.to_dict()), _outline(saved),
				"the career's saved shape changed without a new SAVE_VERSION")
		session.live.run_to_end()
		session.finish_live()
		CareerWorld.play_season(session.career, session.team)
		check_equal(session.career.validate(), [])


# --- Helpers ---

func _new_session() -> GameSession:
	var team := FakeTeam.make()
	var career := Career.create(11, "team_1_5", CareerWorld.tracks(), team)
	return GameSession.start(store, "one", parts, career, team)["session"]


func _in_race(laps: int, seasons := 0) -> GameSession:
	var session := _new_session()
	for year in seasons:
		CareerWorld.play_season(session.career, session.team)
	CareerWorld.play_to_phase(session.career, session.team, Career.RACE)
	session.start_live("race")
	for i in laps:
		session.live.run_lap()
	return session


func _resume() -> GameSession:
	var result := GameSession.resume(store, "one", parts, CareerWorld.tracks())
	check_equal(result["error"], "")
	return result["session"]


## What the session would write, for tests that then spoil it.
func _content(session: GameSession) -> Dictionary:
	var spare := SaveStore.new(ROOT + "_spare")
	session._store = spare
	session.save(1, "1.0")
	session._store = store
	var content: Dictionary = spare.read_all("one")[-1]["content"]
	check_shape("save", content)
	spare.erase("one")
	return content


func _put(path: String, bytes: PackedByteArray) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _files() -> Dictionary:
	var found := {}
	for file in DirAccess.get_files_at(ROOT + "/one"):
		found[file] = FileAccess.get_md5(ROOT + "/one/" + file)
	return found


## Field names and types, without the values, following the first entry of lists and tables.
func _outline(value: Variant, depth := 0) -> Variant:
	if value is Dictionary:
		var fields := {}
		for key: String in value:
			var keyed_by_id: bool = key.begins_with("team_") and not key in ["team_id"]
			fields["<id>" if keyed_by_id else key] = _outline(value[key], depth + 1)
		return fields
	if value is Array:
		return [_outline(value[0], depth + 1)] if not value.is_empty() else []
	return type_string(typeof(value))
