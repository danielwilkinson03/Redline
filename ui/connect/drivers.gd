extends TeamConnector
## Drivers: the two racing, the market and contract talks. The young drivers' connector builds on it.

## Well above, above and below the drivers racing in the player's series.
const SKILL_WORDS := {
	"speed": ["Very fast", "Fast", "short on speed"], "tire_care": ["Very gentle on tires", "Gentle on tires", "hard on tires"],
	"racecraft": ["Very hard to pass", "Hard to pass", "easy to pass"], "wet": ["Excellent in the rain", "Good in the rain", "weak in the rain"],
	"nerve": ["Very calm under pressure", "Calm under pressure", "shaky under pressure"],
}
## Points from the average before a skill is worth a word, and before it is outstanding.
const NOTABLE := 5.0
const OUTSTANDING := 12.0
## Shares of the asking price the player can offer.
const SHARES := ["1.0", "0.95", "0.9", "0.85"]

## The offer being put together: {driver_id, start, seasons, lead, replaces, share, message}. Empty outside talks.
var _talk := {}
## The average of each skill among the drivers racing in the player's series.
var _usual := {}


func get_data() -> Dictionary:
	var t := team()
	var data := shared()
	data.drivers = []
	for i: int in t.cars.size():
		if t.cars[i].driver_id != "":
			data.drivers.append(_mine(world().driver(t.cars[i].driver_id), i))
	data.market = []
	data.market_notes = {"now": "", "next": ""}
	# The talks page covers the list, so don't work it out while it shows.
	if _talk.is_empty():
		_add_market(data)
	return data


## What every page about drivers needs.
func shared() -> Dictionary:
	var w := world()
	var t := team()
	if not _talk.is_empty() and w.driver(_talk.driver_id).is_empty():
		_talk = {}
	_usual = _series_average()
	return {
		"color": t.colors.ribbon, "money": t.money, "talks": null if _talk.is_empty() else _talks(),
		"training_note": "One skill learns %d%% faster, and the others %d%% slower. It costs nothing." % [
			roundi((DriverRules.FOCUS_BOOST - 1.0) * 100.0), roundi((1.0 - DriverRules.FOCUS_COST) * 100.0)],
	}


func _series_average() -> Dictionary:
	var sum := {}
	var racing := []
	for t: Dictionary in world().teams_in(team().series_id):
		racing.append_array(world().team_drivers(t.id))
	for skill: String in TeamBalance.SKILLS:
		sum[skill] = 0.0
		for d: Dictionary in racing:
			sum[skill] += d.skills[skill] / racing.size()
	return sum


func on_action(name: String, payload: Dictionary) -> bool:
	match name:
		"open_talks":
			_open_talks(payload.driver_id, payload.start)
			app.refresh()
		"change_offer":
			_change(payload.key, payload.value)
			app.refresh()
		"end_talks":
			_talk = {}
			app.refresh()
		"make_offer":
			_make_offer()
		"train_driver":
			if not race_running():
				done(world().train_driver(team_id(), payload.driver_id, payload.skill))
		"release_driver":
			if not race_running():
				done(world().release_driver(team_id(), payload.driver_id))
		"join_academy":
			if not race_running():
				done(world().join_academy(team_id(), payload.driver_id))
		_:
			return false
	return true


# --- People ---

func _person(d: Dictionary) -> Dictionary:
	var report := world().driver_report(team_id(), d.id)
	var low := maxi(roundi(report.overall), roundi(report.potential.low))
	var high := roundi(report.potential.high)
	var growing := DriverRules.growth_rate(d.age) > 0.0 and high > low
	var p := {
		"id": d.id, "name": d.name, "age": d.age, "summary": _summary(d),
		"overall": report.overall, "best_high": maxf(report.overall, report.potential.high) if growing else report.overall,
		"radio_note": _radio_note(d),
		"best_note": "Your scouts think %d to %d is possible." % [low, high] if growing else "Your scouts think their best years are over." if DriverRules.decline_rate(d.age) > 0.0 else "Your scouts think they are at their best.",
	}
	p.merge(d.skills)
	return p


