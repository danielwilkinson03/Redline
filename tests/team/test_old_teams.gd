extends TestCase
## Real teams saved by earlier versions, brought up to date.

const SAVES := "res://tests/career/saves/%s.sav"


## The team part of a whole saved game, as it was written.
func _saved(game: String) -> Dictionary:
	var store := SaveStore.new("user://test_old_teams")
	store.erase("one")
	DirAccess.make_dir_recursive_absolute("user://test_old_teams/one")
	DirAccess.copy_absolute(SAVES % game, "user://test_old_teams/one/live_0.sav")
	var content: Dictionary = store.read_all("one")[0]["content"]
	store.erase("one")
	return content["team"]


func test_teams_from_every_version_are_sound() -> void:
	for game: String in ["game_1", "game_2", "game_3"]:
		var saved := _saved(game)
		check(int(saved.version) < 3, "%s is not an old save" % game)
		var w := TeamWorld.from_dict(TeamWorld.migrate(saved.data.duplicate(true), int(saved.version)))
		check_equal(w.validate(), [] as Array[String], game)
		for t: Dictionary in w.state.teams.values():
			for role: String in TeamBalance.STAFF_ROLES:
				check(not w.staff_in(t.id, role).is_empty(), "%s: %s has nobody for %s" % [game, t.name, role])
		check(not w.candidates(w.player_team_id(), "aero").is_empty(), "nobody to hire")


func test_nothing_the_player_paid_for_is_lost() -> void:
	var saved := _saved("game_3")
	var old: Dictionary = saved.data.duplicate(true)
	var mine: Dictionary = old.teams[old.player_team_id]
	var designer := ""
	for s: Dictionary in old.staff.values():
		if s.team_id == mine.id and s.role == "designer":
			designer = s.id
	mine.projects = [{"area": "power", "bold": true, "weeks_left": 2, "weeks": 5}]
	mine.building = {"facility": "workshop", "weeks_left": 2, "weeks": 5}
	mine.base.workshop = 2
	mine.base.test_lab = 1
	mine.reputation = 61.0
	var parts: Array = mine.designs.values()
	parts[0].rating = 70.0
	var goal := {"kind": "best_finish", "place": 4, "text": "Finish a car in the top 4"}
	var deal := {"id": "x1", "slot": "main", "name": "Test Tea", "sponsor_id": "", "kind": "bold", "per_race": 6_000, "bonus": 90_000, "hits": 1, "races": 2}
	mine.sponsors = {"main": deal.merged({"target": goal}), "side_a": deal.merged({"target": {"kind": "season_position", "place": 9, "text": "End the season in the top 9"}}),
		"side_b": deal.merged({"kind": "safe", "bonus": 0, "target": {}}, true)}
	var money: int = mine.money
	var w := TeamWorld.from_dict(TeamWorld.migrate(old, int(saved.version)))
	check_equal(w.validate(), [] as Array[String])
	var t := w.team(w.player_team_id())
	check_equal(t.car[parts[0].area], 70.0, "both cars get the best part")
	check_equal(t.money, money + 163_000, "the unfinished part is paid back")
	check_equal([t.base.factory, t.base.design_studio, t.base.wind_tunnel], [2, 2, 1])
	check_equal(t.building.facility, "factory")
	check_equal(t.popularity, 61.0)
	check(w.state.staff[designer].role in TeamBalance.DEPARTMENTS, "the designer runs a department")
	check_equal(w.state.staff[designer].team_id, t.id)
	# 6,000 for each of 8 races is 8,000 for each of 6 months.
	check_equal(t.sponsors.main.monthly, 8_000)
	check_equal([t.sponsors.main.goal.place, t.sponsors.main.goal.pay], [4, 90_000], "the next race still pays for the target")
	check_equal(t.sponsors.side_a.goal, {}, "a season's target is not a race's goal")
	var before: int = t.ledger.get("sponsor_bonuses", 0)
	SponsorRules.season_end(w, t, 9)
	check_equal(t.ledger.sponsor_bonuses, before + 180_000, "the season's target still pays")


## Only new deals set goals for each race. An old one goes on exactly as it was agreed.
func test_old_sponsors_keep_their_word() -> void:
	var saved := _saved("game_3")
	var old: Dictionary = saved.data.duplicate(true)
	var mine: Dictionary = old.teams[old.player_team_id]
	var deal := {"id": "o_old", "slot": "main", "name": "Test Biscuits", "sponsor_id": "", "kind": "safe", "per_race": 50000,
		"bonus": 0, "target": {}, "hits": 0, "races": 0}
	mine.sponsors = {"main": deal, "side_a": {}, "side_b": {}}
	mine.sponsor_offers = [deal.merged({"id": "o_late", "slot": "side_a", "kind": "bold", "bonus": 90000,
		"target": {"kind": "season_position", "place": 3, "text": "Finish the season 3rd"}}, true)]
	var w := TeamWorld.from_dict(TeamWorld.migrate(old, int(saved.version)))
	var t := w.team(w.player_team_id())
	check(t.sponsors.main.monthly > 0, "still pays")
	SponsorRules.after_race(w, t, {}, {})
	check_equal(w.race_goals(t.id), [], "a sponsor with nothing to pay asks for nothing")
	check_equal(t.sponsor_offers.size(), 3)
	for offer: Dictionary in t.sponsor_offers:
		check(offer.slot == "side_a" and offer.bonus > 0 and not offer.has("target"), "an open offer is not on today's terms")
	check(w.sign_sponsor(t.id, t.sponsor_offers[1].id).ok, "it can be signed")
	check_equal(w.race_goals(t.id).size(), 1)
	check(w.race_goals(t.id)[0].pay > 0, "for something")


func test_damaged_old_teams_are_reported_not_crashed_on() -> void:
	var saved := _saved("game_3")
	for key: String in saved.data:
		var broken: Dictionary = saved.data.duplicate(true)
		broken.erase(key)
		# The first is written afresh, and a career can go on without the second.
		if key not in ["version", "rng"]:
			check(not TeamWorld.from_dict(TeamWorld.migrate(broken, 2)).validate().is_empty(), "missing %s went unnoticed" % key)
