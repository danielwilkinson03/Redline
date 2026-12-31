class_name DriverMarket
extends RefCounted
## Contracts and hiring. The player and computer teams use exactly these functions.
##
## An offer is {salary, seasons, lead, start, replaces}:
## - start "now": for free agents and your own academy. `replaces` names who gives up the seat.
## - start "next": from next season, for anyone, once the market opens mid-season.
##   Your own drivers can renew at any time.


## Trust lost by a driver told their contract is being cut short.
const RELEASE_TRUST := 20.0
## Below this, a driver won't sign with the team again.
const LEAST_TRUST := 15.0
## What number one status is worth to a driver, as a share of the pay they ask.
const LEAD_DISCOUNT := 0.9


static func market_pay(overall: float, age: int, potential: float) -> int:
	var pay := TeamBalance.UNIT * TeamBalance.DRIVER_PAY * exp((overall - 38.0) * 0.052)
	if age < 26:
		pay *= 1.0 + clampf((potential - overall) * 0.008, 0.0, 0.3)
	return maxi(TeamBalance.MIN_SALARY, TeamBalance.round_money(pay))


static func market_open(w: TeamWorld) -> bool:
	return w.progress() >= TeamBalance.MARKET_OPENS


## Drivers who will have a seat at this team next season.
static func next_lineup(w: TeamWorld, team_id: String) -> Array:
	var ids: Array = []
	for d: Dictionary in w.state.drivers.values():
		if not d.next.is_empty():
			if d.next.team_id == team_id:
				ids.append(d.id)
		elif d.status == "race" and d.team_id == team_id and d.contract.seasons_left > 1:
			ids.append(d.id)
	return ids


static func has_lead(w: TeamWorld, team_id: String, start: String, ignoring: Array) -> bool:
	for d: Dictionary in w.state.drivers.values():
		if d.id in ignoring:
			continue
		if start == "now" and d.status == "race" and d.team_id == team_id and d.contract.lead:
			return true
		if start == "next":
			if not d.next.is_empty():
				if d.next.team_id == team_id and d.next.lead:
					return true
			elif d.status == "race" and d.team_id == team_id and d.contract.lead and d.contract.seasons_left > 1:
				return true
	return false


## How far above this team's usual level a driver is.
static func above_team(team: Dictionary, overall: float) -> float:
	return overall - (TeamBalance.DRIVER_MEAN[team.tier] + (team.popularity - 50.0) * 0.08)


static func wants_stronger_team(team: Dictionary, d: Dictionary) -> bool:
	return above_team(team, DriverRules.overall(d.skills)) > (26.0 if d.team_id == team.id else 15.0)


## What a driver wants, and whether they would come at all: {ok, reason} or {ok, salary, fee, payoff}.
## `fee` goes to a rival team; `payoff` goes to the driver named in `replaces`.
## `seat_known` skips the check for a free seat, for callers that have just made it.
static func ask(w: TeamWorld, team: Dictionary, driver_id: String, offer: Dictionary, seat_known := false) -> Dictionary:
	if not w.state.drivers.has(driver_id):
		return w.refuse("That driver is no longer racing.")
	var d: Dictionary = w.state.drivers[driver_id]
	var start: String = offer.get("start", "next")
	var seasons := int(offer.get("seasons", 1))
	var lead := bool(offer.get("lead", false))
	var mine: bool = d.team_id == team.id
	if seasons < 1 or seasons > 3:
		return w.refuse("Contracts last one to three seasons.")
	if start not in ["now", "next"]:
		return w.refuse("A contract starts now or next season.")
	if d.status in ["academy", "prospect"] and not mine:
		return w.refuse("%s belongs to another team's academy." % d.name)
	if d.status == "prospect":
		return w.refuse("%s has to join the academy first." % d.name)
	if not d.next.is_empty():
		return w.refuse("%s has already signed for next season." % d.name)
	if d.cooldown > 0:
		return w.refuse("%s has broken off talks for %d more weeks." % [d.name, d.cooldown])
	if start == "now" and not (d.status == "free" or (mine and d.status == "academy")):
		return w.refuse("%s is under contract this season." % d.name)
	if start == "next":
		if not mine and not market_open(w):
			return w.refuse("Deals for next season open halfway through this one.")
		if not seat_known:
			var lineup := next_lineup(w, team.id)
			if driver_id not in lineup and lineup.size() >= 2:
				return w.refuse("Both seats for next season are taken.")
	var replaced: Array = [driver_id, offer.get("replaces", "")] if start == "now" else [driver_id]
	if lead and (has_lead(w, team.id, start, replaced)
			or (start == "now" and seasons > 1 and has_lead(w, team.id, "next", replaced))):
		return w.refuse("Another driver has been promised number one status.")

	var now := DriverRules.overall(d.skills)
	var gap := above_team(team, now)
	if mine and d.status == "race" and d.trust < LEAST_TRUST:
		return w.refuse("%s doesn't trust the team and won't sign again." % d.name)
	if wants_stronger_team(team, d):
		return w.refuse("%s wants a stronger team." % d.name)
	var pay := float(market_pay(now, d.age, DriverRules.overall(d.potential)))
	pay *= clampf(1.0 + gap * 0.025, 0.8, 1.7)
	if mine:
		pay *= 0.75 if d.status == "academy" else 1.15 - 0.003 * d.trust
	if lead:
		pay *= LEAD_DISCOUNT
	if seasons == 1:
		pay *= 1.05
	elif seasons == 3:
		pay *= 1.08 if d.age < 26 else 0.95
	var payoff := 0
	if start == "now" and w.state.drivers.has(offer.get("replaces", "")):
		payoff = severance(w, w.state.drivers[offer.replaces])
	return {
		"ok": true, "payoff": payoff, "salary": maxi(TeamBalance.MIN_SALARY, TeamBalance.round_money(pay)),
		"fee": buyout_fee(w, team, d) if start == "next" else 0,
	}


