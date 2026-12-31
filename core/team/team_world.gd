class_name TeamWorld
extends RefCounted
## Everything that happens to teams between races, for every team in every series.
## No screens, no files, no clock. `state` is plain data, ready to be saved as JSON.
##
## Rules live in the other files in this folder; this one is the only door into them.
## Anything the player can do returns {ok, reason, ...}. Time passing returns a list of events:
## {type, team_id, text, data}.

const SAVE_VERSION := 3

## Fields holding whole numbers, which JSON would otherwise turn into decimals.
const WHOLE_NUMBERS := {
	"money": true, "salary": true, "seasons_left": true, "weeks_left": true, "weeks": true, "monthly": true, "bonus": true,
	"loan": true, "loan_weekly": true, "no_loan_until": true, "debt_weeks": true, "season_races": true, "season_weeks": true,
	"week": true, "season": true, "next_id": true, "tier": true, "age": true, "patience": true,
	"cooldown": true, "prospect_weeks": true, "races": true, "wins": true, "podiums": true, "hits": true,
	"place": true, "wind_tunnel": true, "design_studio": true, "factory": true, "simulator": true, "academy": true,
	"budget": true, "aero": true, "design": true, "manufacturing": true, "pay": true, "dilemma_week": true,
	"min_tier": true, "version": true, "right": true, "wrong": true, "n": true,
}
## News every player hears about, whichever team it concerns.
const PUBLIC_NEWS: Array[String] = ["driver_signed", "driver_retired"]

## Lists of money by category, whose values are all whole.
const MONEY_LISTS: Array[String] = ["ledger", "last_ledger", "month", "last_month"]

var state := {}
var rng: RandomNumberGenerator
var _events: Array = []


func _init(world_seed := 0) -> void:
	rng = RandomNumberGenerator.new()
	rng.seed = world_seed


# --- Making a world ---

## series: [{id, tier, team_count, races?}]. world: {teams, drivers, staff, sponsors}, the lists from data/.
## Anything `world` leaves out is made up, so tests need no files.
static func create(world_seed: int, series: Array, world: Dictionary = {}) -> TeamWorld:
	var w := TeamWorld.new(world_seed)
	w.state = {
		"version": SAVE_VERSION, "next_id": 1, "season": 1, "week": 0,
		"season_weeks": TeamBalance.DEFAULT_SEASON_WEEKS,
		"player_team_id": "", "series": {}, "teams": {}, "drivers": {}, "staff": {},
		"sponsor_book": [], "names": {}, "posts": [], "shortlists": {},
	}
	w.state.merge(RivalRules.new_state_fields())
	w.state.merge(Dilemmas.new_state_fields())
	for entry: Dictionary in series:
		w.state.series[entry.id] = {"tier": int(entry.tier), "races": int(entry.get("races", TeamBalance.DEFAULT_RACES[int(entry.tier)]))}
	WorldSetup.fill(w, series, world)
	for team: Dictionary in w.state.teams.values():
		SponsorRules.new_offers(w, team)
	w._events.clear()
	return w


## Choose which team the player runs, at the start of a career.
func set_player_team(team_id: String) -> void:
	assert(state.teams.has(team_id))
	state.player_team_id = team_id
	StaffRules.new_shortlists(self)


## Makes the player's own team, in place of the weakest in its series. Call before the career begins,
## then start the career with the team_id in the answer. See OwnTeam for `spec`.
func found_team(spec: Dictionary) -> Dictionary:
	return OwnTeam.found(self, spec)


# --- Looking things up ---

func player_team_id() -> String:
	return state.player_team_id

func season_weeks() -> int:
	return state.season_weeks

func season_races(series_id: String) -> int:
	return state.series[series_id].races

func week() -> int:
	return state.week

## How far through the season, 0 to 1.
func progress() -> float:
	return clampf(float(state.week) / state.season_weeks, 0.0, 1.0)

func team_ids() -> Array:
	return state.teams.keys()

## The live record, not a copy. Read it; change it only through the functions below.
func team(team_id: String) -> Dictionary:
	return state.teams[team_id]

func driver(driver_id: String) -> Dictionary:
	return state.drivers.get(driver_id, {})

