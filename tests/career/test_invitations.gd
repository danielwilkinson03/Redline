extends TestCase
## Being invited to a better championship, and the mailbox.

var team: FakeTeam
var career: Career


func before_each() -> void:
	team = FakeTeam.make()
	team.teams["team_1_5"]["rating"] = 100.0
	career = Career.create(11, "team_1_5", CareerWorld.tracks(), team)


func test_saying_nothing_accepts() -> void:
	CareerWorld.play_to_phase(career, team, Career.SEASON_OVER)
	check_equal(career.invitation(), "meridian_series")
	career.start_next_season(team)
	check_equal(career.player_series(), "meridian_series")
	check_equal(career.invitation(), "")


func test_the_next_team_goes_up_instead() -> void:
	CareerWorld.play_to_phase(career, team, Career.SEASON_OVER)
	var order: Array = career.last_summary["standings"]["foundry_cup"]
	check(career.answer_invitation(false).ok, "should be turned down")
	check_equal(career.last_summary["player"]["next_series_id"], "foundry_cup")
	check_equal(career.history[0]["player"]["next_series_id"], "foundry_cup")
	career.start_next_season(team)
	check_equal(career.player_series(), "foundry_cup")
	check_equal(career.series_of[order[1]], "meridian_series")
	check_equal(career.series_of[order[2]], "meridian_series")
	for series_id: String in SeasonFormat.SERIES_ORDER:
		check_equal(career.teams_in(series_id).size(), 10)
	check_equal(team.named("on_season_end")[0]["with"]["next_series_of"], career.series_of, "the teams hear the final answer")


func test_changing_your_mind_and_reloading() -> void:
	CareerWorld.play_to_phase(career, team, Career.SEASON_OVER)
	career.answer_invitation(false)
	career = Career.from_dict(career.to_dict(), CareerWorld.tracks())
	check_equal(career.invitation(), "meridian_series")
	career.answer_invitation(true)
	career.start_next_season(team)
	check_equal(career.player_series(), "meridian_series")
	check_equal(team.named("on_season_end").size(), 1)


func test_only_the_best_are_invited() -> void:
	check(not career.answer_invitation(true).ok, "nobody has asked")
	team.teams["team_1_5"]["rating"] = 1.0
	CareerWorld.play_to_phase(career, team, Career.SEASON_OVER)
	check_equal(career.invitation(), "")
	check(not career.answer_invitation(false).ok, "nobody has asked")


func test_a_season_that_ended_in_an_older_version_is_not_settled_twice() -> void:
	CareerWorld.play_to_phase(career, team, Career.SEASON_OVER)
	var old := career.to_dict()
	old.erase("mail")
	old.erase("settled")
	old["last_summary"].erase("invitation")
	career = Career.from_dict(Career.migrate(old, 3), CareerWorld.tracks())
	check_equal(career.invitation(), "", "the teams have already moved")
	career.start_next_season(team)
	check_equal(team.named("on_season_end").size(), 0)
	check_equal(career.player_series(), "meridian_series")


func test_mail_is_kept_until_read_and_then_some() -> void:
	check_equal(career.mail[0]["type"], "welcome")
	CareerWorld.play_to_phase(career, team, Career.SEASON_OVER)
	check(career.mail.any(func(m: Dictionary) -> bool: return m["type"] == "season_over"), "the season's end is worth a letter")
	var unread := career.unread_mail()
	career.read_mail(career.mail[0]["id"])
	check_equal(career.unread_mail(), unread - 1)
	for i in 100:
		CareerMail.file(career.mail, [{"type": "driver_signed", "team_id": "team_1_1", "text": "Someone signed."},
			{"type": "driver_signed", "team_id": "team_3_1", "text": "Too far away."}], "team_1_5", career.teams_in("foundry_cup"), 1, 26)
	check_equal(career.mail.size(), CareerMail.KEPT)
	check(career.mail.all(func(m: Dictionary) -> bool: return m["text"] == "Someone signed."), "news from other series is no news")
	var ids := {}
	for m: Dictionary in career.mail:
		ids[m["id"]] = true
	check_equal(ids.size(), CareerMail.KEPT, "every letter has its own number")
