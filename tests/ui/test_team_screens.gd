extends TestCase
## The drivers, car and Team screens on a real career: what they promise is what happens.

const ROOT := "user://test_team_screens"
const Game := preload("res://ui/connect/game.gd")
const SCREENS: Array[String] = ["drivers", "car", "staff", "base", "sponsors", "money"]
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
	var views := {"drivers": ["_view", ["team", "market", "academy"]], "car": ["_view", ["build", "parts"]],
		"staff": ["_role", ["", "race_engineer", "designer", "crew_chief"]]}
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
					if id == "staff" and value != "":
						app.screen._pick = app.screen.data.staff.filter(func(s: Dictionary) -> bool: return s.id == value)[0].candidates[0].id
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
			check(not c.text.contains("%") or c.text.contains("% "), "%s: %s" % [where, c.text])


func test_every_promise_about_money_is_kept() -> void:
	_give_money()
	var car := _open("car")
	var promised: Dictionary = car.projects[2].bold.effect
	app.screen.act("build_part", {"id": "cooling", "bold": true})
	_check_money(promised, "building a part")

	var sponsors := _open("sponsors")
	var bold: Dictionary = sponsors.offers.filter(func(o: Dictionary) -> bool: return o.kind == "bold" and not o.at_end)[0]
	var before := MoneyRules.forecast(_world(), _team())
	app.screen.act("sign_sponsor", {"id": bold.id})
	var after := MoneyRules.forecast(_world(), _team())
	check_equal(after.low - before.low, bold.low, "the least a sponsor pays")
	check_equal(after.high - before.high, bold.high, "the most a sponsor pays")

	var staff := _open("staff")
	var hire: Dictionary = staff.staff[1].candidates.filter(func(p: Dictionary) -> bool: return not p.renewal)[0]
	app.screen.act("hire_staff", {"role": "designer", "person_id": hire.id, "seasons": 2})
	_check_money(hire.effect, "hiring")
	check_equal(_world().staff_in(_team().id, "designer").id, hire.id)

	var renewal: Dictionary = _open("staff").staff[0].candidates[0]
	check(renewal.renewal, "the person in the job comes first")
	app.screen.act("renew_staff", {"role": "race_engineer", "person_id": renewal.id, "seasons": 1})
	_check_money(renewal.effect, "a new staff contract")

	promised = _open("money").loan.effect
	app.screen.act("take_loan")
	_check_money(promised, "the loan")
	check(app.screen.data.loan.owed > 0, "the loan should show")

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
	var hire: Dictionary = _open("staff").staff[1].candidates.filter(func(p: Dictionary) -> bool: return not p.renewal)[0]
	app.screen.act("hire_staff", {"role": "designer", "person_id": hire.id, "seasons": 1})
	check_equal(str(CarRules.project_weeks(_world(), _team())), hire.changes[0][2])
	check_equal("%.1f" % CarRules.project_range(_world(), _team(), "power", false).high, hire.changes[1][2])
	var chief: Dictionary = _open("staff").staff[2].candidates.filter(func(p: Dictionary) -> bool: return not p.renewal)[0]
	app.screen.act("hire_staff", {"role": "crew_chief", "person_id": chief.id, "seasons": 1})
	check_equal(str(roundi(_world().race_entries([_team().id])[0].crew.pit_crew)), chief.changes[0][2])
	var simulator: Dictionary = _open("base").buildings[1]
	_team().base.simulator += 1
	check_equal(str(roundi(_world().race_entries([_team().id])[0].crew.engineer)), simulator.changes[1][2])


func test_a_new_part_is_tested_and_fitted() -> void:
	var t := _team()
	var part := CarRules.add_design(_world(), t, "power", 60.0, 20.0)
	var shown: Dictionary = _open("car").parts.filter(func(p: Dictionary) -> bool: return p.id == part.id)[0]
	app.screen.act("test_part", {"id": part.id})
	_check_money(shown.test.effect, "testing")
	var bills := _open("money")
	check(bills.weekly.any(func(b: Dictionary) -> bool: return b.label == "Test lab"), "the lab should be on the weekly bills")
	check_equal(bills.weekly.reduce(func(sum: int, b: Dictionary) -> int: return sum + b.amount, 0), -bills.weekly_total)
	_open("car")
	check_equal(app.screen.data.lab, shown.title)
	app.screen.act("fit_part", {"id": part.id, "car": 1})
	check_equal(t.cars[1].fitted.power, part.id)
	check(t.cars[0].fitted.power != part.id, "only one car should change")
	var ratings := CarRules.car_ratings(t, 1)
	for change: Array in shown.if_fitted[1].changes:
		var area: String = TeamConnector.AREA_WORDS.find_key(change[0])
		check_equal("%.1f" % ratings[area], change[2], area)
	app.screen.act("test_part", {"id": ""})
	check_equal(t.testing, "")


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
	check(_open("drivers").academy.could_join.is_empty(), "no academy yet")
	_team().base.academy = 1
	var young: Dictionary = _open("drivers").academy.could_join[0]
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
	app.screen.act("build_part", {"id": "power", "bold": false})
	app.game.session = null
	check(app.game.open_career(), "the career should open")
	check_equal(_team().projects[0].area, "power")
	check_equal(_team().projects[0].weeks, _team().projects[0].weeks_left)


## Saves from before projects and buildings remembered their full length.
func test_older_projects_still_show() -> void:
	_team().projects = [{"area": "power", "bold": false, "weeks_left": 9}]
	_team().building = {"facility": "academy", "weeks_left": 2}
	check_between(_open("car").building[0].progress, 0.0, 1.0)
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
	for step: Array in [["base", "workshop", "Expand for"], ["car", "power", "Start building"], ["sponsors", _team().sponsor_offers[0].id, "Sign for"]]:
		app.game.session._live = null
		_open(step[0])
		app.screen._pick = step[1]
		app.refresh()
		app.game.session._live = RefCounted.new()
		for b: Button in app.screen.find_children("*", "Button", true, false):
			if b.accessibility_name.begins_with(step[2]):
				b.pressed.emit()
				break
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
		"car": [["build_part", {"id": "power", "bold": false}], ["fit_part", {"id": "x", "car": 0}], ["test_part", {"id": ""}]],
		"staff": [["hire_staff", {"role": "designer", "person_id": "x", "seasons": 1}], ["renew_staff", {"role": "designer", "person_id": "x", "seasons": 1}]],
		"base": [["expand_building", {"id": "workshop"}]], "sponsors": [["sign_sponsor", {"id": _team().sponsor_offers[0].id}]],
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


# --- Helpers ---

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