## Paid to a driver's current team to take them before their contract runs out.
static func buyout_fee(_w: TeamWorld, team: Dictionary, d: Dictionary) -> int:
	if d.status != "race" or d.team_id == team.id or d.contract.seasons_left <= 1:
		return 0
	var market := market_pay(DriverRules.overall(d.skills), d.age, DriverRules.overall(d.potential))
	return TeamBalance.round_money(maxf(market * 0.4, d.contract.salary * (d.contract.seasons_left - 1) * 0.6))


## What it costs to drop a driver today: half of all the pay they were still promised.
static func severance(w: TeamWorld, d: Dictionary) -> int:
	if d.contract.is_empty() or d.contract.get("stand_in", false):
		return 0
	var owed: float = d.contract.salary * maxf(0.0, d.contract.seasons_left - w.progress())
	if not d.next.is_empty():
		# The next deal replaces whatever was left after this season. A rival pays for its own.
		owed = d.contract.salary * (1.0 - w.progress())
		if d.next.team_id == d.team_id:
			owed += d.next.salary * d.next.seasons_left
	return TeamBalance.round_money(owed * TeamBalance.SEVERANCE)


## Everything that could stop an offer, and all it would cost up front, before making it:
## {ok, reason} or what ask() gives plus {cost, car_index, leaving}.
static func quote(w: TeamWorld, team: Dictionary, driver_id: String, offer: Dictionary) -> Dictionary:
	var wants := ask(w, team, driver_id, offer)
	if not wants.ok:
		return wants
	var car_index := -1
	var leaving := {}
	var cost: int = wants.fee
	var start: String = offer.get("start", "next")
	if start == "now":
		for i in team.cars.size():
			if team.cars[i].driver_id == offer.get("replaces", ""):
				car_index = i
		if car_index < 0:
			return w.refuse("Choose whose seat the new driver takes.")
		if team.cars[car_index].driver_id != "":
			leaving = w.state.drivers[team.cars[car_index].driver_id]
		var staying := next_lineup(w, team.id).filter(func(id): return id != leaving.get("id", "") and id != driver_id)
		if int(offer.get("seasons", 1)) > 1 and staying.size() >= 2:
			return w.refuse("Both seats for next season are taken, so offer one season only.")
		if not leaving.is_empty():
			cost += severance(w, leaving)
	if cost > 0 and team.money < cost:
		return w.refuse("There isn't enough money for the fees.")
	wants.merge({"cost": cost, "car_index": car_index, "leaving": leaving})
	return wants


## The chance, 0 to 1, that a driver takes this share of what they asked for.
static func accept_chance(ratio: float) -> float:
	if ratio >= 1.0:
		return 1.0
	return 0.7 * pow((ratio - 0.75) / 0.25, 2.0) if ratio >= 0.75 else 0.0


