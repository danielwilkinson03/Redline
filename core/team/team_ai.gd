class_name TeamAI
extends RefCounted
## Decisions for computer-run teams. They see what a player could see, pay the same prices
## and go through the same functions, so there is nothing here the player couldn't do.


## When and why to change a driver straight away. The gain is in overall-rating points.
const SIGNING_WEEKS := 2
const SIGNING_GAIN := 4.0
## How much better, in points, a replacement has to be before someone is let go for them.
const STAFF_GAIN := 8.0


static func run_week(w: TeamWorld, team: Dictionary) -> void:
	_sponsors(w, team)
	_staff(w, team)
	# Drivers come first as a season starts; the departments get what is left.
	_sign_now(w, team)
	_budget(w, team)
	_academy(w, team)
	_drivers(w, team)
	_building(w, team)


static func _sponsors(w: TeamWorld, team: Dictionary) -> void:
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		if not team.sponsors[slot].is_empty():
			continue
		var bold: bool = w.rng.randf() < 0.15 + 0.5 * team.habits.aggression
		for offer: Dictionary in team.sponsor_offers:
			if offer.slot == slot and (offer.kind == "bold") == bold:
				SponsorRules.sign(w, team, offer.id)
				break


static func _staff(w: TeamWorld, team: Dictionary) -> void:
	var good_enough := TeamBalance.STAFF_MEAN[team.tier] - 8.0
	for role: String in TeamBalance.STAFF_ROLES:
		var budget := int(TeamBalance.money(TeamBalance.STAFF_PAY[role], team.tier) * 1.5)
		var current := w.staff_in(team.id, role)
		if not current.is_empty():
			if current.seasons_left == 1 and w.progress() > 0.6 and current.skill >= good_enough \
					and StaffRules.ask(w, team, current).salary <= budget:
				StaffRules.renew(w, team, current.id, 2)
			# Someone from the series below is worth paying off for a clearly better replacement.
			if current.skill >= good_enough or StaffRules.severance(w, current) > MoneyRules.spare(w, team) / 4:
				continue
		var best := {}
		for s: Dictionary in StaffRules.candidates(w, team, role):
			if StaffRules.ask(w, team, s).salary <= budget and s.skill >= current.get("skill", 0.0) + STAFF_GAIN:
				best = s
				break
		if not best.is_empty():
			StaffRules.hire(w, team, best.id, 2)


## Once a month: spend what the season can carry, mostly where there is most to find.
static func _budget(w: TeamWorld, team: Dictionary, at_once := false) -> void:
	if not at_once and w.week() > 1 and not MoneyRules.is_month_end(w, w.week()):
		return
	var months_left := maxf(0.5, float(w.season_weeks() - w.week()) * TeamBalance.MONTHS / w.season_weeks())
	# Money already counted for the departments is there to spend again.
	var free: float = MoneyRules.spare(w, team) + (0.0 if DepartmentRules.stopped(team) else team.budget * months_left)
	free *= TeamBalance.AI_DRIVE[team.tier]
	var usual := float(DepartmentRules.usual_budget(team.tier))
	var monthly := clampf(free / months_left * (0.75 + 0.3 * team.habits.aggression), usual * TeamBalance.AI_LEAST, usual * 1.5)
	var pull := {}
	var total := 0.0
	for department: String in TeamBalance.DEPARTMENTS:
		var left := 0.0
		for area: String in TeamBalance.DEPARTMENT_AREAS[department]:
			left += CarRules.headroom(team, area) * TeamBalance.AREA_WEIGHT[area]
		pull[department] = (0.12 + left) * w.rng.randf_range(0.75, 1.25)
		total += pull[department]
	var split := {"aero": roundi(100.0 * pull.aero / total), "design": roundi(100.0 * pull.design / total)}
	split.manufacturing = 100 - split.aero - split.design
	DepartmentRules.set_budget(w, team, TeamBalance.round_money(monthly), split)


static func _building(w: TeamWorld, team: Dictionary) -> void:
	if not team.building.is_empty() or w.rng.randf() > 0.25:
		return
	var facility := TeamNames.pick(TeamBalance.FACILITIES, w.rng)
	if BaseRules.level(team, facility) >= team.tier + 2:
		return
	if MoneyRules.spare(w, team) > BaseRules.upgrade_cost(team, facility) * 1.5:
		BaseRules.start_upgrade(w, team, facility)


static func _academy(w: TeamWorld, team: Dictionary) -> void:
	for d: Dictionary in w.state.drivers.values():
		if d.status == "prospect" and d.team_id == team.id:
			DriverMarket.join_academy(w, team, d.id)


