extends RefCounted
## Plays a whole career the way one kind of person might, using only what the screens offer.
## Every race is the real qualifying and the real race. `policy` holds the player's habits; see KINDS.

const FAST_STEP_S := 2.0

## What each kind of player does. A choice left out of a policy comes from "average".
##   attention      chance of dealing with the team in any one week
##   sponsors       safe, bold, mixed or random
##   budget         the most to spend on the departments, against a usual team. 0 leaves the budget alone
##   split          weighted (where there is most to find), even, or random
##   dilemmas       first, second (what silence does), random, or fans (the answer the public likes)
##   reserve        money kept back, as a share of what the game's own forecast calls safe. -1 keeps none
##   loan           never, need (when in debt) or always
##   buildings      what to build, in order. build_at: how many times the price must be spare
##   drivers        value (best for the price), stars (best at any price), renew, or drift (does nothing)
##   staff          value, or drift
##   setup          ideal (what the engineer suggests), balanced or random
##   qualifying     engineer (leaves it to them), early, middle, late, or random
##   practice       what to study
##   answers        advice, stay, or random
##   pace           steady, finish (attack near the end), fuel (attack with spare fuel), or attack
##   crew           careful or quick
##   events         chance of entering a special event when one is open
const KINDS := {
	"average": {
		"attention": 0.75, "sponsors": "mixed", "budget": 1.4, "split": "weighted", "dilemmas": "random",
		"reserve": 0.5, "loan": "need", "buildings": ["design_studio", "wind_tunnel", "factory", "simulator", "academy"], "build_at": 1.3,
		"drivers": "renew", "staff": "value", "setup": "ideal", "qualifying": "late", "practice": "all",
		"answers": "advice", "slips": 0.25, "pace": "steady", "crew": "careful", "events": 0.5,
	},
	"careful": {
		"attention": 1.0, "sponsors": "safe", "budget": 1.2, "dilemmas": "fans", "reserve": 1.0, "build_at": 1.5,
		"drivers": "value", "qualifying": "engineer", "practice": "tires", "slips": 0.05, "pace": "fuel", "events": 1.0,
	},
	"reckless": {
		"attention": 1.0, "sponsors": "bold", "budget": 2.5, "split": "even", "dilemmas": "first", "reserve": -1.0,
		"loan": "always", "build_at": 1.0, "drivers": "stars", "answers": "advice", "slips": 0.4, "pace": "attack", "crew": "quick", "events": 1.0,
	},
	"beginner": {
		"attention": 0.4, "sponsors": "random", "budget": 0.8, "split": "random", "dilemmas": "random",
		"reserve": 0.0, "build_at": 1.0, "drivers": "drift", "setup": "balanced", "qualifying": "random",
		"answers": "random", "slips": 0.0,
	},
}

## When each qualifying run starts, as shares of the time up to the last call.
const QUALIFYING_RUNS := {"early": [0.02, 0.2, 0.45], "middle": [0.06, 0.4, 0.7], "late": [0.1, 0.5, 0.93]}

var session: GameSession
var policy := {}
var luck := RandomNumberGenerator.new()
## True decides the player's races from ratings, for quick surveys. See QuickRace.
var quick := false
var log_: Array[Dictionary] = []
var _season := {}


static func policy_for(kind: String, changes := {}) -> Dictionary:
	return KINDS["average"].merged(KINDS[kind], true).merged(changes, true)


func _init(career_seed: int, team_place: int, the_policy: Dictionary, data: Dictionary) -> void:
	policy = the_policy
	luck.seed = career_seed * 7919 + 13
	var series: Array = data["series"].map(func(s: Dictionary) -> Dictionary:
		return s.merged({"team_count": 10, "races": SeasonFormat.RACES[s["id"]]}))
	var team := TeamWorld.create(career_seed, series, data)
	var mine: String = team.ranked_teams(SeasonFormat.SERIES_ORDER[0])[team_place]
	session = GameSession.new()
	session._parts = {"team": TeamWorld, "race": RaceSim, "qualifying": QualifyingSim}
	session.team = team
	session.career = Career.create(career_seed, mine, data["tracks"], team)


