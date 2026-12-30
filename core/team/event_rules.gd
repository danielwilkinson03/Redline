class_name EventRules
extends RefCounted
## What a special event does to the player's team. Rivals' gains are not tracked: events are the
## player's own risk, and must never tilt the championship by helping one rival over another.
## `terms` comes from SpecialEvents.terms().


static func enter(w: TeamWorld, team: Dictionary, fee: int) -> Dictionary:
	if team.money < fee:
		return w.refuse("The team can't pay the entry fee.")
	MoneyRules.book(team, -fee, "event_fees")
	return {"ok": true, "fee": fee}


static func after_event(w: TeamWorld, team: Dictionary, result: Dictionary, terms: Dictionary) -> void:
	var expected := _expected(w, result.classification, terms.same_cars)
	var won := 0
	for row: Dictionary in result.classification:
		if row.team_id != team.id:
			continue
		var place := int(row.position)
		var dnf: bool = row.get("dnf", row.status != "finished")
		if not dnf and place <= terms.prizes.size():
			won += terms.prizes[place - 1]
		if dnf and not terms.same_cars:
			var share := TeamBalance.CRASH_REPAIR if row.get("dnf_cause", "") == "crash" else TeamBalance.BREAKDOWN_REPAIR
			MoneyRules.book(team, -TeamBalance.money(share, team.tier), "repairs")
		for i in team.cars.size():
			if team.cars[i].driver_id == row.driver_id:
				_after_car(w, team, i, row, dnf, expected, terms, result.get("wet", false))
	if won > 0:
		MoneyRules.book(team, won, "event_prizes")


static func _after_car(w: TeamWorld, team: Dictionary, car: int, row: Dictionary, dnf: bool, expected: Dictionary,
		terms: Dictionary, wet: bool) -> void:
	var d: Dictionary = w.state.drivers[row.driver_id]
	# Wins and podiums on a driver's record are championship ones.
	var record: Dictionary = d.record.duplicate()
	# A car sent to the back is not expected to be at the front by the end.
	var fair := roundi((expected[row.driver_id] + int(row.get("grid", expected[row.driver_id]))) / 2.0)
	var seen := row.merged({"dnf": dnf}, true)
	if terms.same_cars:
		seen.dnf_cause = ""  # Nobody blames the team when a borrowed car breaks.
	DriverRules.after_race(d, seen, fair, wet)
	d.record = record
	if not dnf:
		for skill: String in terms.learn:
			d.skills[skill] += maxf(0.0, d.potential[skill] - d.skills[skill]) * terms.learn[skill]
	if not terms.same_cars:
		CarRules.after_race(team, car, dnf)
		for extra in (0 if dnf else terms.proving):
			CarRules.after_race(team, car, false)


## {driver_id: place} if everyone finished where their car and skill put them.
static func _expected(w: TeamWorld, rows: Array, same_cars: bool) -> Dictionary:
	var scored := []
	for row: Dictionary in rows:
		var t := w.team(row.team_id)
		for i in t.cars.size():
			if t.cars[i].driver_id == row.driver_id:
				var rating := DriverRules.overall(w.state.drivers[row.driver_id].skills) if same_cars else w.car_rating(t, i)
				scored.append([rating, row.driver_id])
	scored.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0] if a[0] != b[0] else a[1] < b[1])
	var places := {}
	for i in scored.size():
		places[scored[i][1]] = i + 1
	return places