func team_info(team_id: String) -> Dictionary:
	var t := team(team_id)
	return {"id": t.id, "name": t.name, "color": t.colors.ribbon, "series_id": t.series_id, "tier": t.tier}

func teams_in(series_id: String) -> Array:
	return state.teams.values().filter(func(t): return t.series_id == series_id)

func team_drivers(team_id: String) -> Array:
	var found: Array = []
	for car: Dictionary in team(team_id).cars:
		if car.driver_id != "":
			found.append(state.drivers[car.driver_id])
	return found

func academy_drivers(team_id: String) -> Array:
	return state.drivers.values().filter(func(d): return d.status == "academy" and d.team_id == team_id)

func free_agents() -> Array:
	return state.drivers.values().filter(func(d): return d.status == "free")

func staff_in(team_id: String, role: String) -> Dictionary:
	for s: Dictionary in state.staff.values():
		if s.team_id == team_id and s.role == role:
			return s
	return {}

func staff_skill(team_id: String, role: String) -> float:
	var s := staff_in(team_id, role)
	return StaffRules.STAND_IN_SKILL if s.is_empty() else s.skill

## How well a race engineer of this skill forecasts, with the simulator's help.
func forecast_skill(engineer: float, simulator_level: int) -> float:
	return minf(100.0, engineer + 1.5 * simulator_level)

## How well the pit crew works in a race under a chief of this skill.
func crew_skill(t: Dictionary, chief: float) -> float:
	return (t.pit_crew + chief) / 2.0

## 0 to 100 for one car and its driver together.
func car_rating(t: Dictionary, car_index: int) -> float:
	var rating := CarRules.overall(t.car) * 0.55
	var driver_id: String = t.cars[car_index].driver_id
	return rating + (DriverRules.overall(state.drivers[driver_id].skills) * 0.45 if driver_id != "" else 0.0)

func strength(t: Dictionary) -> float:
	return (car_rating(t, 0) + car_rating(t, 1)) / 2.0

## Team ids in a series, strongest first.
func ranked_teams(series_id: String) -> Array:
	var scored: Array = teams_in(series_id).map(func(t): return [strength(t), t.id])
	scored.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	return scored.map(func(pair): return pair[1])

func strength_rank(team_id: String) -> int:
	return ranked_teams(team(team_id).series_id).find(team_id) + 1

## Each side of the team out of 100, for the home screen: drivers, young_drivers, engineers, car and headquarters.
func scores(team_id: String) -> Dictionary:
	var t := team(team_id)
	var drivers := 0.0
	for d: Dictionary in team_drivers(team_id):
		drivers += DriverRules.overall(d.skills) / t.cars.size()
	# As good as the most promising one looks to the team's scouts.
	var young := 0.0
	for d: Dictionary in academy_drivers(team_id):
		var likely := DriverRules.potential_range(self, t, d)
		young = maxf(young, (DriverRules.overall(d.skills) + (likely.low + likely.high) / 2.0) / 2.0)
	var engineers := 0.0
	for department: String in TeamBalance.DEPARTMENTS:
		engineers += staff_skill(team_id, department) / TeamBalance.DEPARTMENTS.size()
	var levels := 0
	for facility: String in TeamBalance.FACILITIES:
		levels += BaseRules.level(t, facility)
	return {"drivers": drivers, "young_drivers": young, "engineers": engineers, "car": CarRules.overall(t.car),
		"headquarters": 100.0 * levels / (TeamBalance.FACILITIES.size() * TeamBalance.FACILITY_MAX)}

func teams_by_strength() -> Array:
	var scored: Array = state.teams.values().map(func(t): return [strength(t), t.id])
	scored.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	return scored.map(func(pair): return state.teams[pair[1]])


# --- Races ---

