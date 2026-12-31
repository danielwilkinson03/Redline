extends TeamConnector
## Sponsor deals: what each pays a month, and the goal it sets for the next race.

const SPACES := {"main": "Main sponsor", "side_a": "Left side sponsor", "side_b": "Right side sponsor"}


func get_data() -> Dictionary:
	var t := team()
	var left := maxi(0, world().season_races(t.series_id) - int(t.season_races))
	var deals := []
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		if not t.sponsors[slot].is_empty():
			deals.append(_deal(t.sponsors[slot], slot, left))
	return {
		"money": t.money, "deals": deals,
		"spaces": TeamBalance.SPONSOR_SLOTS.map(func(s: String) -> Dictionary: return {"id": s, "title": SPACES[s]}),
		"standing": "On paper, your team is %s of %d in this series." % [Look.ordinal(world().strength_rank(t.id)), world().teams_in(t.series_id).size()],
		"offers": t.sponsor_offers.map(func(o: Dictionary) -> Dictionary: return _offer(o, left)),
	}


func on_action(name: String, payload: Dictionary) -> bool:
	if name != "sign_sponsor":
		return false
	if not race_running():
		done(world().sign_sponsor(team_id(), payload.id))
	return true


func _deal(d: Dictionary, slot: String, left: int) -> Dictionary:
	var deal := {"slot": slot, "name": d.name, "pays": d.monthly, "goal": "", "goal_pay": 0, "met": "", "note": ""}
	if d.has("target"):
		# A deal from before sponsors set goals.
		deal.note = "%s, and it pays %s when the season ends." % [d.target.text, Look.money(d.bonus * (d.races + left))]
	elif d.bonus <= 0:
		# So is one that only ever paid a set fee.
		deal.note = "It asks for nothing more. New deals set goals for each race."
	else:
		deal.met = "%d of %d so far" % [d.hits, d.races] if d.races > 0 else "No races yet"
		if left > 0:
			deal.goal = d.goal.get("text", "")
			deal.goal_pay = d.goal.get("pay", 0)
	return deal


func _offer(o: Dictionary, left: int) -> Dictionary:
	var goals := SponsorRules.goals_worth(o, left)
	var sure := WhatIf.money(world(), team(), {"monthly": o.monthly})
	var steady: int = sure.expected - sure.before
	return {
		"id": o.id, "slot": o.slot, "name": o.name, "kind": o.kind, "pays": o.monthly, "bonus": o.bonus,
		"low": steady, "expected": steady + goals.expected, "high": steady + goals.high,
	}
