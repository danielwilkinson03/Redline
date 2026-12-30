extends TestCase
## Checks that the world in data/ is complete and that its files agree with each other.

const SERIES := ["foundry_cup", "meridian_series", "world_title"]
const ROLES := ["race_engineer", "designer", "crew_chief"]
const TRACK_COUNTS := {"foundry_cup": 8, "meridian_series": 10, "world_title": 12}

var series: Array
var teams: Array
var drivers: Array
var staff: Array
var sponsors: Array
var traits: Dictionary
var tracks: Array


func before_each() -> void:
	series = _load("res://data/series.json")["series"]
	teams = _load("res://data/teams.json")["teams"]
	drivers = _load("res://data/drivers.json")["drivers"]
	var people := _load("res://data/staff.json")
	staff = people["staff"]
	traits = people["traits"]
	sponsors = _load("res://data/sponsors.json")["sponsors"]
	tracks = []
	for file in DirAccess.get_files_at("res://data/tracks"):
		if file.ends_with(".json"):
			var track := _load("res://data/tracks/" + file)
			check_equal(track["id"] + ".json", file, "track file name")
			tracks.append(track)


func test_ids_are_unique_and_well_formed() -> void:
	var good := RegEx.create_from_string("^[a-z0-9]+(_[a-z0-9]+)*$")
	var seen := {}
	for list: Array in [series, teams, drivers, staff, sponsors, tracks]:
		for item: Dictionary in list:
			check(good.search(item["id"]) != null, "badly formed id: %s" % item["id"])
			check(not seen.has(item["id"]), "id used twice: %s" % item["id"])
			seen[item["id"]] = true


func test_each_series_has_ten_teams() -> void:
	check_equal(series.map(func(s: Dictionary) -> String: return s["id"]), SERIES)
	for id: String in SERIES:
		var field := teams.filter(func(t: Dictionary) -> bool: return t["series_id"] == id)
		check_equal(field.size(), 10, id)
		check(field.any(func(t: Dictionary) -> bool: return t["starter_pick"]), id + " has no starter team")


func test_every_ribbon_color_stands_apart_so_promoted_teams_do_not_clash() -> void:
	for a in teams.size():
		for b in range(a + 1, teams.size()):
			var first := Color(teams[a]["colors"]["ribbon"])
			var second := Color(teams[b]["colors"]["ribbon"])
			var apart := Vector3(first.r - second.r, first.g - second.g, first.b - second.b).length()
			check(apart > 0.2, "%s and %s look alike" % [teams[a]["id"], teams[b]["id"]])


func test_each_team_has_its_people_and_sponsors() -> void:
	var driver_ids := _by_id(drivers)
	var staff_by_id := _by_id(staff)
	var sponsor_ids := _by_id(sponsors)
	var tiers := _by_id(series)
	var hired := {}
	for team: Dictionary in teams:
		check_equal(team["driver_ids"].size(), 2, team["id"])
		for id: String in team["driver_ids"]:
			check(driver_ids.has(id), "%s has an unknown driver: %s" % [team["id"], id])
			check(not hired.has(id), "%s drives for two teams" % id)
			check(driver_ids[id]["contract_seasons"] >= 1, "%s has a seat but no contract" % id)
			hired[id] = true
		for role: String in ROLES:
			var id: String = team["staff_ids"][role]
			check(staff_by_id.has(id) and staff_by_id[id]["role"] == role, "%s has no %s" % [team["id"], role])
			check(not hired.has(id), "%s works for two teams" % id)
			hired[id] = true
		for id: String in team["sponsor_ids"]:
			check(sponsor_ids.has(id), "%s has an unknown sponsor: %s" % [team["id"], id])
			check(sponsor_ids[id]["min_tier"] <= tiers[team["series_id"]]["tier"], "%s is too big for %s" % [id, team["id"]])
		for habit: String in ["early_pit", "rain_gamble", "aggression", "team_orders", "adapts"]:
			check_between(team["habits"][habit], 0, 1, team["id"] + " " + habit)
		for part: String in ["power", "grip", "cooling", "reliability"]:
			check_between(team["car"][part], 1, 100, team["id"] + " " + part)
	for person: Dictionary in drivers + staff:
		if not hired.has(person["id"]):
			check_equal(person["contract_seasons"], 0, person["id"] + " is a free agent")


func test_drivers_are_complete() -> void:
	var codes := {}
	var numbers := {}
	for driver: Dictionary in drivers:
		for rating: String in ["speed", "tire_care", "racecraft", "wet", "nerve"]:
			check_between(driver["ratings"][rating], 1, 100, driver["id"] + " " + rating)
		check_between(driver["potential"], driver["ratings"]["speed"], 100, driver["id"] + " potential")
		check_between(driver["age"], 16, 45, driver["id"] + " age")
		check(driver["code"].length() == 3 and not codes.has(driver["code"]), "bad code for " + driver["id"])
		check(not numbers.has(driver["number"]), "number used twice: %s" % driver["id"])
		codes[driver["code"]] = true
		numbers[driver["number"]] = true
	var free := drivers.filter(func(d: Dictionary) -> bool: return d["contract_seasons"] == 0)
	check(free.size() >= 13, "too few drivers to hire")


func test_staff_and_sponsors_are_complete() -> void:
	for person: Dictionary in staff:
		check(traits[person["role"]].has(person["trait"]), "unknown trait for " + person["id"])
		check_between(person["skill"], 1, 100, person["id"])
	for tier in [1, 2, 3]:
		for kind: String in ["safe", "bold"]:
			var some := sponsors.filter(func(s: Dictionary) -> bool: return s["min_tier"] == tier and s["kind"] == kind)
			check(some.size() >= 3, "too few %s sponsors at tier %d" % [kind, tier])


func test_tracks_work_for_the_race_and_the_3d_view() -> void:
	for track: Dictionary in tracks:
		check_shape("track", track)
		check_between(track["length_m"] * track["race_laps"], 24000, 29500, track["id"] + " race distance")
		check(track["race_laps"] >= 10, track["id"] + " has too few laps")
		var numbers: Dictionary = track["demands"]
		check_near(numbers["power"] + numbers["grip"], 1.0, 0.001, track["id"] + " power and grip")
		for corner: Dictionary in track["corners"]:
			check(corner["min_radius_m"] >= 18.0, "%s corner %d is too tight" % [track["id"], corner["number"]])
		for zone: Dictionary in track["overtaking_zones"]:
			var reach := fposmod(zone["end_m"] - zone["start_m"], track["length_m"])
			check_between(reach, 20, 500, track["id"] + " overtaking zone length")


func test_each_series_has_its_tracks_and_each_track_its_own_problem() -> void:
	var counts := {}
	var problems := {}
	for track: Dictionary in tracks:
		for id: String in track["series_ids"]:
			counts[id] = counts.get(id, 0) + 1
		check(not problems.has(track["strategy"]["title"]), "two tracks share a problem: " + track["id"])
		problems[track["strategy"]["title"]] = true
	check_equal(counts, TRACK_COUNTS)


func _load(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	check(data is Dictionary and data.get("format") == 1, path + " did not load")
	return data


func _by_id(list: Array) -> Dictionary:
	var found := {}
	for item: Dictionary in list:
		found[item["id"]] = item
	return found