## Two `entry` shapes per team (docs/ARCHITECTURE.md), plus `rating` and `driver_id` for quick scoring.
func race_entries(for_team_ids: Array) -> Array:
	var entries: Array = []
	for team_id: String in for_team_ids:
		var t := team(team_id)
		for i in t.cars.size():
			var d: Dictionary = state.drivers[t.cars[i].driver_id]
			var who := {"id": d.id, "name": d.name, "code": d.code, "trust": d.trust, "honesty": d.honesty,
				"radio": d.radio.duplicate()}
			who.merge(d.skills)
			var engineer := staff_in(t.id, "race_engineer")
			var chief := staff_in(t.id, "crew_chief")
			if engineer.get("trait", "") == "calm_voice":
				who.nerve = minf(100.0, who.nerve + 6.0)
			entries.append({
				"car_id": t.cars[i].car_id, "team_id": t.id, "team_name": t.name, "color": t.colors.ribbon,
				"paint": t.colors.primary, "trim": t.colors.secondary, "is_player": t.id == state.player_team_id, "driver_id": d.id, "rating": car_rating(t, i),
				"driver": who, "car": t.car.duplicate(),
				"crew": {
					"engineer": forecast_skill(staff_skill(t.id, "race_engineer"), BaseRules.level(t, "simulator")),
					"pit_crew": crew_skill(t, staff_skill(t.id, "crew_chief")),
					"engineer_trait": engineer.get("trait", ""), "chief_trait": chief.get("trait", ""),
				},
				"habits": t.habits.duplicate(), "style": RivalRules.STYLES.get(t.id, ""), "reads": RivalRules.reads(self, t),
			})
	return entries


## result: a race_result, or just {classification: [{driver_id, team_id, position, dnf?, ...}]}.
func on_race_result(result: Dictionary, ctx: Dictionary = {}) -> Array:
	_read_context(ctx)
	var rows: Array = result.classification
	var finishes := {}
	var expected: Array = []
	var starts := {}
	for row: Dictionary in rows:
		if not finishes.has(row.team_id):
			finishes[row.team_id] = []
		if int(row.get("grid", 0)) > 0:
			starts[row.team_id] = mini(int(row.grid), starts.get(row.team_id, 999))
		if not row.get("dnf", false):
			finishes[row.team_id].append(int(row.position))
		var car := _car_index(row)
		if car >= 0:
			expected.append([car_rating(team(row.team_id), car), row.driver_id])
	expected.sort_custom(func(a, b): return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	var expected_ids: Array = expected.map(func(pair): return pair[1])
	for row: Dictionary in rows:
		var t := team(row.team_id)
		var car := _car_index(row)
		var purse := MoneyRules.race_purse(self, t) / 2.0
		MoneyRules.book(t, int(purse * TeamBalance.position_share(int(row.position), rows.size(), 1.6)), "race_prizes")
		var dnf: bool = row.get("dnf", false)
		if dnf:
			var crash: bool = row.get("dnf_cause", "") == "crash"
			var share := TeamBalance.CRASH_REPAIR if crash else TeamBalance.BREAKDOWN_REPAIR
			MoneyRules.book(t, -TeamBalance.money(share, t.tier), "repairs")
		if car >= 0:
			DriverRules.after_race(state.drivers[row.driver_id], row, expected_ids.find(row.driver_id) + 1, result.get("wet", false))
	for team_id: String in finishes:
		var t := team(team_id)
		finishes[team_id].sort()
		var hoped := 999
		for car: Dictionary in t.cars:
			hoped = mini(hoped, expected_ids.find(car.driver_id) + 1)
		var first: Array = rows.filter(func(row: Dictionary) -> bool: return row.team_id == team_id)
		first.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.position < b.position)
		PopularityRules.after_race(self, t, finishes[team_id], hoped, state.drivers.get(first[0].driver_id, {}).get("name", t.name))
	for team_id: String in finishes:
		team(team_id).season_races += 1
		SponsorRules.after_race(self, team(team_id), finishes, starts)
	RivalRules.after_race(self, result)
	return _take_events()


## Pays a special event's fee. `terms` in both comes from SpecialEvents.terms().
func enter_event(team_id: String, terms: Dictionary) -> Dictionary:
	return _answer(EventRules.enter(self, team(team_id), terms.fee))


## A special event the player's team ran. No points, no sponsors, and rivals are left as they were.
func on_event_result(result: Dictionary, terms: Dictionary) -> Array:
	EventRules.after_event(self, team(state.player_team_id), result, terms)
	return _take_events()