## Returns {ok, accepted, ...}. ok is false when the offer couldn't be made at all.
static func make_offer(w: TeamWorld, team: Dictionary, driver_id: String, offer: Dictionary) -> Dictionary:
	var wants := quote(w, team, driver_id, offer)
	if not wants.ok:
		return wants
	var d: Dictionary = w.state.drivers[driver_id]
	var start: String = offer.get("start", "next")
	var salary := int(offer.get("salary", wants.salary))
	var car_index: int = wants.car_index
	var leaving: Dictionary = wants.leaving
	var cost: int = wants.cost
	var ratio: float = float(salary) / wants.salary
	var chance := accept_chance(ratio)
	var accepted := chance >= 1.0
	if not accepted and chance > 0.0:
		accepted = w.rng.randf() < chance
	if not accepted:
		d.patience -= 1
		if d.team_id == team.id and ratio < 0.75:
			d.trust = maxf(0.0, d.trust - 4.0)
		if d.patience <= 0:
			d.cooldown = TeamBalance.TALKS_COOLDOWN
		return {"ok": true, "accepted": false, "wants": wants.salary, "patience": maxi(0, d.patience),
			"reason": "%s turned it down." % d.name}

	var terms := {
		"salary": salary, "seasons_left": int(offer.get("seasons", 1)),
		"lead": bool(offer.get("lead", false)), "stand_in": false,
	}
	if start == "now":
		if not leaving.is_empty():
			MoneyRules.book(team, -severance(w, leaving), "payoffs")
			if leaving.next.get("team_id", "") == team.id:
				leaving.next = {}
			vacate(w, leaving)
		join(w, team, car_index, d, terms)
	else:
		if wants.fee > 0:
			MoneyRules.book(team, -wants.fee, "transfer_fees")
			MoneyRules.book(w.team(d.team_id), wants.fee, "transfer_fees")
			w.note("driver_bought_out", d.team_id, "%s will leave for %s next season." % [d.name, team.name],
				{"driver_id": d.id, "fee": wants.fee, "to_team_id": team.id})
		elif d.team_id not in ["", team.id]:
			w.note("driver_leaving", d.team_id, "%s has signed for %s next season." % [d.name, team.name],
				{"driver_id": d.id, "to_team_id": team.id})
		d.next = terms
		d.next.team_id = team.id
	w.note("driver_signed", team.id, "%s has signed with %s%s." % [d.name, team.name, "" if start == "now" else " for next season"],
		{"driver_id": d.id, "start": start, "salary": salary})
	return {"ok": true, "accepted": true, "salary": salary, "fee": cost}


## Take a seat at a team, straight away.
static func join(_w: TeamWorld, team: Dictionary, car_index: int, d: Dictionary, terms: Dictionary) -> void:
	if d.team_id != team.id:
		d.trust = 50.0
	if terms.lead:
		d.trust = minf(100.0, d.trust + 5.0)
	d.team_id = team.id
	d.status = "race"
	d.contract = terms
	d.prospect_weeks = 0
	team.cars[car_index].driver_id = d.id


## Leave whatever team they are on. A deal already signed for next season still stands.
static func vacate(w: TeamWorld, d: Dictionary) -> void:
	Dilemmas.driver_gone(w, d.id)
	if d.team_id != "":
		for car: Dictionary in w.team(d.team_id).cars:
			if car.driver_id == d.id:
				car.driver_id = ""
	d.team_id = ""
	d.status = "free"
	d.contract = {}
	d.focus = ""
	d.prospect_weeks = 0


## What release() would cost: {ok, cost} or {ok, reason}.
static func release_cost(w: TeamWorld, team: Dictionary, driver_id: String) -> Dictionary:
	var d: Dictionary = w.state.drivers.get(driver_id, {})
	if d.is_empty() or d.team_id != team.id:
		return w.refuse("That driver isn't on the team.")
	if d.status != "race":
		var payoff := 0 if d.next.get("team_id", "") != team.id else severance(w, d)
		if payoff > 0 and team.money < payoff:
			return w.refuse("There isn't enough money to end that contract.")
		return {"ok": true, "cost": payoff}
	if d.next.get("team_id", team.id) != team.id:
		return w.refuse("%s is already leaving." % d.name)
	var seasons: int = d.contract.seasons_left - 1
	if not d.next.is_empty():
		seasons = d.next.seasons_left
	if seasons <= 0:
		return w.refuse("%s is already out of contract at the end of the season." % d.name)
	var salary: int = d.contract.salary if d.next.is_empty() else d.next.salary
	var cost := TeamBalance.round_money(salary * seasons * TeamBalance.SEVERANCE)
	if team.money < cost:
		return w.refuse("There isn't enough money to end that contract.")
	return {"ok": true, "cost": cost}


## End a longer contract when this season does. The payoff covers the seasons cut short.
static func release(w: TeamWorld, team: Dictionary, driver_id: String) -> Dictionary:
	var answer := release_cost(w, team, driver_id)
	if not answer.ok:
		return answer
	var d: Dictionary = w.state.drivers[driver_id]
	MoneyRules.book(team, -answer.cost, "payoffs")
	if d.status != "race":
		if d.next.get("team_id", "") == team.id:
			d.next = {}
		vacate(w, d)
		return answer
	d.contract.seasons_left = 1
	d.next = {}
	d.trust = maxf(0.0, d.trust - RELEASE_TRUST)
	return answer


# --- Academy ---

