extends TeamConnector
## Sponsor deals: what each pays a month, and the goal it sets for the next race.

const SPACES := {"main": "Main", "side_a": "Left side", "side_b": "Right side"}


func get_data() -> Dictionary:
	var t := team()
	var left := maxi(0, world().season_races(t.series_id) - int(t.season_races))
	var deals := []
	var open := {}
	for slot: String in TeamBalance.SPONSOR_SLOTS:
		if not t.sponsors[slot].is_empty():
			deals.append(_deal(t.sponsors[slot], slot, left))
	for o: Dictionary in t.sponsor_offers:
		open[o.slot] = true
	return {
		"money": t.money, "deals": deals,
		"spaces": TeamBalance.SPONSOR_SLOTS.map(func(s: String) -> Dictionary: return {"id": s, "title": SPACES[s]}),
		"offers_title": "One space on the car is empty" if open.size() == 1 else "%d spaces on the car are empty" % open.size(),
		"none_note": "Every space is sold. New offers come when the season ends.",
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
	var note := "%s sponsor. " % SPACES[slot]
	if d.has("target"):
		# A deal from before sponsors set goals.
		note += "%s and it pays %s for every race when the season ends." % [d.target.text, Look.money(d.bonus)]
	elif d.bonus <= 0:
		# So is one that only ever paid a set fee.
		note += "It asks for nothing more. New deals set goals for each race."
	elif left == 0:
		note += "Met %d of %s this season." % [d.hits, count(d.races, "goal")]
	else:
		note += "Next race: %s for %s more." % [_lower_first(d.goal.get("text", "")), Look.money(d.goal.get("pay", 0))]
		if d.races > 0:
			note += " Met %d of %d so far." % [d.hits, d.races]
	return {"name": d.name, "pays": d.monthly, "note": note}


func _offer(o: Dictionary, left: int) -> Dictionary:
	var goals := SponsorRules.goals_worth(o, left)
	var sure := WhatIf.money(world(), team(), {"monthly": o.monthly})
	var steady: int = sure.expected - sure.before
	return {
		"id": o.id, "slot": o.slot, "name": o.name, "kind": o.kind, "pays": o.monthly, "bonus": o.bonus,
		"low": steady, "expected": steady + goals.expected, "high": steady + goals.high,
	}


## The rest may hold a team's name, so only the first letter changes.
func _lower_first(words: String) -> String:
	return words.left(1).to_lower() + words.substr(1)