func _car_index(row: Dictionary) -> int:
	var cars: Array = team(row.team_id).cars
	for i in cars.size():
		if cars[i].driver_id == row.driver_id:
			return i
	return -1


# --- Time passing ---

## ctx: {season, week, season_weeks, races_by_series: {series_id: count}, series_of?, player_team_id?}.
## Weeks count from 1.
func advance_week(ctx: Dictionary) -> Array:
	_read_context(ctx)
	if not ctx.has("week"):
		state.week += 1
	for t: Dictionary in state.teams.values():
		MoneyRules.pass_week(self, t)
		BaseRules.advance(self, t)
		DepartmentRules.advance(self, t)
		PopularityRules.advance(t)
	for d: Dictionary in state.drivers.values():
		DriverRules.advance(self, d)
		DriverMarket.advance_prospect(self, d)
	if MoneyRules.is_month_end(self, state.week):
		_close_month()
	Dilemmas.advance(self)
	for t: Dictionary in teams_by_strength():
		if t.id != state.player_team_id:
			TeamAI.run_week(self, t)
	for t: Dictionary in state.teams.values():
		MoneyRules.check_debt(self, t)
	return _take_events()


func _close_month() -> void:
	for t: Dictionary in state.teams.values():
		MoneyRules.close_month(self, t)
		DepartmentRules.month_end(self, t)
	StaffRules.new_shortlists(self)


func _read_context(ctx: Dictionary) -> void:
	for key: String in ["season", "week", "season_weeks"]:
		if ctx.has(key):
			state[key] = int(ctx[key])
	for series_id: String in ctx.get("races_by_series", {}):
		var races := int(ctx.races_by_series[series_id])
		if races != season_races(series_id):
			var before := season_races(series_id)
			state.series[series_id].races = races
			for t: Dictionary in teams_in(series_id):
				SponsorRules.spread_over(t, before, races)
	if ctx.has("player_team_id"):
		state.player_team_id = ctx.player_team_id
	for team_id: String in ctx.get("series_of", {}):
		_set_series(team(team_id), ctx.series_of[team_id])


func _set_series(t: Dictionary, series_id: String) -> void:
	t.series_id = series_id
	t.tier = state.series[series_id].tier


## summary: {season, standings: {series_id: [team_id, best first]}, next_series_of: {team_id: series_id},
## next_rules: {car_effects: {power: 0.9, ...}}}.
func on_season_end(summary: Dictionary) -> Array:
	# Nothing is left to settle unless a season stopped early.
	for t: Dictionary in state.teams.values():
		MoneyRules.close_month(self, t)
	for series_id: String in summary.standings:
		var order: Array = summary.standings[series_id]
		for i in order.size():
			var t := team(order[i])
			var share := TeamBalance.position_share(i + 1, order.size(), 1.5)
			var prize := int(TeamBalance.money(TeamBalance.FINAL_PRIZE, t.tier) * share)
			MoneyRules.book(t, prize, "final_prize")
			note("final_prize", t.id, "%s finished %d in the standings." % [t.name, i + 1], {"amount": prize, "position": i + 1})
			SponsorRules.season_end(self, t, i + 1)
			PopularityRules.season_end(t, i + 1, order.size())

	# Birthdays and contracts first, while everyone is still where they raced.
	DriverRules.new_season(self)
	DriverMarket.settle(self)
	StaffRules.new_season(self)

	var effects: Dictionary = summary.get("next_rules", {}).get("car_effects", {})
	state.week = 0
	state.season = int(summary.get("season", state.season)) + 1
	for t: Dictionary in state.teams.values():
		CarRules.new_season(t, effects)
		StaffRules.drill_crew(self, t)
		t.last_ledger = t.ledger
		t.ledger = {}
		t.season_races = 0
	var next_series: Dictionary = summary.get("next_series_of", {})
	for team_id: String in next_series:
		_change_tier(team(team_id), next_series[team_id])
	DriverRules.refill_market(self)
	StaffRules.refill_market(self)
	DriverMarket.fill_empty_seats(self)
	DriverMarket.find_prospects(self)
	for t: Dictionary in state.teams.values():
		SponsorRules.new_offers(self, t)
	StaffRules.new_shortlists(self)
	Dilemmas.new_season(self)
	return _take_events()