static func seat_budget(team: Dictionary) -> int:
	var usual: float = TeamBalance.money(TeamBalance.DRIVER_PAY * 1.35, team.tier) * (0.8 + team.popularity / 250.0)
	# A team sitting on savings can stretch further.
	return int(usual + 0.04 * maxi(0, team.money - TeamBalance.money(TeamBalance.START_MONEY, team.tier)))


## How much a team wants a driver at this price. Roughly in overall-rating points.
static func driver_value(team: Dictionary, d: Dictionary, salary: int) -> float:
	var now := DriverRules.overall(d.skills)
	var soon := DriverRules.next_season_overall(d)
	var value := lerpf(now, soon, 0.6)
	if d.age < 24:
		value += (soon - now) * 0.5
	if d.team_id == team.id:
		value += 2.0 + (d.trust - 50.0) * 0.05
	var strain := float(salary) / seat_budget(team)
	return value - 12.0 * strain - (40.0 * (strain - 1.25) if strain > 1.25 else 0.0)


## The free driver who would help most if they took a seat today, after paying off the one they
## replace: {driver_id, offer}, or {} when nobody is worth it. `spare` has to cover it all.
static func best_signing(w: TeamWorld, team: Dictionary, spare: int, least_gain: float) -> Dictionary:
	var left := 1.0 - w.progress()
	var best := {}
	var most := least_gain
	for car: Dictionary in team.cars:
		if car.driver_id == "":
			continue
		var now: Dictionary = w.state.drivers[car.driver_id]
		var worth := driver_value(team, now, now.contract.salary)
		for d: Dictionary in w.state.drivers.values():
			if d.status != "free" or DriverRules.overall(d.skills) < DriverRules.overall(now.skills) + least_gain:
				continue
			for seasons in [2, 1]:
				var offer := {"seasons": seasons, "start": "now", "replaces": now.id}
				var wants := DriverMarket.quote(w, team, d.id, offer)
				if not wants.ok:
					continue
				var bill: float = wants.cost + maxf(0.0, wants.salary - now.contract.salary) * left
				var gain: float = driver_value(team, d, wants.salary) - worth - 15.0 * wants.cost / TeamBalance.money(1.0, team.tier)
				if bill <= spare and gain > most:
					most = gain
					best = {"driver_id": d.id, "offer": offer}
				break
	return best


## What could go on drivers if the departments made do with half their money.
static func signing_money(w: TeamWorld, team: Dictionary) -> int:
	var months_left := float(w.season_weeks() - w.week()) * TeamBalance.MONTHS / w.season_weeks()
	return mini(team.money, MoneyRules.spare(w, team) + int(team.budget * months_left / 2.0))


## As a season starts, a team whose drivers aren't up to its series looks for better ones.
static func _sign_now(w: TeamWorld, team: Dictionary) -> void:
	if w.week() > SIGNING_WEEKS or team.tier == 1:
		return
	var found := best_signing(w, team, signing_money(w, team), SIGNING_GAIN)
	if not found.is_empty() and DriverMarket.make_offer(w, team, found.driver_id, found.offer).ok:
		_budget(w, team, true)


static func _drivers(w: TeamWorld, team: Dictionary) -> void:
	if not DriverMarket.market_open(w):
		return
	if w.progress() < 0.85 and w.rng.randf() > 0.3:
		return
	if DriverMarket.next_lineup(w, team.id).size() >= 2:
		return
	var offer := {"seasons": w.rng.randi_range(1, 3), "start": "next"}
	var best := {}
	var best_value := -INF
	var spare := MoneyRules.spare(w, team)
	for d: Dictionary in w.state.drivers.values():
		if not d.next.is_empty() or not _may_approach(w, team, d):
			continue
		if spare <= 0 and DriverMarket.buyout_fee(w, team, d) > 0:
			continue
		var wants := DriverMarket.ask(w, team, d.id, offer, true)
		if not wants.ok or wants.salary > seat_budget(team) * 1.5 or (wants.fee > 0 and wants.fee > spare / 2):
			continue
		var value := driver_value(team, d, wants.salary)
		value -= 15.0 * wants.fee / TeamBalance.money(1.0, team.tier)
		if value > best_value:
			best = d
			best_value = value
	if not best.is_empty():
		DriverMarket.make_offer(w, team, best.id, offer)


## The player gets a head start on keeping their own drivers, and a happy driver won't be bought.
static func _may_approach(w: TeamWorld, team: Dictionary, d: Dictionary) -> bool:
	if d.status != "race" or d.team_id == team.id:
		return true
	var under_contract: bool = d.contract.seasons_left > 1
	if d.team_id == w.player_team_id():
		return w.progress() >= 0.65 and (not under_contract or d.trust < 40.0)
	return not under_contract or d.trust < 60.0
