extends TestCase
## The drivers, car and Team screens on a real career: what they promise is what happens.

const ROOT := "user://test_team_screens"
const Game := preload("res://ui/connect/game.gd")
const SCREENS: Array[String] = ["drivers", "young", "car", "staff", "base", "sponsors", "money"]
const PHONE := Vector2(1280, 2856)

var _frame: SubViewport
var app: UiApp


func before_each() -> void:
	UiScreen.pretend_insets = UiStage.INSETS
	UiSettings.path = "user://settings_team_test.cfg"
	Look.reduce_motion = true
	Game.root = ROOT
	Game.fixed_seed = 7
	SaveStore.new(ROOT).erase(Game.SLOT)
	_frame = SubViewport.new()
	_frame.size = PHONE
	tree.root.add_child(_frame)
	app = UiApp.new()
	_frame.add_child(app)
	await tree.process_frame
	app.game.start_career("copper_finch")


func after_each() -> void:
	_frame.queue_free()
	SaveStore.new(ROOT).erase(Game.SLOT)
	Game.root = "user://saves"
	Game.fixed_seed = -1
	UiSettings.path = "user://settings.cfg"
	UiScreen.pretend_insets = Vector2(-1, -1)
	Look.reduce_motion = false
	Look.text_scale = 1.0


func test_real_careers_fit_the_phone() -> void:
	Look.text_scale = 1.12
	var views := {"drivers": ["_view", ["team", "market"]],
		"staff": ["_role", ["", "aero", "design", "manufacturing", "race_engineer", "crew_chief"]]}
	for team_id: String in ["copper_finch", _top_team()]:
		app.game.session.career.player_team_id = team_id
		_world().set_player_team(team_id)
		for weeks: int in [0, 15]:
			_play_to(weeks)
			for id: String in SCREENS:
				app.go("home")
				app.go(id)
				var view: Array = views.get(id, ["", [""]])
				for value: String in view[1]:
					if view[0] != "":
						app.screen.set(view[0], value)
					app.refresh()
					await tree.process_frame
					await tree.process_frame
					_check_fit("%s %s in week %d" % [id, value, weeks])


func _check_fit(where: String) -> void:
	check(app.screen._root.get_combined_minimum_size().y <= app.screen.size.y, "%s is too tall" % where)
	var room: float = app.screen._scroll.size.y if app.screen._scroll != null else 1000.0
	check(room >= 700.0, "%s leaves only %d px to scroll in" % [where, room])
	for c: Control in app.screen.find_children("*", "Control", true, false):
		if (c is Label or c is Button) and c.is_visible_in_tree():
			check(c.get_global_rect().end.x <= PHONE.x + 1, "%s: %s runs off the side" % [where, c.text if c is Label else c.accessibility_name])
		if c is Label:
			check(not c.text.contains("%s") and not c.text.contains("%d") and not c.text.contains("%."), "%s: %s" % [where, c.text])


func test_every_promise_about_money_is_kept() -> void:
	_give_money()
	var car := _open("car")
	app.screen.act("try_budget", {"by": 3})
	app.screen.act("try_share", {"id": "design", "by": 1})
	check_equal(_team().budget, car.monthly, "trying a budget must not set it")
	var tried: Dictionary = app.screen.data
	check(tried.monthly > car.monthly, "more was asked for")
	app.screen.act("set_budget")
	_check_money(tried.effect, "a bigger budget")
	check_equal([_team().budget, _team().split], [tried.monthly, {"aero": 31, "design": 38, "manufacturing": 31}])
	check(not app.screen.data.changed, "nothing is left to set")

	var sponsors := _open("sponsors")
	var bold: Dictionary = sponsors.offers.filter(func(o: Dictionary) -> bool: return o.kind == "bold")[0]
	var before := MoneyRules.forecast(_world(), _team())
	app.screen.act("sign_sponsor", {"id": bold.id})
	var after := MoneyRules.forecast(_world(), _team())
	check_equal(after.low - before.low, bold.low, "the least a sponsor pays")
	# The first goal is only set on signing, and may be worth more or less than most.
	check_near(after.high - before.high, bold.high, bold.bonus, "the most a sponsor pays")

	var staff := _open("staff")
	var hire := _someone_new(staff, "design")
	app.screen.act("hire_staff", {"role": "design", "person_id": hire.id, "seasons": 2})
	_check_money(hire.effect, "hiring")
	check_equal(_world().staff_in(_team().id, "design").id, hire.id)

	var renewal: Dictionary = _job(_open("staff"), "race_engineer").candidates[0]
	check(renewal.renewal, "the person in the job comes first")
	app.screen.act("renew_staff", {"role": "race_engineer", "person_id": renewal.id, "seasons": 1})
	_check_money(renewal.effect, "a new staff contract")

	var promised: Dictionary = _open("money").loan.effect
	app.screen.act("take_loan")
	_check_money(promised, "the loan")
	check(app.screen.data.loan.owed > 0, "the loan should show")
	check(app.screen.data.loan.refusal != "", "a second loan was offered")

	for id: String in TeamBalance.FACILITIES:
		_team().building = {}
		_give_money()
		var building: Dictionary = _open("base").buildings.filter(func(b: Dictionary) -> bool: return b.id == id)[0]
		app.screen.act("expand_building", {"id": id})
		check_equal(_team().building.facility, id)
		check_equal(_team().money, building.effect.now)
		# Upkeep only rises once the builders finish, so carry on until they have.
		_team().base[id] += 1
		var upkeep := BaseRules.upkeep(_team())
		_team().base[id] -= 1
		check(Look.money(upkeep) == building.changes[-1][2], "upkeep after expanding %s" % id)


