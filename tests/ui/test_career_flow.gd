extends TestCase
## The real app on real data: starting, saving, reopening and playing a career by
## pressing its buttons.

const ROOT := "user://test_career_flow"
const Game := preload("res://ui/connect/game.gd")
const Settings := preload("res://ui/connect/settings.gd")

var _frame: SubViewport
var app: UiApp


func before_each() -> void:
	UiScreen.pretend_insets = UiStage.INSETS
	UiSettings.path = "user://settings_flow_test.cfg"
	Look.reduce_motion = true
	Game.root = ROOT
	Game.fixed_seed = 7
	SaveStore.new(ROOT).erase(Game.SLOT)
	_frame = SubViewport.new()
	_frame.size = Vector2(1280, 2856)
	tree.root.add_child(_frame)
	_open_app()


func after_each() -> void:
	_frame.queue_free()
	SaveStore.new(ROOT).erase(Game.SLOT)
	Game.root = "user://saves"
	Game.fixed_seed = -1
	UiSettings.path = "user://settings.cfg"
	UiScreen.pretend_insets = Vector2(-1, -1)
	Look.reduce_motion = false


func test_a_career_starts_saves_and_reopens() -> void:
	await tree.process_frame
	check(not _has("Continue"), "nothing to continue yet")
	await _press("New career")
	check_equal(app.current, "new_career")
	await _press("Choose an existing team")
	await _press("Copper Finch")
	await _press("Take charge")
	check_equal(app.current, "home")
	check_equal(app.game.team_id(), "copper_finch")
	for i in 2:
		await _next_week()
	var career: Dictionary = app.game.session.career.to_dict()
	var team: Dictionary = app.game.session.team.to_dict()

	# As if Android had closed the game.
	_open_app()
	await tree.process_frame
	await _press("Continue")
	check_equal(app.current, "home")
	check(app.game.session.career.to_dict() == career, "the career changed by reopening")
	check(app.game.session.team.to_dict() == team, "the teams changed by reopening")


func test_a_new_career_asks_before_replacing_one() -> void:
	app.game.start_career("copper_finch")
	app.go("menu")
	app.go("new_career")
	await tree.process_frame
	await _press("Choose an existing team")
	await _press("Gorsebank Racing")
	await _press("Take charge")
	check_equal(app.game.team_id(), "copper_finch", "replaced without asking")
	await _press("Erase it and start")
	check_equal(app.game.team_id(), "gorsebank")
	check_equal(app.current, "home")


func test_settings_open_the_newest_version_and_keep_the_career() -> void:
	var opened := []
	Settings.open_link = func(link: String) -> Error:
		opened.append(link)
		return OK
	app.game.start_career("copper_finch")
	app.go("settings")
	await tree.process_frame
	await _press("See the newest version")
	Settings.open_link = OS.shell_open
	check_equal(opened, ["https://github.com/danielwilkinson03/Redline/releases/latest"])
	check_equal(app.current, "settings")
	check(app.game.has_career(), "the career is gone")


func test_erasing_from_settings_leaves_nothing_to_continue() -> void:
	app.game.start_career("copper_finch")
	app.go("home")
	app.go("settings")
	await tree.process_frame
	await _press("Erase career")
	await _press("Erase it")
	check_equal(app.current, "menu")
	check(not _has("Continue"), "the career is still offered")
	check_equal(app._history, [] as Array[String], "back would reopen the erased career")
	check_equal(app.game.session, null)


func test_a_damaged_career_is_explained_and_kept() -> void:
	app.game.start_career("copper_finch")
	var folder := ROOT.path_join(Game.SLOT)
	for file in DirAccess.get_files_at(folder):
		FileAccess.open(folder.path_join(file), FileAccess.WRITE).store_string("broken")
	_open_app()
	await tree.process_frame
	await _press("Continue")
	check_equal(app.current, "menu")
	check(app.screen.data.note.contains("damaged"), "no reason given")
	check(not DirAccess.get_files_at(folder).is_empty(), "the damaged career was erased")