## Plays until this many seasons are finished, and returns one row for each.
func play(seasons: int) -> Array[Dictionary]:
	_open_season()
	while log_.size() < seasons:
		step()
	return log_


## One week, race, season change or new job.
func step() -> void:
	var career := session.career
	match career.phase:
		Career.MANAGE:
			if not quick and not career.open_event().is_empty() and luck.randf() < policy["events"]:
				career.enter_event(session.team)
				if career.phase == Career.RACE:
					return
			_hear(career.advance_week(session.team))
			if career.phase != Career.TEAM_LOST and luck.randf() < policy["attention"]:
				_manage()
			_season["low"] = mini(_season["low"], _mine()["money"])
		Career.RACE:
			_race()
		Career.SEASON_OVER:
			# Prizes are paid as the next season starts.
			career.start_next_season(session.team)
			_close_season()
			_open_season()
			_manage()
		Career.TEAM_LOST:
			_season["lost_teams"] += 1
			var offers := career.team_offers()
			career.take_over(offers[0], session.team)


func _mine() -> Dictionary:
	return session.team.team(session.career.player_team_id)


# --- Keeping count ---

func _open_season() -> void:
	var team := session.team as TeamWorld
	_season = {"places": [], "grids": [], "expected": [], "lost_teams": 0, "warnings": 0, "goals": {}, "low": _mine()["money"],
		"start_money": _mine()["money"], "start_rank": team.strength_rank(session.career.player_team_id)}


func _close_season() -> void:
	var career := session.career
	var me: Dictionary = career.last_summary["player"]
	var mine := _mine()
	var average := func(list: Array) -> float: return snappedf(list.reduce(func(a: float, b: float) -> float: return a + b, 0.0) / maxi(1, list.size()), 0.01)
	log_.append({
		"season": int(career.last_summary["season"]), "tier": SeasonFormat.tier(me["series_id"]), "position": me["position"],
		"next_tier": SeasonFormat.tier(me["next_series_id"]), "money": mine["money"], "low": _season["low"],
		"start_money": _season["start_money"], "start_rank": _season["start_rank"],
		"finish": average.call(_season["places"]), "grid": average.call(_season["grids"]), "expected": average.call(_season["expected"]),
		"lost_teams": _season["lost_teams"], "warnings": _season["warnings"], "ledger": mine["last_ledger"].duplicate(),
		"base": mine["base"].duplicate(), "goals": _season["goals"].duplicate(true),
	})


## `goals` maps a sponsor's place on the car to how hard its goal for this race was.
func _hear(events: Array, goals := {}) -> void:
	for event: Dictionary in events:
		if event["type"] in ["sponsor_bonus", "sponsor_missed"] and goals.has(event["data"].get("slot", "")):
			var tally: Array = _season["goals"].get_or_add(goals[event["data"]["slot"]], [0, 0])
			tally[0] += int(event["type"] == "sponsor_bonus")
			tally[1] += 1
		if event["type"] == "debt_warning":
			_season["warnings"] += 1


# --- Running the team ---

func _manage() -> void:
	_sponsors()
	_staff()
	_answer()
	_drivers()
	_build()
	_budget()
	var team := session.team as TeamWorld
	var mine := _mine()
	if mine["loan"] == 0 and (policy["loan"] == "always" or (policy["loan"] == "need" and mine["money"] < 0)):
		team.take_loan(mine["id"])


## Money this player feels free to spend.
func _spare() -> int:
	var mine := _mine()
	if policy["reserve"] < 0.0:
		return mine["money"]
	var forecast := MoneyRules.forecast(session.team, mine)
	var safe: int = mini(mine["money"], forecast["expected"]) - TeamBalance.money(TeamBalance.RESERVE, mine["tier"])
	return int(lerpf(mine["money"], safe, policy["reserve"]))


func _sponsors() -> void:
	var mine := _mine()
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		if not mine["sponsors"][slot].is_empty():
			continue
		var offers: Array = mine["sponsor_offers"].filter(func(o: Dictionary) -> bool: return o["slot"] == slot)
		var kind: String = policy["sponsors"]
		if kind == "mixed":
			kind = "safe" if slot == "main" else "bold"
		var wanted := offers.filter(func(o: Dictionary) -> bool: return kind == "random" or o["kind"] == kind)
		if not wanted.is_empty():
			session.team.sign_sponsor(mine["id"], wanted[luck.randi_range(0, wanted.size() - 1)]["id"])