func _radio_note(d: Dictionary) -> String:
	var all: int = d.radio.right + d.radio.wrong
	return "No calls yet" if all == 0 else "Right %d of %d times" % [d.radio.right, all]


## The driver's best and worst sides against the drivers in this series, not against each other.
func _summary(d: Dictionary) -> String:
	var best := ""
	var worst := ""
	var gap := {}
	for skill: String in TeamBalance.SKILLS:
		gap[skill] = d.skills[skill] - _usual[skill]
		if best == "" or gap[skill] > gap[best]:
			best = skill
		if worst == "" or gap[skill] < gap[worst]:
			worst = skill
	var words := ""
	if gap[best] >= NOTABLE:
		words = SKILL_WORDS[best][0 if gap[best] >= OUTSTANDING else 1]
	elif gap[best] <= -NOTABLE:
		words = "Below this series in everything"
	elif gap[worst] > -NOTABLE:
		words = "About average for this series"
	else:
		words = "No great strengths"
	if gap[worst] <= -NOTABLE and gap[best] > -NOTABLE:
		words += ", %s" % SKILL_WORDS[worst][2]
	if DriverRules.decline_rate(d.age) > 0.0:
		words += ", slowing with age"
	return words


func _mine(d: Dictionary, car: int) -> Dictionary:
	var p := _person(d)
	var c: Dictionary = d.contract
	var contract := contract_words(c.seasons_left)
	var no_talks := ""
	var hint := ""
	if c.stand_in:
		contract = "Standing in. Replacing them is free"
	if not d.next.is_empty():
		var staying: bool = d.next.team_id == team_id()
		contract = "Signed for next season" if staying else "Leaving for %s" % world().team(d.next.team_id).name
		no_talks = "Already signed for next season"
	elif c.seasons_left <= 1:
		hint = "The contract runs out when this season ends"
	p.merge({
		"car": car + 1, "trust": d.trust, "trust_word": _trust_word(d.trust), "trust_note": _trust_note(d), "focus": d.focus,
		"pay": c.salary, "contract": contract, "contract_hint": hint, "no_talks": no_talks, "release": _release(d),
	})
	return p


func _trust_word(trust: float) -> String:
	if trust >= 65.0:
		return "Good"
	return "Fair" if trust >= 40.0 else ("Low" if trust >= DriverMarket.LEAST_TRUST else "Gone")


func _trust_note(d: Dictionary) -> String:
	var note := "Trust makes a new contract cheaper."
	if d.trust < DriverMarket.LEAST_TRUST:
		note = "They won't sign again unless trust recovers. Good results help."
	elif d.trust < 40.0:
		note = "Low trust makes a new contract dearer. Below %d, they won't sign again." % roundi(DriverMarket.LEAST_TRUST)
	if d.contract.lead:
		note += " You promised number one status, so ordering them to let the other car by costs twice the trust."
	return note


## Null when there is nothing to end, or it can't be ended.
func _release(d: Dictionary) -> Variant:
	var answer := world().release_cost(team_id(), d.id)
	if not answer.ok:
		return null
	if d.status == "academy":
		return {"title": "Let %s go?" % d.name, "cost": answer.cost, "text": "They leave straight away, and any team can sign them.",
			"effect": effect({"cost": answer.cost, "season_pay": -int(d.contract.salary)})}
	return {"title": "End it after this season?", "cost": answer.cost,
		"text": "%s races on until the season ends, but loses a lot of trust in you. The payoff is half the pay still promised for later seasons." % d.name,
		"effect": effect({"cost": answer.cost})}


# --- The market ---