func test_a_full_phone_never_costs_the_old_career() -> void:
	app.game.start_career("copper_finch")
	# A file where the new career's folder would go makes every write to it fail.
	var block := FileAccess.open(ROOT.path_join(Game.NEXT_SLOT), FileAccess.WRITE)
	block.close()
	app.go("new_career")
	await _press("Choose an existing team")
	await _press("Gorsebank Racing")
	await _press("Take charge")
	await _press("Erase it and start")
	check_equal(app.current, "new_career")
	check(app.screen.data.problem != "", "no reason given")
	check_equal(app.game.team_id(), "copper_finch")
	DirAccess.remove_absolute(ROOT.path_join(Game.NEXT_SLOT))
	_open_app()
	check(app.game.open_career(), "the old career is gone")
	check_equal(app.game.team_id(), "copper_finch")


func test_closing_halfway_through_replacing_a_career() -> void:
	app.game.start_career("gorsebank")
	SaveStore.new(ROOT).move(Game.SLOT, Game.NEXT_SLOT)
	check(not SaveStore.new(ROOT).exists(Game.SLOT), "the setup is wrong")
	_open_app()
	check(app.game.open_career(), "the new career was lost")
	check_equal(app.game.team_id(), "gorsebank")


func test_mail_stays_new_until_the_player_has_left_it() -> void:
	app.game.start_career("copper_finch")
	var career: Career = app.game.session.career
	CareerMail.file(career.mail, [{"type": "rules_announced", "team_id": "", "text": "New rules"}], "copper_finch", [], 1, 1)
	app.go("home")
	app.game.next_week()
	check(Mailbox.has_news(app.game), "news for everyone does not open the mail")
	var waiting := Mailbox.waiting(app.game)
	app.go("mail")
	app.refresh()
	var found: Array = app.screen.data.items.filter(func(l: Dictionary) -> bool: return l.text == "New rules")
	check_equal(found[0].part, "new")
	app.go("home")
	check(Mailbox.waiting(app.game) < waiting, "read letters still count")
	app.go("mail")
	found = app.screen.data.items.filter(func(l: Dictionary) -> bool: return l.text == "New rules")
	check_equal(found[0].part, "old")


func test_a_rivals_news_alone_does_not_open_the_mail() -> void:
	app.game.start_career("copper_finch")
	var career: Career = app.game.session.career
	for letter: Dictionary in career.mail:
		letter.read = true
	check(not Mailbox.has_news(app.game), "nothing has happened yet")
	CareerMail.file(career.mail, [{"type": "driver_signed", "team_id": "gorsebank", "text": "Signed"}], "copper_finch", ["gorsebank"], 1, 1)
	check(not Mailbox.has_news(app.game), "a rival's news opened the mail")
	check_equal(career.unread_mail(), 1)


func test_a_team_of_your_own_starts_and_reopens() -> void:
	await tree.process_frame
	await _press("New career")
	app.screen._name = "Copper Finch"
	await _press("Colors and badge")
	check_equal(app.screen._step, "name", "a taken name was allowed")
	app.screen._name = "Test Pilots"
	await _press("Colors and badge")
	await _check_fits()
	await _press("Purple")
	await _press("Championship")
	await _check_fits()
	await _press("Start your career")
	check_equal(app.current, "home")
	check_equal(app.game.team_id(), OwnTeam.ID)
	check(_controls(app.screen).any(func(c: Control) -> bool: return c is Label and c.text == "Test Pilots"), "the hub has another name")
	_open_app()
	await tree.process_frame
	await _press("Continue")
	check_equal(app.game.badge(app.game.team_id()), {"shape": "shield", "mark": "bolt"})
	for id: String in UiApp.SCREENS:
		if UiApp.SCREENS[id]:
			app.go(id)
			await _check_fits()


func test_every_round_has_a_page() -> void:
	app.game.start_career("copper_finch")
	var career: Career = app.game.session.career
	while career.calendar[career.player_series()].filter(func(r: Dictionary) -> bool: return r.has("order")).size() < 2:
		if career.phase == Career.RACE:
			_decide_race()
		else:
			app.game.next_week()
	for race: Dictionary in career.calendar[career.player_series()]:
		app.go("calendar")
		await _press(app.game.track(race.track_id).name + ", Round %d" % race.round)
		check_equal(app.current, "round")
		check_equal(app.screen.data.title, app.game.track(race.track_id).name)
		check_equal(app.screen.data.order.size(), 20 if race.has("order") else 0)
		await _check_fits()
		app.back()
		check_equal(app.current, "calendar")


