class_name CareerWorld
extends RefCounted
## Shared setup for the career tests.


static func tracks(count := 16) -> Array:
	var made := []
	for i in count:
		var track := SampleData.track()
		track["id"] = "track_%d" % (i + 1)
		track["series_ids"] = []
		for s in 3:
			if (i + s) % 3 != 0:
				track["series_ids"].append(SeasonFormat.SERIES_ORDER[s])
		made.append(track)
	return made


static func quick_result(career: Career, team: FakeTeam) -> Dictionary:
	var setup := career.race_setup(team)
	return QuickRace.run({"race_id": setup["race_id"], "track_id": setup["track"]["id"]},
		setup["entries"], setup["laps"], str(setup["seed"]))


static func play_to_phase(career: Career, team: FakeTeam, wanted: String) -> void:
	for step in 100:
		if career.phase == wanted:
			return
		if career.phase == Career.RACE:
			career.finish_race(quick_result(career, team), team)
		else:
			career.advance_week(team)


static func play_season(career: Career, team: FakeTeam) -> void:
	play_to_phase(career, team, Career.SEASON_OVER)
	career.start_next_season(team)
