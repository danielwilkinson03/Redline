extends TestCase
## Popularity, what people say, and the dilemmas between races.

var w: TeamWorld
var me: String
var t: Dictionary


func before_each() -> void:
	w = SeasonPlayer.new(7).w
	me = w.teams_in("low")[4].id
	w.set_player_team(me)
	t = w.team(me)
	t.money = 9_000_000


func _race(places: Array) -> void:
	PopularityRules.after_race(w, t, places, 8, "Ada Test")


func test_results_move_popularity() -> void:
	_race([1, 5])
	check(t.popularity > 52.0, "a win nobody expected")
	t.popularity = 50.0
	_race([15])
	check(t.popularity < 50.0, "a poor race")
	t.popularity = 50.0
	_race([])
	check(t.popularity < 50.0, "neither car finished")
	t.popularity = 99.9
	_race([1])
	check_equal(t.popularity, 100.0)


func test_people_talk_about_the_players_team_only() -> void:
	_race([1])
	check_equal(w.posts().size(), 2)
	for post: Dictionary in w.posts():
		check(post.good and not post.text.contains("{"), post.text)
	PopularityRules.after_race(w, w.teams_in("low")[0], [1], 8, "Ada Test")
	check_equal(w.posts().size(), 2)
	for i in 30:
		_race([9])
	check_equal(w.posts().size(), PopularityRules.KEPT)


func test_popular_teams_get_better_offers() -> void:
	var total := func() -> int:
		SponsorRules.new_offers(w, t)
		return t.sponsor_offers.reduce(func(sum: int, o: Dictionary) -> int: return sum + o.monthly, 0)
	t.popularity = 10.0
	var low: int = total.call()
	t.popularity = 90.0
	check(total.call() > low, "popularity should pay")


# --- Dilemmas ---

func test_every_dilemma_works_both_ways() -> void:
	for d: Dictionary in Dilemmas.ALL:
		check_equal(d.answers.size(), 2, d.id)
		for choice in 2:
			Dilemmas.open(w, t, d)
			check_equal(w.validate(), [] as Array[String], d.id)
			check(w.dilemma().from != "" and w.dilemma().answers[choice].note.length() > 5, d.id)
			var before := [t.money, t.popularity, t.car.duplicate(), w.team_drivers(me).duplicate(true), w.staff_in(me, "design").duplicate(),
				w.staff_in(me, "aero").duplicate(), w.staff_in(me, "manufacturing").duplicate()]
			check(w.answer_dilemma(choice).ok, "%s: %d" % [d.id, choice])
			var after := [t.money, t.popularity, t.car.duplicate(), w.team_drivers(me).duplicate(true), w.staff_in(me, "design").duplicate(),
				w.staff_in(me, "aero").duplicate(), w.staff_in(me, "manufacturing").duplicate()]
			check(before != after, "%s: answer %d changes nothing" % [d.id, choice])
			check_equal(w.dilemma(), {})


func test_the_first_answer_always_costs_something_and_gives_something() -> void:
	for d: Dictionary in Dilemmas.ALL:
		var signs := {}
		for key: String in d.answers[0].effects:
			var value: Variant = d.answers[0].effects[key]
			for number: float in (value.values() if value is Dictionary else [value]):
				signs[signf(number)] = true
		check_equal(signs.size(), 2, d.id)


func test_a_dilemma_left_alone_settles_itself() -> void:
	var asked := 0
	var settled := []
	for week in range(1, 24):
		for event: Dictionary in w.advance_week({"season": 1, "week": week, "season_weeks": 26, "races_by_series": {"low": 8}}):
			asked += int(event.type == "dilemma")
			if event.type == "dilemma_settled":
				settled.append(event.data.choice)
	check_between(asked, 3, 6, "regular, but not constant")
	check(not settled.is_empty() and settled.all(func(c: int) -> bool: return c == 1), "silence is the second answer")
	check(w.state.dilemmas_seen.size() == asked, "no question twice in a season")


func test_answers_that_can_not_be_given() -> void:
	check(not w.answer_dilemma(0).ok, "nobody asked")
	Dilemmas.open(w, t, Dilemmas.find("strange_wing"))
	check(not w.answer_dilemma(2).ok, "there is no third answer")
	t.money = 10
	check(not w.answer_dilemma(0).ok, "too expensive")
	check(w.answer_dilemma(1).ok, "doing nothing is always possible")


func test_a_dilemma_does_not_follow_the_player_out() -> void:
	Dilemmas.open(w, t, Dilemmas.find("fan_day"))
	w.change_player_team(me, w.teams_in("low")[0].id)
	check_equal(w.dilemma(), {})
	check_equal(w.posts(), [])


func test_a_question_goes_away_with_the_driver_who_asked() -> void:
	Dilemmas.open(w, t, Dilemmas.find("new_seat"))
	DriverMarket.vacate(w, w.driver(w.dilemma().driver_id))
	check_equal(w.dilemma(), {})