func _change_tier(t: Dictionary, series_id: String) -> void:
	var before: int = t.tier
	_set_series(t, series_id)
	if t.tier == before:
		return
	# Known in the old series, a newcomer in the new one.
	t.popularity = lerpf(t.popularity, 35.0 if t.tier > before else 65.0, 0.5)
	# The same share of a usual month, at the new series' prices.
	t.budget = mini(DepartmentRules.most_budget(t.tier),
		TeamBalance.round_money(t.budget * TeamBalance.TIER_MONEY[t.tier] / TeamBalance.TIER_MONEY[before]))
	if t.tier > before:
		MoneyRules.book(t, TeamBalance.money(TeamBalance.PROMOTION_GRANT, t.tier), "promotion_grant")
		CarRules.catch_up(t, TeamBalance.PROMOTION_PARTS)
		note("promotion_terms", t.id, "The series gives promoted teams a grant and helps their car catch up.")
		return
	MoneyRules.book(t, TeamBalance.money(TeamBalance.PARACHUTE, before), "relegation_support")
	CarRules.cut_back(t, TeamBalance.RELEGATION_PARTS)
	var cut := 1.0 - TeamBalance.RELEGATION_PAY_CUT
	for d: Dictionary in team_drivers(t.id):
		if DriverMarket.above_team(t, DriverRules.overall(d.skills)) > TeamBalance.RELEGATION_LEAVE:
			note("driver_left", t.id, "%s has left to race at a higher level." % d.name, {"driver_id": d.id})
			# Pays the team for the seasons cut short, and won't be back in the same car next week.
			MoneyRules.book(t, DriverMarket.severance(self, d), "transfer_fees")
			DriverMarket.vacate(self, d)
			d.cooldown = TeamBalance.TALKS_COOLDOWN
			continue
		d.contract.salary = maxi(TeamBalance.MIN_SALARY, TeamBalance.round_money(d.contract.salary * cut))
	for role: String in TeamBalance.STAFF_ROLES:
		var s := staff_in(t.id, role)
		if not s.is_empty():
			s.salary = maxi(TeamBalance.MIN_SALARY, TeamBalance.round_money(s.salary * cut))
			s.seasons_left = mini(s.seasons_left, 1)
	note("relegation_terms", t.id, "Relegation cut wages by %d%%, and staff contracts now end after this season. The car was cut back to fit this series' rules." % int(TeamBalance.RELEGATION_PAY_CUT * 100))


# --- Going broke and starting again ---

func is_broke(team_id: String) -> bool:
	return MoneyRules.is_broke(team(team_id))


## The player leaves old_team_id to a computer owner and takes over new_team_id with a clean slate.
func change_player_team(old_team_id: String, new_team_id: String) -> Array:
	for team_id: String in [old_team_id, new_team_id]:
		var t := team(team_id)
		t.erase("no_loan_until")
		t.loan = 0
		t.loan_weekly = 0
		t.debt_weeks = 0
		t.month = {}
		var share := TeamBalance.NEW_JOB_MONEY if team_id == new_team_id else TeamBalance.START_MONEY
		var top_up: int = TeamBalance.money(share, t.tier) - t.money
		if top_up > 0:
			MoneyRules.book(t, top_up, "owner_help")
	set_player_team(new_team_id)
	team(new_team_id).budget_set = false
	team(new_team_id).no_loan_until = state.season + 1
	# Fans and sponsors remember how the last job ended.
	PopularityRules.change(team(new_team_id), -TeamBalance.NEW_JOB_DOUBT)
	Dilemmas.new_season(self)
	state.dilemma_week += state.week
	state.posts = []
	note("new_job", new_team_id, "You are now in charge of %s. Fans and sponsors will need convincing after how the last job ended." % team(new_team_id).name)
	return _take_events()


# --- What the player can do ---

## What the departments may spend each month, and each one's share in whole percent, adding up to 100.
func set_budget(team_id: String, monthly: int, split: Dictionary) -> Dictionary:
	return _answer(DepartmentRules.set_budget(self, team(team_id), monthly, split))

