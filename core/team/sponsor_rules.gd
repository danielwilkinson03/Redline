class_name SponsorRules
extends RefCounted
## Every sponsor pays a set sum each month, and sets a goal before each race with its own reward.
## Safe sponsors pay mostly by the month and ask for little. Bold ones pay mostly for goals met.
##
## A deal is {id, slot, name, sponsor_id, kind, monthly, bonus, goal, hits, races}. `bonus` is what a fair
## goal pays; `goal` is the one for the next race: {kind, difficulty, pay, text, place?, rival_id?}.
## Deals signed before goals existed may instead have a `target` for the whole season.

const SLOT_SHARE := {"main": 0.5, "side_a": 0.25, "side_b": 0.25}
## Share of a deal's usual value paid by the month, and what goals are worth on average.
const FLAT := {"safe": 0.85, "bold": 0.25}
const FOR_GOALS := {"safe": 0.15, "bold": 0.9}

const DIFFICULTIES := {"safe": ["easy", "fair"], "bold": ["fair", "hard"]}
## What a goal pays against the deal's bonus, and how often teams manage it.
const GOAL_PAY := {"easy": 0.75, "fair": 1.0, "hard": 1.6}
const GOAL_ODDS := {"easy": 0.7, "fair": 0.5, "hard": 0.33}
const GOAL_KINDS: Array[String] = ["best_finish", "both_finish", "beat_rival", "qualify"]


static func new_offers(w: TeamWorld, team: Dictionary) -> void:
	team.sponsor_offers = []
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		team.sponsors[slot] = {}
		add_offers(w, team, slot)


static func add_offers(w: TeamWorld, team: Dictionary, slot: String) -> void:
	var pot: float = TeamBalance.money(TeamBalance.SPONSOR_POT, team.tier) * SLOT_SHARE[slot]
	pot *= 0.75 + team.popularity / 200.0
	for kind: String in ["safe", "bold", "bold"]:
		team.sponsor_offers.append(_offer(w, team, slot, kind, pot * w.rng.randf_range(0.92, 1.08)))


static func _offer(w: TeamWorld, team: Dictionary, slot: String, kind: String, pot: float) -> Dictionary:
	var backer := w.pick_sponsor(kind, team.tier, team.sponsor_offers.map(func(o: Dictionary) -> String: return o.sponsor_id))
	# One bold sponsor leans more on goals than the next.
	var tilt := w.rng.randf_range(-0.1, 0.1) if kind == "bold" else 0.0
	var races := w.season_races(team.series_id)
	return {
		"id": w.new_id("o"), "slot": slot, "name": backer.name, "sponsor_id": backer.id, "kind": kind,
		"monthly": TeamBalance.round_money(pot * (FLAT[kind] - tilt) / TeamBalance.MONTHS),
		"bonus": TeamBalance.round_money(pot * (FOR_GOALS[kind] + tilt * 1.2) / races / _usual(kind).expected),
		"goal": {}, "hits": 0, "races": 0,
	}


## What one race's goal is worth on average, against the deal's bonus.
static func _usual(kind: String) -> Dictionary:
	var worth := {"expected": 0.0, "high": 0.0}
	for difficulty: String in DIFFICULTIES[kind]:
		worth.high += GOAL_PAY[difficulty] / DIFFICULTIES[kind].size()
		worth.expected += GOAL_PAY[difficulty] * GOAL_ODDS[difficulty] / DIFFICULTIES[kind].size()
	return worth


## What a deal's goals may bring over the races left: {expected, high}. The next one is already known.
static func goals_worth(deal: Dictionary, races_left: int) -> Dictionary:
	if deal.is_empty() or races_left <= 0 or deal.has("target"):
		return {"expected": 0, "high": 0}
	var usual := _usual(deal.kind)
	var later := races_left if deal.goal.is_empty() else races_left - 1
	var worth := {"expected": deal.bonus * usual.expected * later, "high": deal.bonus * usual.high * later}
	if not deal.goal.is_empty():
		worth.expected += deal.goal.pay * GOAL_ODDS[deal.goal.difficulty]
		worth.high += deal.goal.pay
	return {"expected": int(worth.expected), "high": int(worth.high)}


## Keep a season's reward money the same when the number of races turns out different.
static func spread_over(team: Dictionary, before: int, races: int) -> void:
	for deal: Dictionary in team.sponsor_offers + team.sponsors.values():
		if not deal.is_empty():
			deal.bonus = TeamBalance.round_money(float(deal.bonus) * before / races)
			if not deal.goal.is_empty():
				deal.goal.pay = TeamBalance.round_money(float(deal.goal.pay) * before / races)


static func sign(w: TeamWorld, team: Dictionary, offer_id: String) -> Dictionary:
	for offer: Dictionary in team.sponsor_offers:
		if offer.id == offer_id:
			if not team.sponsors[offer.slot].is_empty():
				return w.refuse("That space on the car is already sold this season.")
			team.sponsors[offer.slot] = offer
			offer.goal = _new_goal(w, team, offer)
			team.sponsor_offers = team.sponsor_offers.filter(func(o): return o.slot != offer.slot)
			return {"ok": true}
	return w.refuse("That offer is no longer open.")


# --- Goals ---

