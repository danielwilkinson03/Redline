extends TeamConnector
## Sponsor deals: what each would pay over the races that are left.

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
		"offers": t.sponsor_offers.map(func(o: Dictionary) -> Dictionary: return _offer(o, _safe(t, o.slot), left)),
	}


func on_action(name: String, payload: Dictionary) -> bool:
	if name != "sign_sponsor":
		return false
	if not race_running():
		done(world().sign_sponsor(team_id(), payload.id))
	return true


func _safe(t: Dictionary, slot: String) -> int:
	for o: Dictionary in t.sponsor_offers:
		if o.slot == slot and o.kind == "safe":
			return o.per_race
	return 0


func _deal(d: Dictionary, slot: String, left: int) -> Dictionary:
	var note := "%s sponsor. " % SPACES[slot]
	if d.kind == "safe":
		note += "Steady deal, %s left." % count(left, "race")
	elif d.target.kind == "season_position":
		note += "%s for a bonus of %s for every race." % [d.target.text, Look.money(d.bonus)]
	else:
		note += "%s for %s more. Done in %d of %s so far." % [d.target.text, Look.money(d.bonus), d.hits, count(d.races, "race")]
	return {"name": d.name, "pays": d.per_race, "note": note}


func _offer(o: Dictionary, safe: int, left: int) -> Dictionary:
	var at_end: bool = o.target.get("kind", "") == "season_position"
	var advice := ""
	if o.kind == "bold" and left > 0:
		var short: int = (safe - o.per_race) * left
		var needed := ceili(float(short) / maxi(1, o.bonus))
		if at_end:
			advice = "Miss the target and it pays %s less than the steady deal." % Look.money(short)
		elif needed <= left:
			advice = "It beats the steady deal if you manage it in %d of the %s left." % [needed, count(left, "race")]
	return {
		"id": o.id, "slot": o.slot, "name": o.name, "kind": o.kind, "pays": o.per_race, "bonus": o.bonus, "at_end": at_end,
		"target": _lower_first(o.target.get("text", "")), "low": o.per_race * left, "high": (o.per_race + o.bonus) * left, "advice": advice,
	}


## The rest may hold a team's name, so only the first letter changes.
func _lower_first(words: String) -> String:
	return words.left(1).to_lower() + words.substr(1)