func test_what_staff_and_buildings_change_is_true() -> void:
	_give_money()
	var hire := _someone_new(_open("staff"), "design")
	app.screen.act("hire_staff", {"role": "design", "person_id": hire.id, "seasons": 1})
	check_equal("%.2f" % _power_a_month(), hire.changes[0][2])
	var studio: Dictionary = _building("design_studio")
	_team().base.design_studio += 1
	check_equal("%.2f" % _power_a_month(), studio.changes[0][2])
	var chief := _someone_new(_open("staff"), "crew_chief")
	app.screen.act("hire_staff", {"role": "crew_chief", "person_id": chief.id, "seasons": 1})
	check_equal(str(roundi(_world().race_entries([_team().id])[0].crew.pit_crew)), chief.changes[0][2])
	var simulator := _building("simulator")
	_team().base.simulator += 1
	check_equal(str(roundi(_world().race_entries([_team().id])[0].crew.engineer)), simulator.changes[1][2])


func test_the_budget_is_always_shared_out_in_full() -> void:
	_open("car")
	for step: Array in [["aero", 30], ["design", 7], ["aero", -30], ["manufacturing", 30], ["manufacturing", -3]]:
		for i in absi(step[1]):
			app.screen.act("try_share", {"id": step[0], "by": signi(step[1])})
			var shares: Array = app.screen.data.departments.map(func(d: Dictionary) -> int: return d.share)
			check_equal(shares.reduce(func(a: int, b: int) -> int: return a + b), 100, str(step))
			check(shares.min() >= 0, "a department owes money: %s" % [shares])
	for by: int in [-1, 1]:
		for i in 40:
			app.screen.act("try_budget", {"by": by})
		check_equal(app.screen.data.monthly, 0 if by < 0 else DepartmentRules.most_budget(_team().tier))
	app.screen.act("set_budget")
	check_equal(_team().budget, app.screen.data.monthly)


func test_a_short_list_can_be_rejected_until_next_month() -> void:
	check(_job(_open("staff"), "aero").can_reject, "there are names to reject")
	app.screen.act("reject_staff", {"role": "aero"})
	var job := _job(app.screen.data, "aero")
	check(job.candidates.all(func(p: Dictionary) -> bool: return p.renewal), "only the person in the job is left")
	check(not job.can_reject and job.list_note.contains("next month"), job.list_note)


func test_the_month_adds_up() -> void:
	var money := _open("money")
	check_equal(money.monthly.reduce(func(sum: int, b: Dictionary) -> int: return sum + b.amount, 0), money.monthly_total)
	check_equal(app.game.money_a_month(), money.monthly_total)


## No screen may look for the player's own team in data/teams.json.
func test_a_team_of_your_own_opens_every_screen() -> void:
	var made: Dictionary = app.game.draft().found_team({"name": "Test Pilots", "series_id": "foundry_cup",
		"colors": {"primary": "#112233", "secondary": "#ffeedd", "ribbon": "#ff8800"}, "badge": {"shape": "shield", "mark": "bolt"}})
	check(made.ok and app.game.start_career(made.team_id), "the career should start")
	app.game.session = null
	check(app.game.open_career(), "and open again")
	check_equal(_team().name, "Test Pilots")
	for id: String in SCREENS + ["mail", "calendar", "standings"]:
		_open(id)
		await tree.process_frame
	while app.game.session.career.phase == Career.MANAGE:
		app.game.next_week()
	app.go("home")
	app.game.go_racing()
	await tree.process_frame
	check_equal(app.current, "prep")