func _staff() -> void:
	var team := session.team as TeamWorld
	var mine := _mine()
	for role: String in TeamBalance.STAFF_ROLES:
		var current := team.staff_in(mine["id"], role)
		var budget: float = TeamBalance.money(TeamBalance.STAFF_PAY[role], mine["tier"]) * 1.5
		if not current.is_empty():
			if policy["staff"] != "drift" and current["seasons_left"] == 1 and team.progress() > 0.6 \
					and current["skill"] >= TeamBalance.STAFF_MEAN[mine["tier"]] - 8.0 and StaffRules.ask(team, mine, current)["salary"] <= budget:
				team.renew_staff(mine["id"], current["id"], 2)
			if policy["staff"] == "drift" or current["skill"] >= TeamBalance.STAFF_MEAN[mine["tier"]] - 8.0 \
					or StaffRules.severance(team, current) > _spare() / 4:
				continue
		var best := {}
		for s: Dictionary in team.candidates(mine["id"], role):
			var wants := StaffRules.ask(team, mine, s)
			if wants["ok"] and wants["salary"] <= budget and s["skill"] >= current.get("skill", 0.0) + TeamAI.STAFF_GAIN \
					and (best.is_empty() or s["skill"] > best["skill"]):
				best = s
		if not best.is_empty():
			team.hire_staff(mine["id"], best["id"], 2)


func _budget() -> void:
	var team := session.team as TeamWorld
	var mine := _mine()
	if policy["budget"] <= 0.0:
		return
	var months_left := maxf(0.5, float(team.season_weeks() - team.week()) * TeamBalance.MONTHS / team.season_weeks())
	# What the departments already have is there to spend again.
	var afford: float = _spare() / months_left + (0.0 if DepartmentRules.stopped(mine) else float(mine["budget"]))
	var usual := DepartmentRules.usual_budget(mine["tier"])
	var pull := {}
	var total := 0.0
	for department: String in TeamBalance.DEPARTMENTS:
		pull[department] = 0.1
		for area: String in TeamBalance.DEPARTMENT_AREAS[department]:
			pull[department] += CarRules.headroom(mine, area) * TeamBalance.AREA_WEIGHT[area]
		if policy["split"] == "random":
			pull[department] = luck.randf_range(0.1, 1.0)
		elif policy["split"] == "even":
			pull[department] = 1.0
		total += pull[department]
	var split := {"aero": roundi(100.0 * pull["aero"] / total), "design": roundi(100.0 * pull["design"] / total)}
	split["manufacturing"] = 100 - split["aero"] - split["design"]
	team.set_budget(mine["id"], TeamBalance.round_money(clampf(afford, 0.0, usual * policy["budget"])), split)


func _answer() -> void:
	var team := session.team as TeamWorld
	var asked := team.dilemma()
	if asked.is_empty():
		return
	var answer := 0
	match policy["dilemmas"]:
		"second":
			answer = 1
		"random":
			answer = luck.randi_range(0, 1)
		"fans":
			if asked["answers"][1]["effects"].get("popularity", 0.0) > asked["answers"][0]["effects"].get("popularity", 0.0):
				answer = 1
	team.answer_dilemma(answer)