## The goals for the next race, main sponsor first: [{slot, sponsor, sponsor_id, text, pay, difficulty}].
static func goals(team: Dictionary) -> Array:
	var list := []
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		var deal: Dictionary = team.sponsors[slot]
		if not deal.is_empty() and not deal.goal.is_empty():
			list.append({"slot": slot, "sponsor": deal.name, "sponsor_id": deal.sponsor_id,
				"text": deal.goal.text, "pay": deal.goal.pay, "difficulty": deal.goal.difficulty})
	return list


## Goals are set around where the team ought to finish, and no two sponsors ask for the same kind.
## A steady deal from an old save has no bonus to pay, so it asks for nothing: {}.
static func _new_goal(w: TeamWorld, team: Dictionary, deal: Dictionary) -> Dictionary:
	if deal.bonus <= 0:
		return {}
	var used: Array = team.sponsors.values().filter(func(d: Dictionary) -> bool: return not d.is_empty() and d.id != deal.id) \
		.map(func(d: Dictionary) -> String: return d.goal.get("kind", ""))
	var kinds: Array = GOAL_KINDS.filter(func(k: String) -> bool: return k not in used)
	var goal := make_goal(w, team, TeamNames.pick(kinds, w.rng), TeamNames.pick(DIFFICULTIES[deal.kind], w.rng))
	goal.pay = TeamBalance.round_money(deal.bonus * GOAL_PAY[goal.difficulty])
	return goal


static func make_goal(w: TeamWorld, team: Dictionary, kind: String, difficulty: String) -> Dictionary:
	var ranked := w.ranked_teams(team.series_id)
	var rank := ranked.find(team.id) + 1
	var cars := ranked.size() * 2
	var goal := {"kind": kind, "difficulty": difficulty, "pay": 0}
	if kind == "beat_rival" and ranked.size() > 1:
		var rival_rank := clampi(rank + {"easy": 1, "fair": -1, "hard": -3}[difficulty], 1, ranked.size())
		if rival_rank == rank:
			rival_rank = rank - 1 if rank > 1 else 2
		goal.rival_id = ranked[rival_rank - 1]
		goal.text = "Finish ahead of %s" % w.team(goal.rival_id).name
		return goal
	var step: int = {"easy": 3, "fair": 1, "hard": -1}[difficulty]
	match kind:
		"both_finish":
			goal.place = clampi(roundi(rank * 1.7) + 3 + step * 2, 2, cars - {"easy": 1, "fair": 2, "hard": 4}[difficulty])
			goal.text = "Finish with both cars %s" % _or_higher(goal.place)
		"qualify":
			goal.place = clampi(roundi(rank * 1.4) + step, 1, cars - 2)
			goal.text = "Qualify a car %s" % _or_higher(goal.place)
		_:
			goal.kind = "best_finish"
			goal.place = clampi(roundi(rank * 1.3) + step, 1, cars - 2)
			goal.text = "Win the race" if goal.place == 1 else "Finish a car %s" % _or_higher(goal.place)
	return goal


static func _or_higher(place: int) -> String:
	if place == 1:
		return "first"
	return PopularityRules.ordinal(place) + " or higher"


## `finishes` maps team_id to its cars' finishing places, best first. A retired car isn't in it.
## `starts` maps team_id to its best starting place.
static func goal_met(goal: Dictionary, team_id: String, finishes: Dictionary, starts: Dictionary) -> bool:
	var mine: Array = finishes.get(team_id, [])
	match goal.kind:
		"best_finish":
			return mine.size() > 0 and mine[0] <= goal.place
		"both_finish":
			return mine.size() > 1 and mine[1] <= goal.place
		"qualify":
			return starts.get(team_id, 999) <= goal.place
		"beat_rival":
			var theirs: Array = finishes.get(goal.rival_id, [])
			return mine.size() > 0 and (theirs.is_empty() or mine[0] < theirs[0])
	return false


static func after_race(w: TeamWorld, team: Dictionary, finishes: Dictionary, starts: Dictionary) -> void:
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		var deal: Dictionary = team.sponsors[slot]
		if deal.is_empty():
			continue
		deal.races += 1
		if deal.has("target"):
			continue
		if not deal.goal.is_empty():
			var what: String = deal.goal.text.left(1).to_lower() + deal.goal.text.substr(1)
			if goal_met(deal.goal, team.id, finishes, starts):
				deal.hits += 1
				MoneyRules.book(team, deal.goal.pay, "sponsor_bonuses")
				w.note("sponsor_bonus", team.id, "%s paid its reward: %s." % [deal.name, what], {"amount": deal.goal.pay, "slot": slot})
				PopularityRules.sponsor_post(w, team, deal, true)
			else:
				w.note("sponsor_missed", team.id, "%s keeps its reward. The goal was to %s." % [deal.name, what], {"amount": deal.goal.pay, "slot": slot})
				PopularityRules.sponsor_post(w, team, deal, false)
		deal.goal = _new_goal(w, team, deal)


## Pays deals from older saves whose target was a place in the final table.
static func season_end(w: TeamWorld, team: Dictionary, position: int) -> void:
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		var deal: Dictionary = team.sponsors[slot]
		if deal.has("target") and position <= deal.target.place:
			var amount: int = deal.bonus * deal.races
			MoneyRules.book(team, amount, "sponsor_bonuses")
			w.note("sponsor_bonus", team.id, "%s paid its season bonus." % deal.name, {"amount": amount})