func test_a_dilemma_is_answered_in_the_mail() -> void:
	_give_money()
	Dilemmas.open(_world(), _team(), Dilemmas.find("ticket_stand"))
	check(Mailbox.has_news(app.game), "the player should be shown it")
	var popularity: float = _team().popularity
	var item: Dictionary = _open("mail").items.filter(func(i: Dictionary) -> bool: return i.id == "dilemma")[0]
	check_equal(item.options.size(), 2)
	_team().money = 0
	app.screen.act("answer", {"id": "dilemma", "option": "0"})
	check(not _world().dilemma().is_empty(), "it can't be paid for, so it stays open")
	_give_money()
	app.screen.act("answer", {"id": "dilemma", "option": "0"})
	check(_world().dilemma().is_empty(), "it is settled")
	check(_team().popularity > popularity and _team().money < 5_000_000, "the answer had no effect")


func test_signing_a_free_driver() -> void:
	_give_money()
	var d: Dictionary = _open("drivers").market.filter(func(x: Dictionary) -> bool: return x.start == "now")[0]
	app.screen.act("open_talks", {"driver_id": d.id, "start": "now"})
	var talks: Dictionary = app.screen.data.talks
	check_equal(talks.refusal, "")
	var rank: String = talks.changes[0][2]
	app.screen.act("make_offer")
	check_equal(app.screen.data.talks, null, "talks end with a yes")
	check(_world().team_drivers(_team().id).any(func(x: Dictionary) -> bool: return x.id == d.id), "the driver should have a seat")
	_check_money(talks.effect, "signing a driver")
	check_equal(Look.ordinal(_world().strength_rank(_team().id)), rank)


func test_a_low_offer_can_be_refused_and_talks_run_out() -> void:
	var d := _world().team_drivers(_team().id)[0] as Dictionary
	d.next = {}
	d.patience = 1
	_open("drivers")
	app.screen.act("open_talks", {"driver_id": d.id, "start": "next"})
	app.screen.act("change_offer", {"key": "share", "value": "0.85"})
	for luck in 50:
		# Find a moment when the answer is no.
		_world().rng.seed = luck
		if _world().rng.randf() > 0.6:
			_world().rng.seed = luck
			break
	app.screen.act("make_offer")
	var talks: Dictionary = app.screen.data.talks
	check(talks.message.contains("turned it down"), "the refusal should show")
	check(talks.refusal.contains("broken off talks"), "talks should be over: %s" % talks.refusal)
	check(app.screen.handle_back(), "back leaves the talks")
	check_equal(app.screen.data.talks, null)


func test_the_academy() -> void:
	check(_open("young").academy.could_join.is_empty(), "no academy yet")
	_team().base.academy = 1
	var young: Dictionary = _open("young").academy.could_join[0]
	app.screen.act("join_academy", {"driver_id": young.id})
	_check_money(young.effect, "joining the academy")
	var a: Dictionary = app.screen.data.academy
	check_equal(a.drivers[0].id, young.id)
	check(a.could_join.all(func(d: Dictionary) -> bool: return d.blocked != ""), "one place is one place")
	app.screen.act("train_driver", {"driver_id": young.id, "skill": "wet"})
	check_equal(_world().driver(young.id).focus, "wet")
	app.screen.act("release_driver", {"driver_id": young.id})
	check(_world().academy_drivers(_team().id).is_empty(), "let go")


func test_choices_are_saved_at_once() -> void:
	_open("car")
	app.screen.act("try_budget", {"by": 1})
	var monthly: int = app.screen.data.monthly
	app.screen.act("set_budget")
	app.game.session = null
	check(app.game.open_career(), "the career should open")
	check_equal(_team().budget, monthly)


## Saves from before buildings remembered their full length.
func test_older_building_work_still_shows() -> void:
	_team().building = {"facility": "academy", "weeks_left": 2}
	check_between(_open("base").building.progress, 0.0, 1.0)


func test_a_team_in_debt_can_still_do_what_is_free() -> void:
	_team().money = -10_000
	var d: Dictionary = _world().team_drivers(_team().id)[0]
	d.contract.seasons_left = 1
	d.next = {}
	_open("drivers")
	app.screen.act("open_talks", {"driver_id": d.id, "start": "next"})
	check_equal(app.screen.data.talks.refusal, "")