func test_a_career_that_cannot_start_says_why() -> void:
	app.go("new_career")
	app.screen._step = "series"
	app.game.problem = "The phone may be out of space."
	app.refresh()
	check(app.screen.find_children("*", "Label", true, false).any(func(l: Label) -> bool: return l.text == app.game.problem), "no reason shown")


func test_each_notice_is_dismissed_on_its_own() -> void:
	app.game.start_career("copper_finch")
	app.game.notices.assign(["First", "Second"])
	app.go("mail")
	Mailbox.answer(app.game, app.screen.data.items[1].id, "")
	check_equal(app.game.notices, ["First"] as Array[String])


## The month in the money bar is what really moves the balance when the month is settled.
func test_the_month_shown_is_the_month_settled() -> void:
	app.game.start_career("copper_finch")
	var team: TeamWorld = app.game.session.team
	var career: Career = app.game.session.career
	var settled := 0
	while career.phase == Career.MANAGE or career.phase == Career.RACE:
		var shown: int = app.game.money_a_month()
		if career.phase == Career.RACE:
			_decide_race()
			continue
		app.game.next_week()
		if team.team("copper_finch").month.is_empty() and career.phase != Career.SEASON_OVER:
			settled += 1
			var really: int = team.team("copper_finch").last_month.values().reduce(func(a: int, b: int) -> int: return a + b, 0)
			# Months are four or five weeks long, so one can differ from the average.
			check_near(float(really) / shown, 1.0, 0.25, "week %d shows %d and %d was settled" % [career.week, shown, really])
	check(settled >= 4, "only %d months were settled" % settled)


func test_an_invitation_can_be_turned_down_and_accepted_again() -> void:
	app.game.start_career("copper_finch")
	var career: Career = app.game.session.career
	while career.phase != Career.SEASON_OVER:
		if career.phase == Career.RACE:
			career.tables["foundry_cup"].teams["copper_finch"].points = 9999
			_decide_race()
		else:
			app.game.next_week()
	app.go("home")
	check_equal(app.current, "season_end")
	check_equal(app.screen.data.invitation, {"series": "Meridian Series", "accepted": true})
	check_equal(app.screen.data.headline, "Champions", "the title is hidden behind the invitation")
	app.screen.act("answer_invitation", {"accept": false})
	check_equal([app.screen.data.next, app.screen.data.invitation.accepted], ["Foundry Cup", false])
	app.screen.act("answer_invitation", {"accept": true})
	check_equal(app.screen.data.next, "Meridian Series")
	app.screen.act("answer_invitation", {"accept": false})
	app.game.session = null
	app.game.open_career()
	app.game.next_season()
	check_equal(app.game.session.career.player_series(), "foundry_cup")


func test_a_notice_does_not_hide_the_season_end() -> void:
	app.game.start_career("copper_finch")
	app.game.session.career.phase = Career.TEAM_LOST
	app.game.notices.assign(["Something about your save"])
	app.go("menu")
	app.screen.act("continue_career")
	check_equal(app.current, "job_offers")


func test_games_saved_by_older_versions_work_on_every_screen() -> void:
	const OLD := "res://tests/career/saves"
	for file in DirAccess.get_files_at(OLD):
		if not (file.begins_with("game_") and file.ends_with(".sav")):
			continue
		SaveStore.new(ROOT).erase(Game.SLOT)
		DirAccess.make_dir_recursive_absolute(ROOT.path_join(Game.SLOT))
		DirAccess.copy_absolute(OLD.path_join(file), ROOT.path_join(Game.SLOT).path_join("live_0.sav"))
		_open_app()
		await tree.process_frame
		check(app.game.open_career(), "%s did not open" % file)
		for id: String in UiApp.SCREENS:
			if UiApp.SCREENS[id] or id == "home":
				app.go(id)
				check_equal(app.current, id, file)
				await _check_fits()
		app.go("mail")
		app.back()
		check_equal(app.current, "home", file)