func _drivers() -> void:
	var team := session.team as TeamWorld
	var mine := _mine()
	for d: Dictionary in team.state.drivers.values():
		if d["status"] == "prospect" and d["team_id"] == mine["id"]:
			team.join_academy(mine["id"], d["id"])
	if policy["drivers"] == "drift":
		return
	var found := TeamAI.best_signing(team, mine, mine["money"] if policy["reserve"] < 0.0 else TeamAI.signing_money(team, mine), 4.0)
	if not found.is_empty():
		team.offer_driver(mine["id"], found["driver_id"], found["offer"])
	if team.progress() < 0.5:
		return
	var lineup := DriverMarket.next_lineup(team, mine["id"])
	while lineup.size() < 2:
		var best := {}
		var most := -INF
		var offer := {"seasons": 2, "start": "next"}
		for d: Dictionary in team.state.drivers.values():
			var own: bool = d["team_id"] == mine["id"] and d["status"] == "race"
			if policy["drivers"] == "renew" and team.progress() < 0.75 and not own:
				continue
			var wants := team.ask_driver(mine["id"], d["id"], offer)
			if not wants["ok"]:
				continue
			var value: float = TeamAI.driver_value(mine, d, wants["salary"]) - 15.0 * wants["fee"] / TeamBalance.money(1.0, mine["tier"])
			if policy["drivers"] == "stars":
				value = DriverRules.overall(d["skills"])
				if wants["fee"] > mine["money"]:
					continue
			elif wants["fee"] > 0 and wants["fee"] > _spare() / 2:
				continue
			if value > most:
				most = value
				best = d
		if best.is_empty() or not team.offer_driver(mine["id"], best["id"], offer).get("accepted", false):
			return
		lineup = DriverMarket.next_lineup(team, mine["id"])


func _build() -> void:
	var mine := _mine()
	if not mine["building"].is_empty():
		return
	var pick := ""
	for facility: String in policy["buildings"]:
		if BaseRules.level(mine, facility) < TeamBalance.FACILITY_MAX \
				and (pick == "" or BaseRules.level(mine, facility) < BaseRules.level(mine, pick)):
			pick = facility
	if pick != "" and _spare() >= BaseRules.upgrade_cost(mine, pick) * policy["build_at"]:
		session.team.start_building(mine["id"], pick)


# --- Race weekends ---

func _race() -> void:
	var career := session.career
	var goals := {}
	var special := SpecialEvents.find(career.event.get("id", ""))
	if special.is_empty():
		for goal: Dictionary in session.team.race_goals(career.player_team_id):
			goals[goal["slot"]] = goal["difficulty"]
	var entries: Array = session.team.race_entries(career.teams_in(career.player_series()))
	var mine: Array = entries.filter(func(e: Dictionary) -> bool: return e["is_player"]).map(func(e: Dictionary) -> String: return e["car_id"])
	var ranked := entries.duplicate()
	ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["rating"] > b["rating"])
	for i in ranked.size():
		if ranked[i]["car_id"] in mine and special.is_empty():
			_season["expected"].append(i + 1)
	var rows: Array
	if quick:
		var race := career.due_race()
		var result := QuickRace.run(race, entries, 30, "%d %s" % [career.career_seed, race["race_id"]])
		_hear(career.finish_race(result, session.team), goals)
		rows = result["classification"]
	else:
		_prepare()
		if not special.has("grid"):
			_qualify(mine)
		var sim := session.start_live("race") as RaceSim
		_watch(sim, mine)
		var done := session.finish_live()
		_hear(done["events"], goals)
		rows = done["result"]["classification"]
	for row: Dictionary in rows:
		if row["car_id"] in mine and special.is_empty():
			_season["places"].append(int(row["position"]))
			_season["grids"].append(int(row["grid"]))


## What the preparation screen fills in by itself, with this player's own setup and practice.
func _prepare() -> void:
	var career := session.career
	var sim := RaceSim.create(career.race_setup(session.team))
	for entry: Dictionary in RaceWeekend.mine(sim.setup):
		# Left out, the engineer's own guess is used.
		var choices := {"practice_id": policy["practice"], "practice": RaceWeekend.PRACTICE[policy["practice"]]["runs"].duplicate()}
		if policy["setup"] == "balanced":
			choices.merge({"gears": "neutral", "aero": "neutral"})
		elif policy["setup"] == "random":
			choices.merge({"gears": RaceSim.Rules.GEARS[luck.randi_range(0, 2)], "aero": RaceSim.Rules.AEROS[luck.randi_range(0, 2)]})
		RaceWeekend.choose(session, entry["car_id"], choices)
	sim = RaceSim.create(career.race_setup(session.team))
	for entry: Dictionary in RaceWeekend.mine(sim.setup):
		var tire := "steady"
		var least := INF
		for plan: Dictionary in sim.suggest_plans(entry["car_id"]):
			if plan["cost"] < least:
				least = plan["cost"]
				tire = plan["start_tire"]
		RaceWeekend.choose(session, entry["car_id"], {"start_tire": tire, "plan": RaceForecast.plans(sim, entry["car_id"], tire)[0]["stops"]})


