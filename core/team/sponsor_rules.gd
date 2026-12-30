class_name SponsorRules
extends RefCounted
## Safe deals pay a flat fee every race. Bold deals pay little unless their target is met.

const SLOT_SHARE := {"main": 0.5, "side_a": 0.25, "side_b": 0.25}
const BOLD_FLAT := 0.25
const BOLD_BONUS := 1.9


static func new_offers(w: TeamWorld, team: Dictionary) -> void:
	team.sponsor_offers = []
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		team.sponsors[slot] = {}
		var pot: float = TeamBalance.money(TeamBalance.SPONSOR_POT, team.tier) * SLOT_SHARE[slot]
		pot *= 0.75 + team.reputation / 200.0
		var per_race := pot / w.season_races(team.series_id)
		team.sponsor_offers.append(_offer(w, team.tier, slot, "safe", per_race * w.rng.randf_range(0.92, 1.05), 0.0, {}))
		var kinds := ["best_finish", "both_finish", "beat_rival", "season_position"]
		for i in 2:
			var kind: String = kinds.pop_at(w.rng.randi_range(0, kinds.size() - 1))
			var value := per_race * w.rng.randf_range(0.92, 1.1)
			team.sponsor_offers.append(_offer(w, team.tier, slot, "bold", value * BOLD_FLAT, value * BOLD_BONUS, _target(w, team, kind)))


## Keep a season's sponsor money the same when the number of races turns out different.
static func spread_over(team: Dictionary, before: int, races: int) -> void:
	for deal: Dictionary in team.sponsor_offers + team.sponsors.values():
		if not deal.is_empty():
			deal.per_race = TeamBalance.round_money(float(deal.per_race) * before / races)
			deal.bonus = TeamBalance.round_money(float(deal.bonus) * before / races)


static func _offer(w: TeamWorld, tier: int, slot: String, kind: String, flat: float, bonus: float, target: Dictionary) -> Dictionary:
	var backer := w.pick_sponsor(kind, tier)
	return {
		"id": w.new_id("o"), "slot": slot, "name": backer.name, "sponsor_id": backer.id, "kind": kind,
		"per_race": TeamBalance.round_money(flat), "bonus": TeamBalance.round_money(bonus), "target": target,
		"hits": 0, "races": 0,
	}


## Targets are set around where the team ought to finish, so they are a real gamble.
static func _target(w: TeamWorld, team: Dictionary, kind: String) -> Dictionary:
	var ranked := w.ranked_teams(team.series_id)
	var rank := ranked.find(team.id) + 1
	var cars := ranked.size() * 2
	match kind:
		"best_finish":
			var place := clampi(int(round(rank * 1.15)), 1, cars - 4)
			return {"kind": kind, "place": place, "text": "Finish a car in the top %d" % place}
		"both_finish":
			var place := clampi(int(round(rank * 1.7 + 3.0)), 4, cars - 3)
			return {"kind": kind, "place": place, "text": "Finish both cars in the top %d" % place}
		"beat_rival":
			var rival_rank := rank - 1 if rank > 1 else 2
			if ranked.size() < 2:
				return {"kind": "best_finish", "place": 1, "text": "Win the race"}
			var rival: String = ranked[rival_rank - 1]
			return {"kind": kind, "rival_id": rival, "text": "Finish ahead of %s" % w.team(rival).name}
	var place := clampi(rank, 1, maxi(1, ranked.size() - 1))
	return {"kind": "season_position", "place": place, "text": "End the season in the top %d" % place}


static func sign(w: TeamWorld, team: Dictionary, offer_id: String) -> Dictionary:
	for offer: Dictionary in team.sponsor_offers:
		if offer.id == offer_id:
			if not team.sponsors[offer.slot].is_empty():
				return w.refuse("That space on the car is already sold this season.")
			team.sponsors[offer.slot] = offer
			team.sponsor_offers = team.sponsor_offers.filter(func(o): return o.slot != offer.slot)
			return {"ok": true}
	return w.refuse("That offer is no longer open.")


## `finishes` maps team_id to its cars' finishing places, best first. A retired car isn't in it.
static func after_race(w: TeamWorld, team: Dictionary, finishes: Dictionary) -> void:
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		var deal: Dictionary = team.sponsors[slot]
		if deal.is_empty():
			continue
		deal.races += 1
		MoneyRules.book(team, deal.per_race, "sponsors")
		if deal.kind != "bold" or deal.target.kind == "season_position":
			continue
		if target_met(deal.target, team.id, finishes):
			deal.hits += 1
			MoneyRules.book(team, deal.bonus, "sponsor_bonuses")
			w.note("sponsor_bonus", team.id, "%s paid a bonus: %s." % [deal.name, deal.target.text.to_lower()], {"amount": deal.bonus})


static func target_met(target: Dictionary, team_id: String, finishes: Dictionary) -> bool:
	var mine: Array = finishes.get(team_id, [])
	match target.kind:
		"best_finish":
			return mine.size() > 0 and mine[0] <= target.place
		"both_finish":
			return mine.size() > 1 and mine[1] <= target.place
		"beat_rival":
			var theirs: Array = finishes.get(target.rival_id, [])
			return mine.size() > 0 and (theirs.is_empty() or mine[0] < theirs[0])
	return false


static func season_end(w: TeamWorld, team: Dictionary, position: int) -> void:
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		var deal: Dictionary = team.sponsors[slot]
		if deal.is_empty() or deal.target.get("kind", "") != "season_position":
			continue
		if position <= deal.target.place:
			var amount: int = deal.bonus * deal.races
			MoneyRules.book(team, amount, "sponsor_bonuses")
			w.note("sponsor_bonus", team.id, "%s paid its season bonus." % deal.name, {"amount": amount})