func test_sample_screens_say_so_in_a_real_career() -> void:
	app.game.start_career("copper_finch")
	for id: String in UiApp.SCREENS:
		if id in ["season_end", "job_offers"]:
			continue  # Only reached when they are due.
		app.go(id)
		var connected := ResourceLoader.exists("res://ui/connect/%s.gd" % app.current)
		check_equal(app._sample_note.visible, not connected, app.current)


func test_a_quick_race_leaves_the_career_alone() -> void:
	app.game.start_career("copper_finch")
	var before: Dictionary = app.game.session.career.to_dict()
	app.go("menu")
	app.game.start_quick_race()
	check(app.game.team_id() != "copper_finch", "no quick race")
	check_equal(app.game.session.career.phase, Career.RACE)
	app.go("prep")
	app.game.save()
	app.go("home")
	check_equal(app.current, "menu", "a quick race has no home")
	check_equal(app._history, [] as Array[String])
	check(app.game.session.career.to_dict() == before, "the career changed")
	_open_app()
	app.game.open_career()
	check(app.game.session.career.to_dict() == before, "the quick race was saved over the career")


func test_two_seasons_on_real_screens() -> void:
	app.game.start_career("copper_finch")
	app.go("home")
	var ends := 0
	for step in 150:
		await tree.process_frame
		var career: Career = app.game.session.career
		if step % 7 == 0:
			for id: String in ["calendar", "standings", "mail", "popularity", "history"]:
				app.go(id)
				await _check_fits()
			app.go("home")
		await _check_fits()
		match career.phase:
			Career.MANAGE:
				await _next_week()
			Career.RACE:
				check_equal(app.current, "home")
				_decide_race()
			Career.SEASON_OVER:
				check_equal(app.current, "season_end")
				ends += 1
				if ends == 2:
					return
				await _press("Start season 2")
			Career.TEAM_LOST:
				check_equal(app.current, "job_offers")
				var offer: String = career.team_offers()[0]
				await _press(app.game.session.team.team_info(offer).name)
				await _press("Run ")
				check_equal(app.game.team_id(), offer)
	check(false, "two seasons never ended")


func test_going_broke_offers_other_teams() -> void:
	app.game.start_career("copper_finch")
	app.game.session.career.phase = Career.TEAM_LOST
	app.go("home")
	check_equal(app.current, "job_offers")
	await _check_fits()
	var offer: String = app.game.session.career.team_offers()[1]
	await _press(app.game.session.team.team_info(offer).name)
	await _press("Run ")
	check_equal(app.game.team_id(), offer)
	check_equal(app.current, "home")


func test_a_question_shows_once_in_the_mail() -> void:
	app.game.start_career("copper_finch")
	var team: TeamWorld = app.game.session.team
	while team.dilemma().is_empty():
		if app.game.session.career.phase == Career.RACE:
			_decide_race()
		else:
			app.game.next_week()
	var words: String = team.dilemma().text
	var shown := Mailbox.items(app.game).filter(func(l: Dictionary) -> bool: return words in l.text)
	check_equal(shown.size(), 1)


func test_every_answer_in_the_mail_leads_somewhere() -> void:
	app.game.start_career("copper_finch")
	app.go("mail")
	var asks := func() -> Array: return app.screen.data.items.filter(func(l: Dictionary) -> bool: return l.part == "asks")
	for i in 20:
		await tree.process_frame
		if asks.call().is_empty():
			break
		var item: Dictionary = asks.call()[0]
		for option: Dictionary in item.options:
			check(option.id == "later" or UiApp.SCREENS.has(option.id), "%s goes nowhere" % option.id)
		await _press("OK" if item.options.is_empty() else "Not now")
	check(asks.call().is_empty(), "the questions never end")


func test_nobody_has_a_place_before_the_first_race() -> void:
	app.game.start_career("copper_finch")
	app.go("home")
	check_equal(app.screen.data.top[2].value, "No races yet", "a place was given: %s" % [app.screen.data])