func _qualify(mine: Array) -> void:
	var sim := session.start_live("qualifying") as QualifyingSim
	var slot: String = policy["qualifying"]
	if slot == "random":
		slot = QUALIFYING_RUNS.keys()[luck.randi_range(0, 2)]
	if slot == "engineer":
		for car_id: String in mine:
			sim.command({"type": "auto", "car_id": car_id, "value": "on"})
	else:
		_send_out(sim, mine, QUALIFYING_RUNS[slot])
	sim.run_to_end()
	session.finish_live()


## Sends both cars out at these shares of the session, one behind the other.
func _send_out(sim: QualifyingSim, mine: Array, runs: Array) -> void:
	var sent := {}
	var last := -INF
	while not sim.is_finished():
		for car_id: String in mine:
			var run: int = sent.get(car_id, 0)
			if run >= runs.size() or sim.t < runs[run] * sim.last_call or sim.t < last + 9.0:
				continue
			var call_ := {"type": "send", "car_id": car_id}.merged(QualifyingAdvice.run(sim, car_id))
			if policy["setup"] == "ideal":
				var advice := QualifyingAdvice.setup(sim, car_id)
				call_.merge({"gears": advice["gears"], "aero": advice["aero"]})
			# Refused until the car is back in the garage and ready.
			if sim.command(call_):
				sent[car_id] = run + 1
				last = sim.t
		sim.advance(1.0)


func _watch(sim: RaceSim, mine: Array) -> void:
	var calls := RaceCalls.new()
	var names := {}
	for car_id: String in mine:
		names[car_id] = car_id
	while not sim.is_finished():
		sim.advance(FAST_STEP_S)
		if sim.flag_time >= 0.0:
			sim.run_to_end()
			return
		for car_id: String in mine:
			_drive(sim, RaceForecast.car_of(sim, car_id))
		var call_ := calls.next(sim, sim.state(), names)
		if call_.is_empty():
			continue
		# The first answer is always what the engineer or driver suggests, the second is to ignore it.
		var answer := 0
		if policy["answers"] == "stay":
			answer = 0 if call_["options"][0]["id"] == "stay" else 1
		elif luck.randf() < policy["slips"]:
			answer = 1
		elif policy["answers"] == "random":
			answer = luck.randi_range(0, 1)
		elif call_["kind"] in ["trouble", "fuel"] and policy["pace"] == "attack":
			answer = 1
		elif call_["kind"] == "plan":
			answer = 0
		for command: Dictionary in call_["options"][answer]["commands"]:
			sim.command(command)


func _drive(sim: RaceSim, car: RefCounted) -> void:
	if car.done or car.status != car.Status.RACING:
		return
	var left: float = sim.laps - car.dist / sim.track.length
	var spare: float = car.fuel - left
	var want: int = car.pace
	match policy["pace"]:
		"attack":
			want = sim.Rules.Pace.ATTACK
		"finish":
			# Nothing is left to save for once the last stop is done and the flag is near.
			if not car.trouble and left < 0.25 * sim.laps and car.pit_tire < 0:
				want = sim.Rules.Pace.ATTACK if spare > 0.08 * minf(left, 1.5) else sim.Rules.Pace.STEADY
		"fuel":
			if not car.trouble:
				want = sim.Rules.Pace.ATTACK if spare > 0.08 * minf(left, 1.5) and car.wear < 0.8 else sim.Rules.Pace.STEADY
				if spare < -0.02 * left:
					want = sim.Rules.Pace.SAVE
	if want != car.pace:
		sim.command({"type": "pace", "car_id": car.car_id, "value": sim.Rules.PACES[want]})
	if policy["crew"] == "quick" and car.pit_tire >= 0 and not car.pit_quick:
		sim.command({"type": "pit", "car_id": car.car_id, "tire": sim.Rules.TIRES[car.pit_tire], "crew": "quick"})
