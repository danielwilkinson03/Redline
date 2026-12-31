class_name Tips
## The short cards that carry a new player through the first week and the first race weekend.
## Each one is about a real choice on the screen, and goes away once it is made.
##
## next() gives the card for this moment, or {}:
## - id: remembered once the card has been shown and dealt with
## - title, text: at most MOST_WORDS letters, so it is read at a glance
## - point: names of the buttons to mark, matched by how they begin
## - done: what the player does that settles it: an action, or "command pace" for one kind
## - tap: true if pressing any marked button settles it, even the one already chosen
## - scroll: false to leave the page at the top, when there is something to read first
## - options: [{screen, title}], places to go from the card
## - stays: true if leaving the screen doesn't count as dealing with it

const MOST_WORDS := 200
## Race seconds before the first card, so the start can be watched.
const AFTER_START := 6.0
## A track asking this much more than normal is hard on cars, as on the Track page.
const UNUSUAL := 1.15


static func next(app: UiApp, seen: Array) -> Dictionary:
	# Never on sample data.
	if app.connector == null or app.game == null or app.game.session == null:
		return {}
	var tip := {}
	match app.current:
		"home": tip = _home(app, seen)
		"car": tip = _car(app)
		"sponsors": tip = _sponsors(app)
		"drivers": tip = _drivers(app)
		"prep": tip = _prep(app.screen)
		"qualifying": tip = _qualifying(app.screen)
		"race": tip = _race(app.screen, seen)
		"debrief": tip = {"id": "debrief", "title": "Why you finished there",
			"text": "Each number is places won or lost, with the lap it happened. Find one you could have changed, and try it differently next time."}
	return {} if tip.get("id", "") in seen else tip


# --- The first week ---

static func _first_weeks(app: UiApp) -> bool:
	var career: Career = app.game.session.career
	return career.season == 1 and career.phase == Career.MANAGE and int(career.next_race().get("round", 0)) == 1


static func _home(app: UiApp, seen: Array) -> Dictionary:
	if not _first_weeks(app):
		return {}
	var career: Career = app.game.session.career
	var jobs: Array = app.game.session.team.to_do(career.player_team_id).map(func(j: Dictionary) -> String: return j.type)
	var options := []
	if "sponsor" in jobs:
		options.append({"screen": "sponsors", "title": "Find a sponsor"})
	if "project" in jobs:
		options.append({"screen": "car", "title": "Build a part"})
	if options.is_empty() or "first_week" in seen:
		return {"id": "next_week", "title": "Time moves when you say so", "point": ["Next week"], "done": ["next_step"],
			"text": "Each week parts get built, drivers train and bills are paid. Look around first if you like. Nothing happens until you press Next week."}
	var weeks: int = int(career.next_race().week) - career.week
	var when := "in %s" % ("1 week" if weeks == 1 else "%d weeks" % weeks)
	if options.size() == 1:
		return {"id": "first_week", "stays": true, "title": "One more job worth doing", "options": options,
			"text": "The workshop has nothing to build. A part takes weeks, so starting early pays." if options[0].screen == "car"
				else "There is empty space on your car, and companies will pay for it at every race."}
	return {"id": "first_week", "stays": true, "title": "Your first week in charge", "options": options,
		"text": "The first race is %s. Find the money for a faster car, or start building it now?" % when}