## What a budget would bring in a month: {department: {spend, gains: {area: points}}}. Costs nothing to ask.
func budget_outlook(team_id: String, monthly: int, split: Dictionary) -> Dictionary:
	return DepartmentRules.outlook(self, team(team_id), monthly, split)

func start_building(team_id: String, facility: String) -> Dictionary:
	return _answer(BaseRules.start_upgrade(self, team(team_id), facility))

func sign_sponsor(team_id: String, offer_id: String) -> Dictionary:
	return _answer(SponsorRules.sign(self, team(team_id), offer_id))

## People this team could hire for a job, best first. For a department, that is this month's short list.
func candidates(team_id: String, role: String) -> Array:
	return StaffRules.candidates(self, team(team_id), role)

## Turn down everyone on a department's short list. New names come next month.
func reject_candidates(team_id: String, role: String) -> Dictionary:
	return _answer(StaffRules.reject(self, team(team_id), role))

func hire_staff(team_id: String, staff_id: String, seasons: int) -> Dictionary:
	return _answer(StaffRules.hire(self, team(team_id), staff_id, seasons))

func renew_staff(team_id: String, staff_id: String, seasons: int) -> Dictionary:
	return _answer(StaffRules.renew(self, team(team_id), staff_id, seasons))

## What a driver would want for {seasons, lead, start: "now" or "next"}. Costs nothing to ask.
func ask_driver(team_id: String, driver_id: String, offer: Dictionary) -> Dictionary:
	return DriverMarket.ask(self, team(team_id), driver_id, offer)

## The same, with `salary`, and `replaces` (a driver id) when it starts now.
func offer_driver(team_id: String, driver_id: String, offer: Dictionary) -> Dictionary:
	return _answer(DriverMarket.make_offer(self, team(team_id), driver_id, offer))

## ask_driver plus everything else that could stop the offer, and its whole up-front `cost`.
func quote_driver(team_id: String, driver_id: String, offer: Dictionary) -> Dictionary:
	return DriverMarket.quote(self, team(team_id), driver_id, offer)

func release_cost(team_id: String, driver_id: String) -> Dictionary:
	return DriverMarket.release_cost(self, team(team_id), driver_id)

func release_driver(team_id: String, driver_id: String) -> Dictionary:
	return _answer(DriverMarket.release(self, team(team_id), driver_id))

func train_driver(team_id: String, driver_id: String, skill: String) -> Dictionary:
	return _answer(DriverRules.set_focus(self, team(team_id), driver_id, skill))

func join_academy(team_id: String, driver_id: String) -> Dictionary:
	return _answer(DriverMarket.join_academy(self, team(team_id), driver_id))

func take_loan(team_id: String) -> Dictionary:
	return _answer(MoneyRules.take_loan(self, team(team_id)))

func money_forecast(team_id: String) -> Dictionary:
	return MoneyRules.forecast(self, team(team_id))

## This month's regular income, costs and profit. See MoneyRules.month().
func money_month(team_id: String) -> Dictionary:
	return MoneyRules.month(self, team(team_id))

## What each sponsor asks of the next race, main sponsor first. See SponsorRules.goals().
func race_goals(team_id: String) -> Array:
	return SponsorRules.goals(team(team_id))

## The question waiting for the player, or {}. See Dilemmas.
func dilemma() -> Dictionary:
	return state.dilemma

## 0 or 1.
func answer_dilemma(choice: int) -> Dictionary:
	return _answer(Dilemmas.answer(self, team(state.player_team_id), choice))

## What fans, the press and sponsors have said about the player's team, newest first.
func posts() -> Array:
	return state.posts

## Overall now, and the range their best might fall in, as this team's scouts see it.
func driver_report(team_id: String, driver_id: String) -> Dictionary:
	var d: Dictionary = state.drivers[driver_id]
	return {"overall": DriverRules.overall(d.skills), "potential": DriverRules.potential_range(self, team(team_id), d)}


## What the player has noticed about a rival: {races, notes: [text], reads_you: text}.
func rival_notes(team_id: String) -> Dictionary:
	return RivalRules.notebook(self, team_id)