func _add_market(data: Dictionary) -> void:
	var w := world()
	var t := team()
	var weakest := _weakest()
	var wants_more := {"now": 0, "next": 0}
	var open := DriverMarket.market_open(w)
	var seats_taken: bool = DriverMarket.next_lineup(w, t.id).size() >= t.cars.size()
	for d: Dictionary in w.state.drivers.values():
		if d.team_id == t.id or d.status not in ["free", "race"] or not d.next.is_empty():
			continue
		for start: String in ["now", "next"]:
			if start == "now" and d.status != "free" or start == "next" and (not open or seats_taken):
				continue
			var offer := {"start": start, "seasons": 1, "replaces": weakest.get("id", "")}
			var wants := w.ask_driver(t.id, d.id, offer)
			if not wants.ok:
				if DriverMarket.wants_stronger_team(t, d):
					wants_more[start] += 1
				continue
			var p := _person(d)
			p.merge({"start": start, "pay": wants.salary, "fee": wants.fee, "change": {}, "versus": ""})
			if not weakest.is_empty():
				p.versus = weakest.name
				for skill: String in TeamBalance.SKILLS:
					p.change[skill] = d.skills[skill] - weakest.skills[skill]
			data.market.append(p)
	data.market.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.overall > b.overall if a.overall != b.overall else a.id < b.id)
	data.market_notes.now = "These drivers have no team and could race for you straight away."
	data.market_notes.next = "Anyone here could join when the season ends."
	if not open:
		data.market_notes.next = "Teams can sign drivers for next season from week %d." % ceili(w.season_weeks() * TeamBalance.MARKET_OPENS)
	elif seats_taken:
		data.market_notes.next = "Both your seats for next season are taken. End a contract early to free one."
	for start: String in wants_more:
		if wants_more[start] > 0:
			data.market_notes[start] += " %d more want a stronger team." % wants_more[start] if wants_more[start] > 1 else " One more wants a stronger team."


## Whoever a new driver would most likely replace: a stand-in, or else the lower rated.
func _weakest() -> Dictionary:
	var pick := {}
	for d: Dictionary in world().team_drivers(team_id()):
		if d.contract.stand_in:
			return d
		if pick.is_empty() or DriverRules.overall(d.skills) < DriverRules.overall(pick.skills):
			pick = d
	return pick


# --- Contract talks ---

func _open_talks(driver_id: String, start: String) -> void:
	_talk = {"driver_id": driver_id, "start": start, "seasons": 1 if start == "now" else 2, "lead": false,
		"replaces": _weakest().get("id", ""), "share": SHARES[0], "message": ""}


func _change(key: String, value: String) -> void:
	if _talk.is_empty():
		return
	_talk.message = ""
	match key:
		"seasons":
			_talk.seasons = int(value)
		"lead":
			_talk.lead = value == "yes"
		_:
			_talk[key] = value


func _offer() -> Dictionary:
	return {"start": _talk.start, "seasons": _talk.seasons, "lead": _talk.lead, "replaces": _talk.replaces if _talk.start == "now" else ""}


func _pay(asked: int, share: String) -> int:
	return asked if share == SHARES[0] else TeamBalance.round_money(asked * float(share))


func _make_offer() -> void:
	if _talk.is_empty() or race_running():
		return
	var offer := _offer()
	var asked := world().ask_driver(team_id(), _talk.driver_id, offer)
	if asked.ok:
		offer.salary = _pay(asked.salary, _talk.share)
	var who: String = world().driver(_talk.driver_id).name
	var answer := world().offer_driver(team_id(), _talk.driver_id, offer)
	if answer.ok and answer.accepted:
		_talk = {}
		done(answer)
		screen.tell("%s said yes" % who, "The deal starts %s, for %s a season." % ["now" if offer.start == "now" else "next season", Look.money(answer.salary)])
		return
	if answer.ok:
		_talk.message = "%s turned it down." % who
		refused = true
	done(answer)