func test_scouts_expect_no_more_from_older_drivers() -> void:
	app.game.start_career("copper_finch")
	var drivers: Array = app.game.session.team.team_drivers("copper_finch")
	for age: int in [18, 32, 38]:
		drivers[0].age = age
		app.go("home")
		app.go("drivers")
		var shown: Dictionary = app.screen.data.drivers.filter(func(d: Dictionary) -> bool: return d.id == drivers[0].id)[0]
		if age == 18:
			check(shown.best_note.contains("is possible"), shown.best_note)
		else:
			check(shown.best_note.contains("at their best" if age == 32 else "are over"), shown.best_note)
			check_equal(shown.best_high, shown.overall)


func test_history_adds_up_the_seasons() -> void:
	app.game.start_career("copper_finch")
	var career: Career = app.game.session.career
	var wins := 0
	while career.phase != Career.SEASON_OVER:
		if career.phase == Career.RACE:
			_decide_race()
			wins = career.finishes(0, 0)
		else:
			app.game.next_week()
	app.go("history")
	check_equal(app.screen.data.seasons.size(), 1)
	check_equal(app.screen.data.totals[0], {"title": "Season", "value": "1"})
	check_equal(app.screen.data.totals[2], {"title": "Wins", "value": str(wins)})
	app.game.next_season()
	app.refresh()
	check_equal(app.screen.data.seasons.map(func(s: Dictionary) -> int: return s.season), [2, 1])
	check_equal(app.screen.data.totals[2], {"title": "Wins", "value": str(wins)})
	career.history[0].player.erase("wins")
	app.refresh()
	check_equal(app.screen.data.totals.size(), 2, "wins nobody counted are shown")


func test_the_chart_agrees_with_the_standings() -> void:
	app.game.start_career("copper_finch")
	var career: Career = app.game.session.career
	while career.phase != Career.SEASON_OVER:
		if career.phase == Career.RACE:
			_decide_race()
			var places: Array = preload("res://ui/connect/standings.gd").places_by_round(career)
			var now := Standings.ranked_ids(career.tables[career.player_series()], "teams").find("copper_finch") + 1
			check_equal(places[-1], now)
		else:
			app.game.next_week()


## A week with news ends on the mail, which leads back to the hub.
func _next_week() -> void:
	check_equal(app.current, "home")
	await _press("Next week")
	if app.current == "mail":
		await _check_fits()
		await _press("Back")
		check_equal(app.current, "home")


## Settles the race from the ratings, to get on with the season. tests/weekend plays real ones.
func _decide_race() -> void:
	var game := app.game
	var setup: Dictionary = game.session.career.race_setup(game.session.team)
	var result := QuickRace.run(game.session.career.due_race(), setup.entries, setup.laps, str(setup.seed))
	game.session.career.finish_race(result, game.session.team)
	game.save()
	app.go("home")
	if app.current == "home":
		app.refresh()


func _open_app() -> void:
	if app != null:
		app.free()
	app = UiApp.new()
	_frame.add_child(app)


func _check_fits() -> void:
	await tree.process_frame
	check(app.screen._root.get_combined_minimum_size().y <= app.screen.size.y, "%s is too tall" % app.current)
	for c in _controls(app.screen):
		if c is Label or c is Button:
			check(c.get_global_rect().end.x <= 1281, "%s: %s runs off the side" % [app.current, c.text if c is Label else c.accessibility_name])


func _has(spoken: String) -> bool:
	return _controls(app.screen).any(func(c: Control) -> bool: return c is Button and c.accessibility_name.begins_with(spoken))


## Presses the last match, so a button in an open panel beats one behind it.
func _press(spoken: String) -> void:
	await tree.process_frame
	var found: Button
	for c in _controls(app.screen):
		if c is Button and c.accessibility_name.begins_with(spoken) and not c.disabled:
			found = c
	check(found != null, "no button called %s on %s" % [spoken, app.current])
	if found != null:
		found.pressed.emit()
		await tree.process_frame


func _controls(n: Node) -> Array[Control]:
	var out: Array[Control] = []
	for c in n.get_children():
		if c is Control and c.is_visible_in_tree():
			out.append(c)
			out.append_array(_controls(c))
	return out