static func _car(app: UiApp) -> Dictionary:
	var s := app.screen
	if not _first_weeks(app) or s._view != "build" or s.data.free_slots < 1:
		return {}
	if s._pick != "":
		return {"id": "car_way", "title": "Careful or bold?", "point": ["Careful", "Bold"], "done": ["build_part"],
			"text": "Careful gives a gain you can count on. Bold might gain more or less, and is likelier to break down at first."}
	var track: Dictionary = app.game.track(app.game.session.career.next_race().get("track_id", ""))
	var demands: Dictionary = track.get("demands", {})
	var power := float(demands.get("power", 0.5))
	var wants := "rewards power, which comes from the engine" if power > 0.55 \
		else ("rewards grip, which comes from the wings and floor" if power < 0.45 else "needs power and grip about equally")
	# What is unusual about a track matters more than its corners.
	if float(demands.get("reliability", 1.0)) >= UNUSUAL:
		wants = "breaks cars, so a stronger gearbox helps you finish"
	elif float(demands.get("cooling", 1.0)) >= UNUSUAL:
		wants = "runs engines hot, so better radiators help you finish"
	return {"id": "car_pick", "title": "What should you build first?",
		"point": s.data.projects.map(func(p: Dictionary) -> String: return p.title),
		"text": "Your first track, %s, %s. Closing the gap where rivals are ahead helps everywhere." % [track.get("name", ""), wants]}


static func _sponsors(app: UiApp) -> Dictionary:
	if not _first_weeks(app) or app.screen.data.offers.is_empty():
		return {}
	return {"id": "sponsor", "title": "Safe money, or a bet?", "done": ["sign_sponsor"],
		"point": app.screen.data.offers.map(func(o: Dictionary) -> String: return o.name),
		"text": "Some sponsors pay the same every race. Others pay less, plus a bonus if you hit a target. How good do you think your team will be?"}


static func _drivers(app: UiApp) -> Dictionary:
	var s := app.screen
	if not _first_weeks(app) or s._view != "team" or s.data.get("talks") != null or s.data.drivers.is_empty():
		return {}
	return {"id": "train", "title": "What should they practice?", "point": ["Change training"], "done": ["train_driver"],
		"text": "Pick one skill to grow faster. Speed always helps. Tire care means fewer pit stops. It is free, and you can change it later."}


# --- The first race weekend ---

static func _prep(s: UiScreen) -> Dictionary:
	match s._step:
		"track":
			if s.data.practice.done:
				return {}
			return {"id": "prep_track", "title": "Every track sets a puzzle", "done": ["practice"], "scroll": false,
				"point": s.data.practice.options.map(func(o: Dictionary) -> String: return o.title),
				"text": "Read what makes this one tricky and check the chance of rain. Then, further down, pick the one thing you most want to know more about."}
		"cars":
			return {"id": "prep_tires", "title": "Fast now, or lasting longer?", "point": ["Sprint", "Steady"],
				"text": "Sprint tires are quickest but wear out first. Steady tires last about half as long again. Choose for each car. They need not match."}
		"plan":
			return {"id": "prep_plan", "title": "How often will you stop?",
				"point": s.data.plans[s._car].map(func(p: Dictionary) -> String: return p.title),
				"text": "Each stop costs time but brings fresh, faster tires. If you are unsure, take the first plan. You can change your mind in the race."}
	return {}


static func _qualifying(s: UiScreen) -> Dictionary:
	if s.data.phase != "choose":
		return {}
	return {"id": "windows", "title": "When should each car go out?", "done": ["start_qualifying"],
		"point": s.data.windows.map(func(w: Dictionary) -> String: return w.title),
		"text": "Your fastest lap decides where you start. Late, the track is at its quickest but full of cars. Early, it is slower but clear. Rain can change everything."}


static func _race(s: UiScreen, seen: Array) -> Dictionary:
	var state: Dictionary = s.data.state
	if state.phase != "racing":
		return {}
	if s.data.get("call") != null:
		return {"id": "race_call", "title": "Your turn to decide", "done": ["call"],
			"text": "The race waits while this card is open. Compare what each answer gives you and what it costs. Neither one is always right."}
	if state.t < AFTER_START or "race_pace" in seen or s._state_of(s.car).get("status", "") != "racing":
		return {}
	return {"id": "race_pace", "title": "How hard should %s push?" % s.data.cars[s.car].name, "point": ["Save", "Steady", "Attack"], "done": ["command pace"], "tap": true,
		"text": "The race is waiting for you. Attack is faster but wears out the tires. Save makes them last. Change it whenever you like."}