## Things worth the player's attention now: [{type, text, id}].
func to_do(team_id: String) -> Array:
	var t := team(team_id)
	var list: Array = []
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		if t.sponsors[slot].is_empty() and t.sponsor_offers.any(func(o): return o.slot == slot):
			list.append({"type": "sponsor", "text": "Choose a sponsor for an empty space.", "id": slot})
	if not t.budget_set:
		list.append({"type": "budget", "text": "Decide how much the departments may spend.", "id": ""})
	for role: String in TeamBalance.STAFF_ROLES:
		var s := staff_in(team_id, role)
		if s.is_empty():
			list.append({"type": "staff_empty", "text": "Hire %s." % StaffRules.JOBS[role], "id": role})
		elif s.seasons_left == 1:
			list.append({"type": "staff_contract", "text": "%s's contract ends this season." % s.name, "id": s.id})
	for d: Dictionary in team_drivers(team_id):
		if d.contract.stand_in:
			list.append({"type": "stand_in", "text": "%s is only standing in." % d.name, "id": d.id})
		elif d.next.is_empty() and d.contract.seasons_left == 1:
			list.append({"type": "driver_contract", "text": "%s's contract ends this season." % d.name, "id": d.id})
	for d: Dictionary in state.drivers.values():
		if d.status == "prospect" and d.team_id == team_id:
			list.append({"type": "prospect", "text": "%s could join the academy." % d.name, "id": d.id})
	return list


# --- Saving ---

func to_dict() -> Dictionary:
	var saved: Dictionary = state.duplicate(true)
	# As text: JSON can't hold numbers this large exactly.
	saved.rng = {"seed": str(rng.seed), "state": str(rng.state)}
	return saved


static func from_dict(saved: Dictionary) -> TeamWorld:
	var luck: Dictionary = saved.get("rng", {"seed": "0", "state": "0"})
	var w := TeamWorld.new()
	w.rng.seed = str(luck.seed).to_int()
	w.rng.state = str(luck.state).to_int()
	w.state = _whole(saved.duplicate(true))
	w.state.erase("rng")
	return w


## Brings teams saved by an older version up to date, one version at a time.
static func migrate(saved: Dictionary, from_version: int) -> Dictionary:
	return TeamMigration.migrate(saved, from_version)


static func _whole(value: Variant) -> Variant:
	if value is Dictionary:
		for key: String in value:
			var inner: Variant = value[key]
			if inner is float and (WHOLE_NUMBERS.has(key) or key.ends_with("_id")):
				value[key] = int(inner)
			elif key in MONEY_LISTS and inner is Dictionary:
				for category: String in inner:
					inner[category] = int(inner[category])
			else:
				_whole(inner)
	elif value is Array:
		for inner: Variant in value:
			_whole(inner)
	return value


## Problems that would break the game, for checking a save as it loads. Empty when all is well.
func validate() -> Array[String]:
	return WorldCheck.problems(state)


# --- For the other files in this folder ---

func new_id(prefix: String) -> String:
	var id := "%s%d" % [prefix, state.next_id]
	state.next_id += 1
	return id

func names_taken() -> Dictionary:
	return state.names

func forget_person(person: Dictionary) -> void:
	state.names.erase(person.name)

func pick_sponsor(kind: String, tier: int, taken: Array = []) -> Dictionary:
	var fits: Array = state.sponsor_book.filter(func(s): return s.kind == kind and s.min_tier <= tier and s.id not in taken)
	if fits.is_empty():
		return {"id": "", "name": TeamNames.sponsor(rng)}
	return fits[rng.randi_range(0, fits.size() - 1)]

func refuse(reason: String) -> Dictionary:
	return {"ok": false, "reason": reason}

## Keep news only if the player would hear it: their own team's, or public news.
func note(type: String, team_id: String, text: String, data: Dictionary = {}) -> void:
	if team_id == state.player_team_id or type in PUBLIC_NEWS:
		_events.append({"type": type, "team_id": team_id, "text": text, "data": data})

func _answer(result: Dictionary) -> Dictionary:
	result.events = _take_events()
	return result

func _take_events() -> Array:
	var taken := _events
	_events = []
	return taken
