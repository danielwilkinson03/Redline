extends TestCase
## The automatic player behind tools/career/check_careers.py. If a rule or a function it uses changes,
## this fails, so the difficulty check can't go stale unnoticed.

const Player := preload("res://tools/career/career_player.gd")


func test_every_kind_of_player_gets_through_a_season() -> void:
	var data := GameData.load_all()
	for kind: String in Player.KINDS:
		var player := Player.new(3, 5, Player.policy_for(kind), data)
		player.quick = true
		var seasons := player.play(1)
		check_equal(seasons.size(), 1, kind)
		check_equal(player.session.team.validate(), [] as Array[String], kind)
		check(seasons[0]["ledger"].has("sponsors"), "%s signed no sponsor" % kind)
		check(seasons[0]["finish"] > 0.0, "%s never raced" % kind)


func test_it_runs_real_race_weekends() -> void:
	var player := Player.new(4, 4, Player.policy_for("careful"), GameData.load_all())
	player._open_season()
	while player._season["places"].is_empty():
		player.step()
	check_equal(player._season["places"].size(), 2)
	check(player.session.career.phase != Career.RACE, "the race did not count")
	check(player.session.career.last_summary.is_empty())