func _talks() -> Dictionary:
	var w := world()
	var t := team()
	var d := w.driver(_talk.driver_id)
	var asked := w.ask_driver(t.id, d.id, _offer())
	var quote := w.quote_driver(t.id, d.id, _offer())
	var starts := []
	var can_start_now: bool = d.status == "free" or (d.team_id == t.id and d.status == "academy")
	if can_start_now:
		starts = [{"id": "now", "title": "Now"}, {"id": "next", "title": "Next season"}]
	var talks := {
		"driver": _person(d), "message": _talk.message, "starts": starts, "start": _talk.start,
		"seats": w.team_drivers(t.id).map(func(x: Dictionary) -> Dictionary: return {"id": x.id, "title": x.name.get_slice(" ", 1)}),
		"replaces": _talk.replaces, "seasons": _talk.seasons, "lead": _talk.lead, "share": _talk.share,
		"lead_note": "Number one status makes them %d%% cheaper, but ordering them to let the other car by costs twice the trust." % roundi((1.0 - DriverMarket.LEAD_DISCOUNT) * 100.0),
		"offers": [], "refusal": "" if quote.ok else quote.reason, "odds": "", "tries_note": "", "changes": [], "costs": [], "effect": {}, "old_deal": "",
	}
	if not asked.ok:
		return talks
	for share: String in SHARES:
		talks.offers.append({"id": share, "title": Look.money(_pay(asked.salary, share)), "note": _odds(asked.salary, share)})
	talks.odds = _odds(asked.salary, _talk.share)
	talks.tries_note = "%s and they end talks for %d weeks." % ["%d more refusals" % d.patience if d.patience > 1 else "One more refusal", TeamBalance.TALKS_COOLDOWN]
	var pay := _pay(asked.salary, _talk.share)
	var old_pay := 0
	var rank := w.strength_rank(t.id)
	if _talk.start == "now":
		var leaving := w.driver(_talk.replaces)
		old_pay = int(leaving.contract.salary) if not leaving.is_empty() else 0
		if d.status == "academy":
			old_pay += int(d.contract.salary)
		for i: int in t.cars.size():
			if t.cars[i].driver_id == _talk.replaces and not leaving.is_empty():
				var before := rank
				rank = WhatIf.rank_with_driver(w, t, i, d)
				talks.changes.append(["Your team on paper", Look.ordinal(before), Look.ordinal(rank), before - rank])
				talks.changes.append(["Driver in car %d, overall" % (i + 1), str(roundi(DriverRules.overall(leaving.skills))), str(roundi(DriverRules.overall(d.skills))),
					signf(DriverRules.overall(d.skills) - DriverRules.overall(leaving.skills))])
		if asked.payoff > 0:
			talks.costs.append({"label": "Paid now to %s" % leaving.name, "amount": asked.payoff})
	elif d.team_id == t.id and d.status == "race":
		talks.changes.append(["Wage from next season", Look.money(d.contract.salary), Look.money(pay), signf(d.contract.salary - pay)])
		if d.contract.seasons_left > 1:
			talks.old_deal = "This replaces the %s left in the old deal after this one." % count(d.contract.seasons_left - 1, "season")
	else:
		talks.costs.append({"label": "Wage from next season", "amount": pay})
	if asked.fee > 0:
		talks.costs.append({"label": "Paid now to %s" % w.team(d.team_id).name, "amount": asked.fee})
	talks.effect = effect({"cost": asked.fee + asked.payoff, "season_pay": pay - old_pay if _talk.start == "now" else 0, "rank": rank})
	return talks


func _odds(asked: int, share: String) -> String:
	var chance := DriverMarket.accept_chance(float(_pay(asked, share)) / asked)
	if chance >= 1.0:
		return "What they ask. Certain to be accepted"
	var tenths := roundi(chance * 10.0)
	return "About %d in 10 say yes" % tenths if tenths >= 1 else "Almost sure to be refused"