## The reason for a refusal must outlast the redraw that follows a press.
func test_refusals_stay_on_screen() -> void:
	_give_money()
	for step: Array in [["base", "%s Factory" % ("Expand" if BaseRules.level(_team(), "factory") > 0 else "Build"), "Expand for"], ["sponsors", "Sign " + _team().sponsor_offers[0].name, "Sign for"]]:
		app.game.session._live = null
		_open(step[0])
		app.game.session._live = RefCounted.new()
		_press(step[1])
		_press(step[2])
		await tree.process_frame
		await tree.process_frame
		check(app.screen.get_children().any(func(c: Node) -> bool: return c is Sheet), "%s: no reason shown" % step[0])
	app.game.session._live = null


func test_a_contract_can_be_cut_short() -> void:
	_give_money()
	var d: Dictionary = _world().team_drivers(_team().id)[0]
	d.contract.seasons_left = 3
	var shown: Dictionary = _open("drivers").drivers[0]
	app.screen.act("release_driver", {"driver_id": d.id})
	_check_money(shown.release.effect, "ending a contract")
	check_equal(app.screen.data.drivers[0].release, null, "nothing left to end")


func test_nothing_changes_during_a_race() -> void:
	app.game.session._live = RefCounted.new()
	var before := var_to_str(_world().to_dict())
	var asks := {
		"car": [["try_budget", {"by": 1}], ["try_share", {"id": "aero", "by": 1}], ["set_budget", {}]],
		"staff": [["hire_staff", {"role": "design", "person_id": "x", "seasons": 1}], ["renew_staff", {"role": "design", "person_id": "x", "seasons": 1}], ["reject_staff", {"role": "design"}]],
		"base": [["expand_building", {"id": "factory"}]], "sponsors": [["sign_sponsor", {"id": _team().sponsor_offers[0].id}]],
		"money": [["take_loan", {}]],
		"drivers": [["train_driver", {"driver_id": "x", "skill": "wet"}], ["release_driver", {"driver_id": "x"}], ["join_academy", {"driver_id": "x"}]],
	}
	for id: String in asks:
		_open(id)
		for ask: Array in asks[id]:
			app.screen.act(ask[0], ask[1])
			check(app.connector.refused, "%s should be refused" % ask[0])
	_open("drivers")
	app.screen.act("open_talks", {"driver_id": _team().cars[0].driver_id, "start": "next"})
	app.screen.act("make_offer")
	check(var_to_str(_world().to_dict()) == before, "the team changed during a race")
	app.game.session._live = null


## A player pressing anything, in any order, over most of a season.
func test_pressing_everything_never_breaks_the_team() -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = 11
	_team().base.academy = 1
	for week in 18:
		_give_money()
		_play_to(week)
		for step in 14:
			if step % 5 == 0:
				_open(SCREENS[luck.randi_range(0, SCREENS.size() - 1)])
			var buttons := app.screen.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return not b.disabled)
			var sheets := app.screen.get_children().filter(func(c: Node) -> bool: return c is Sheet and not c.is_queued_for_deletion())
			if not sheets.is_empty():
				buttons = sheets[-1].find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return not b.disabled)
			if buttons.is_empty():
				continue
			buttons[luck.randi_range(0, buttons.size() - 1)].pressed.emit()
			await tree.process_frame
			if app.current == "home":
				_open("car")
		check_equal(_world().validate(), [], "week %d" % week)


## A weak driver's best side is still a weak side.
func test_summaries_compare_a_driver_with_the_series() -> void:
	var d: Dictionary = _world().team_drivers(_team().id)[0]
	d.age = 24
	var shown := func(skills: Dictionary) -> String:
		d.skills = skills
		return _open("drivers").drivers[0].summary
	check_equal(shown.call({"speed": 30.0, "tire_care": 12.0, "racecraft": 12.0, "wet": 12.0, "nerve": 12.0}).contains("Fast"), false)
	check(shown.call({"speed": 12.0, "tire_care": 11.0, "racecraft": 11.0, "wet": 11.0, "nerve": 11.0}).begins_with("Below this series"), "weak at everything")
	check(shown.call({"speed": 95.0, "tire_care": 11.0, "racecraft": 90.0, "wet": 90.0, "nerve": 90.0}).begins_with("Very "), "a star")
	check(app.screen.data.drivers[0].summary.ends_with("hard on tires"), app.screen.data.drivers[0].summary)


func test_talks_say_in_words_what_happens_to_the_old_deal() -> void:
	var d: Dictionary = _world().team_drivers(_team().id)[0]
	d.contract.seasons_left = 2
	d.next = {}
	_open("drivers")
	app.screen.act("open_talks", {"driver_id": d.id, "start": "next"})
	check_equal(app.screen.data.talks.old_deal, "This replaces the 1 season left in the old deal after this one.")
	check(not app.screen.data.talks.changes.any(func(c: Array) -> bool: return c[2] == "replaced"), "a sentence, not a number")