static func join_academy(w: TeamWorld, team: Dictionary, driver_id: String) -> Dictionary:
	var d: Dictionary = w.state.drivers.get(driver_id, {})
	if d.is_empty() or not (d.status == "free" or (d.status == "prospect" and d.team_id == team.id)):
		return w.refuse("That driver isn't available.")
	if d.age > TeamBalance.ACADEMY_MAX_AGE:
		return w.refuse("The academy takes drivers up to %d years old." % TeamBalance.ACADEMY_MAX_AGE)
	if not d.next.is_empty():
		return w.refuse("%s has already signed for next season." % d.name)
	var slots: int = TeamBalance.ACADEMY_SLOTS[BaseRules.level(team, "academy")]
	if w.academy_drivers(team.id).size() >= slots:
		return w.refuse("The academy is full." if slots > 0 else "The team needs a driver academy first.")
	d.team_id = team.id
	d.status = "academy"
	d.trust = 60.0
	d.prospect_weeks = 0
	d.contract = {"salary": TeamBalance.ACADEMY_PAY, "seasons_left": 1, "lead": false, "stand_in": false}
	w.note("academy_joined", team.id, "%s has joined the academy." % d.name, {"driver_id": d.id})
	return {"ok": true}


## Each academy finds one youngster a year and has a few weeks to sign them first.
static func find_prospects(w: TeamWorld) -> void:
	for team: Dictionary in w.state.teams.values():
		var level := BaseRules.level(team, "academy")
		if level < 1:
			continue
		var d := DriverRules.rookie(w, level)
		d.status = "prospect"
		d.team_id = team.id
		d.prospect_weeks = TeamBalance.PROSPECT_WEEKS
		w.note("prospect_found", team.id, "The academy has found %s, aged %d." % [d.name, d.age], {"driver_id": d.id})


static func advance_prospect(w: TeamWorld, d: Dictionary) -> void:
	if d.status != "prospect":
		return
	d.prospect_weeks -= 1
	if d.prospect_weeks <= 0:
		w.note("prospect_lost", d.team_id, "%s got tired of waiting and is looking elsewhere." % d.name, {"driver_id": d.id})
		vacate(w, d)


# --- End of season ---

static func settle(w: TeamWorld) -> void:
	var moving: Array = []
	for d: Dictionary in w.state.drivers.values():
		if d.status == "race":
			d.contract.seasons_left -= 1
			if d.next.is_empty() and d.contract.seasons_left <= 0:
				w.note("driver_left", d.team_id, "%s has left: the contract ended." % d.name, {"driver_id": d.id})
				vacate(w, d)
		elif d.status == "academy" and d.next.is_empty() and d.age > TeamBalance.ACADEMY_MAX_AGE:
			w.note("academy_left", d.team_id, "%s has outgrown the academy." % d.name, {"driver_id": d.id})
			vacate(w, d)
		if not d.next.is_empty():
			moving.append(d)
	for d: Dictionary in moving:
		if d.next.team_id != d.team_id:
			vacate(w, d)
	for d: Dictionary in moving:
		var team := w.team(d.next.team_id)
		var terms: Dictionary = d.next
		terms.erase("team_id")
		d.next = {}
		if d.status == "race":
			d.contract = terms
			continue
		for i in team.cars.size():
			if team.cars[i].driver_id == "":
				join(w, team, i, d, terms)
				break


## Nobody starts a season with an empty car. Strongest teams choose first.
static func fill_empty_seats(w: TeamWorld) -> void:
	for team: Dictionary in w.teams_by_strength():
		for i in team.cars.size():
			if team.cars[i].driver_id == "":
				_fill_seat(w, team, i)


static func _fill_seat(w: TeamWorld, team: Dictionary, car_index: int) -> void:
	var offer := {"seasons": 1, "start": "now"}
	var best := {}
	var best_value := -INF
	var best_pay := 0
	for d: Dictionary in w.free_agents():
		var wants := ask(w, team, d.id, offer)
		if not wants.ok:
			continue
		var value := TeamAI.driver_value(team, d, wants.salary)
		if value > best_value:
			best = d
			best_value = value
			best_pay = wants.salary
	if best.is_empty():
		best = DriverRules.create(w, w.rng.randi_range(20, 27), TeamBalance.DRIVER_MEAN[team.tier] - 6.0, TeamBalance.DRIVER_MEAN[team.tier])
		best_pay = market_pay(DriverRules.overall(best.skills), best.age, DriverRules.overall(best.potential))
	var is_player: bool = team.id == w.player_team_id()
	join(w, team, car_index, best, {"salary": best_pay, "seasons_left": 1, "lead": false, "stand_in": is_player})
	if is_player:
		w.note("stand_in", team.id, "%s is standing in until you sign someone. Replacing them costs nothing." % best.name, {"driver_id": best.id})
	else:
		w.note("driver_signed", team.id, "%s has signed with %s." % [best.name, team.name], {"driver_id": best.id, "start": "now", "salary": best_pay})