func test_a_young_driver_can_be_offered_a_race_seat() -> void:
	_give_money()
	_team().base.academy = 1
	app.screen.act("join_academy", {"driver_id": _open("young").academy.could_join[0].id})
	var id: String = app.screen.data.academy.drivers[0].id
	_press("Race seat")
	check_equal(app.screen.data.talks.driver.id, id)
	check(app.screen.handle_back(), "back leaves the talks")
	check_equal([app.current, app.screen.data.talks], ["young", null])


func test_a_stand_in_fits_the_page() -> void:
	Look.text_scale = 1.12
	_world().team_drivers(_team().id)[0].contract.stand_in = true
	_open("drivers")
	await tree.process_frame
	await tree.process_frame
	check(app.screen.data.drivers[0].contract.begins_with("Standing in"), app.screen.data.drivers[0].contract)
	_check_fit("drivers with a stand-in")


func test_talks_open_at_the_top() -> void:
	_give_money()
	_open("drivers")
	_press("Recruit a driver")
	for i in 3:
		await tree.process_frame
	app.screen._scroll.scroll_vertical = 3000
	check(app.screen._scroll.scroll_vertical > 1000, "the list should be long")
	_press("Open talks")
	for i in 3:
		await tree.process_frame
	check(app.screen.data.talks != null, "talks should be open")
	check_equal(app.screen._scroll.scroll_vertical, 0)


func test_rejecting_a_list_asks_first() -> void:
	_open("staff")
	_press("Change Aerodynamics")
	await tree.process_frame
	_press("Reject all")
	check(_job(app.screen.data, "aero").can_reject, "nothing happens before the answer")
	_press("Reject them all")
	check(not _job(app.screen.data, "aero").can_reject, "the list is gone")


## Deals signed before sponsors set goals for each race.
func test_older_sponsor_deals_read_well() -> void:
	app.screen.act("sign_sponsor", {"id": _open("sponsors").offers[0].id})
	var deal: Dictionary = _team().sponsors[app.screen.data.deals[0].slot]
	check(app.screen.data.deals[0].goal != "", "a new deal has a goal")
	deal.target = {"kind": "season_position", "place": 4, "text": "Finish the season 4th or higher"}
	deal.goal = {}
	deal.bonus = 10_000
	var races := _world().season_races(_team().series_id)
	check_equal(_open("sponsors").deals[0].note, "Finish the season 4th or higher, and it pays %s when the season ends." % Look.money(10_000 * races))
	await tree.process_frame


# --- Helpers ---

func _press(spoken: String) -> void:
	for b: Button in app.screen.find_children("*", "Button", true, false):
		if b.accessibility_name.begins_with(spoken) and not b.disabled:
			b.pressed.emit()
			return
	check(false, "no button called %s" % spoken)


func _job(staff: Dictionary, role: String) -> Dictionary:
	return staff.staff.filter(func(s: Dictionary) -> bool: return s.id == role)[0]


func _someone_new(staff: Dictionary, role: String) -> Dictionary:
	return _job(staff, role).candidates.filter(func(p: Dictionary) -> bool: return not p.renewal)[0]


func _building(id: String) -> Dictionary:
	return _open("base").buildings.filter(func(b: Dictionary) -> bool: return b.id == id)[0]


func _power_a_month() -> float:
	return _world().budget_outlook(_team().id, _team().budget, _team().split).design.gains.power


func _world() -> TeamWorld:
	return app.game.session.team


func _team() -> Dictionary:
	return _world().team(app.game.team_id())


func _give_money() -> void:
	_team().money = 5_000_000


func _top_team() -> String:
	return _world().teams_in("world_title")[0].id


func _open(id: String) -> Dictionary:
	app.go("home")
	app.go(id)
	check_equal(app.current, id)
	return app.screen.data


func _play_to(week: int) -> void:
	var career: Career = app.game.session.career
	while career.week < week or career.phase == Career.RACE:
		if career.phase == Career.RACE:
			var setup := career.race_setup(_world())
			career.finish_race(QuickRace.run(career.due_race(), setup.entries, setup.laps, str(setup.seed)), _world())
		else:
			career.advance_week(_world())


## Weekly bills are rounded to whole credits, so a season can differ by a few.
func _check_money(promised: Dictionary, what: String, slack := 60) -> void:
	check_equal(_team().money, promised.now, "%s: money straight after" % what)
	check_near(MoneyRules.forecast(_world(), _team()).expected, promised.expected, slack, "%s: season's end" % what)
	check(app.game.session.team == _world(), "")
