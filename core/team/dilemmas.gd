class_name Dilemmas
extends RefCounted
## Questions between races. Each has two answers, and each answer costs something.
##
## state.dilemma is the open one, or {}: {id, title, who, from, text,
## answers: [{text, note, effects}, ...], weeks_left, driver_id}. Left alone until weeks_left runs out, or the season ends, it
## settles itself with the second answer, so the second is always the one where nobody acts.
##
## Effects, all optional:
## - money: share of TeamBalance.UNIT for the series, as elsewhere in TeamBalance
## - popularity
## - trust, trust_other: the driver asking, and the other one
## - car: {area: rating points}, before allowing for how much is left to find
## - learn: {skill: share of the way to the driver's best}
## - engineer: points on both scores of the department's engineer

const FIRST_WEEK := 2
const GAP := [3, 4]
const WEEKS_TO_ANSWER := 2
## How many past questions to keep from coming round again.
const REMEMBERED := 9

const ALL: Array[Dictionary] = [
	{"id": "home_race", "title": "A long way home", "who": "driver",
		"text": "My sister gets married on the far side of the country. If you fly me there and back I'll miss nothing but sleep.",
		"answers": [
			{"text": "Book the plane.", "effects": {"money": -0.02, "trust": 9.0}},
			{"text": "We can't spare you or the money.", "effects": {"trust": -7.0}}]},
	{"id": "new_seat", "title": "A pain in the back", "who": "driver",
		"text": "This seat is folding me in half. The other car's crew could mold me a new one, but it means stopping work on theirs.",
		"answers": [
			{"text": "Make the new seat.", "effects": {"trust": 8.0, "trust_other": -5.0}},
			{"text": "Add a cushion and carry on.", "effects": {"trust": -5.0}}]},
	{"id": "extra_laps", "title": "One more session", "who": "driver",
		"text": "Rent me a wet track for a day. I'll come back faster in the rain, and you'll come back with a bill.",
		"answers": [
			{"text": "Rent it.", "effects": {"money": -0.025, "learn": {"wet": 0.08}, "trust": 3.0}},
			{"text": "Save the money.", "effects": {"trust": -3.0}}]},
	{"id": "loud_interview", "title": "Too honest on air", "who": "driver",
		"text": "I may have told a live microphone that our car handles like a wardrobe. Will you back me up?",
		"answers": [
			{"text": "Stand by your driver.", "effects": {"trust": 8.0, "popularity": -3.0}},
			{"text": "Make them say sorry.", "effects": {"trust": -8.0, "popularity": 3.0}}]},
	{"id": "fan_day", "title": "Open the doors", "who": "fans",
		"text": "Four hundred of us would love to see inside headquarters. We promise not to touch anything important.",
		"answers": [
			{"text": "Open for the day.", "effects": {"money": -0.02, "popularity": 6.0}},
			{"text": "Send signed photographs.", "effects": {"popularity": -3.0}}]},
	{"id": "school_visit", "title": "Show and tell", "who": "fans",
		"text": "Our school is building a soapbox racer. Could one of your departments spend a week showing us how it's done?",
		"answers": [
			{"text": "Lend them the factory for a week.", "effects": {"popularity": 6.0, "car": {"reliability": -0.5}}},
			{"text": "Wish them luck.", "effects": {"popularity": -2.5}}]},
	{"id": "ticket_stand", "title": "Rained out", "who": "fans",
		"text": "Our stand flooded and nobody will refund us. We came for your team. Could you help?",
		"answers": [
			{"text": "Pay for their tickets.", "effects": {"money": -0.03, "popularity": 8.0}},
			{"text": "Point them to the organizers.", "effects": {"popularity": -4.0}}]},
	{"id": "rival_drawing", "title": "The wrong envelope", "who": "design",
		"text": "A courier has left us a rival's engine drawings. I haven't looked. I could look.",
		"answers": [
			{"text": "Have a good look.", "effects": {"car": {"power": 1.2}, "popularity": -7.0}},
			{"text": "Send them back.", "effects": {"popularity": 4.0, "engineer": -0.8}}]},
	{"id": "strange_wing", "title": "An odd idea", "who": "aero",
		"text": "I've drawn a wing that shouldn't work. The numbers say it does. I'd like a pile of money to find out.",
		"answers": [
			{"text": "Build it.", "effects": {"money": -0.05, "car": {"grip": 1.4}}},
			{"text": "Stick to the plan.", "effects": {"engineer": -1.0}}]},
	{"id": "night_shift", "title": "Burning the candle", "who": "manufacturing",
		"text": "The night shift is worn out. Give them a week off with pay, or we'll keep going and hope nobody drops anything.",
		"answers": [
			{"text": "Give them the week.", "effects": {"money": -0.02, "engineer": 1.2}},
			{"text": "Keep going.", "effects": {"car": {"cooling": 0.7, "reliability": -1.2}}}]},
	{"id": "old_machine", "title": "Scrap value", "who": "manufacturing",
		"text": "A collector wants to buy our oldest lathe. It's worth more to him than to anyone, but we do still use it.",
		"answers": [
			{"text": "Sell it.", "effects": {"money": 0.04, "car": {"reliability": -1.2}}},
			{"text": "It stays.", "effects": {"money": -0.01, "engineer": 0.6}}]},
	{"id": "job_offer", "title": "A better office", "who": "design",
		"text": "Another team has offered me a corner office and a bigger number. I'd rather stay, but I'd like to feel wanted.",
		"answers": [
			{"text": "Pay a bonus.", "effects": {"money": -0.025, "engineer": 1.0}},
			{"text": "Say you hope it works out.", "effects": {"engineer": -1.5}}]},
	{"id": "advert", "title": "Lights, camera", "who": "press",
		"text": "A soup company wants both drivers in a very silly advert. The pay is good. The costumes are not.",
		"answers": [
			{"text": "Put them in the costumes.", "effects": {"money": 0.045, "trust": -5.0, "trust_other": -5.0}},
			{"text": "Politely decline.", "effects": {"money": -0.005, "trust": 2.0, "trust_other": 2.0}}]},
	{"id": "documentary", "title": "Behind the scenes", "who": "press",
		"text": "We'd like to film your team for a month. You'd be famous. You'd also have us standing in every doorway.",
		"answers": [
			{"text": "Let them in.", "effects": {"popularity": 8.0, "car": {"grip": -0.6, "power": -0.6}}},
			{"text": "Keep the doors shut.", "effects": {"popularity": -3.0}}]},
	{"id": "rumor", "title": "Is it true?", "who": "press",
		"text": "We hear one of your drivers is looking for the exit. Comment now, or we print what we have.",
		"answers": [
			{"text": "Praise the driver in public.", "effects": {"trust": 6.0, "trust_other": -5.0, "popularity": 1.0}},
			{"text": "No comment.", "effects": {"trust": -4.0, "popularity": -1.0}}]},
]

## What the screens call the ones asking who aren't a person on the team.
const OUTSIDERS := {"fans": "The supporters' club", "press": "A reporter"}


static func new_state_fields() -> Dictionary:
	return {"dilemma": {}, "dilemma_week": FIRST_WEEK, "dilemmas_seen": []}


## Once a week: bring a question, or let an old one lapse.
static func advance(w: TeamWorld) -> void:
	var team: Dictionary = w.state.teams.get(w.player_team_id(), {})
	if team.is_empty():
		return
	if not w.state.dilemma.is_empty():
		w.state.dilemma.weeks_left -= 1
		if w.state.dilemma.weeks_left <= 0:
			answer(w, team, 1)
	elif w.week() >= w.state.dilemma_week and w.week() <= w.season_weeks() - WEEKS_TO_ANSWER:
		_ask(w, team)


## The season is over, or the player has left the team.
static func new_season(w: TeamWorld) -> void:
	w.state.dilemma = {}
	w.state.dilemma_week = FIRST_WEEK + w.rng.randi_range(0, 1)


## A question about a driver who has just left no longer needs an answer.
static func driver_gone(w: TeamWorld, driver_id: String) -> void:
	var asked: Dictionary = w.state.dilemma
	if asked.is_empty() or asked.driver_id != driver_id:
		return
	if asked.answers.any(func(a: Dictionary) -> bool: return a.effects.has("trust") or a.effects.has("learn")):
		w.state.dilemma = {}
		w.state.dilemma_week = w.week() + w.rng.randi_range(GAP[0], GAP[1])


static func find(id: String) -> Dictionary:
	for one: Dictionary in ALL:
		if one.id == id:
			return one
	return {}


static func _ask(w: TeamWorld, team: Dictionary) -> void:
	var fits: Array = ALL.filter(func(d: Dictionary) -> bool:
		return d.id not in w.state.dilemmas_seen and (d.who not in TeamBalance.DEPARTMENTS or not w.staff_in(team.id, d.who).is_empty()))
	if fits.is_empty():
		return
	var picked: Dictionary = fits[w.rng.randi_range(0, fits.size() - 1)]
	open(w, team, picked)


## Put one question to the player now.
static func open(w: TeamWorld, team: Dictionary, picked: Dictionary) -> void:
	var driver: Dictionary = w.state.drivers[team.cars[w.rng.randi_range(0, 1)].driver_id]
	var from: String = OUTSIDERS.get(picked.who, driver.name)
	if picked.who in TeamBalance.DEPARTMENTS:
		from = w.staff_in(team.id, picked.who).name
	var answers := []
	for a: Dictionary in picked.answers:
		var effects: Dictionary = a.effects.duplicate(true)
		if effects.has("money"):
			effects.money = TeamBalance.money(effects.money, team.tier)
		answers.append({"text": a.text, "effects": effects, "note": note(effects, driver.name)})
	w.state.dilemma = {
		"id": picked.id, "title": picked.title, "who": picked.who, "from": from, "text": picked.text, "answers": answers,
		"weeks_left": WEEKS_TO_ANSWER, "driver_id": driver.id,
	}
	w.state.dilemmas_seen = (w.state.dilemmas_seen + [picked.id]).slice(-REMEMBERED)
	w.note("dilemma", team.id, "%s: %s" % [from, picked.text], {"id": picked.id})


## What an answer does, in a few words, so nothing comes as a trap.
static func note(effects: Dictionary, driver_name: String) -> String:
	var said: Array[String] = []
	if effects.has("money"):
		said.append("costs money" if effects.money < 0 else "brings in money")
	if effects.has("popularity"):
		said.append("fans %s it" % ("like" if effects.popularity > 0.0 else "dislike"))
	if effects.has("trust"):
		said.append("%s trusts you %s" % [driver_name.get_slice(" ", driver_name.get_slice_count(" ") - 1), "more" if effects.trust > 0.0 else "less"])
	if effects.has("trust_other"):
		said.append("the other driver trusts you %s" % ("more" if effects.trust_other > 0.0 else "less"))
	for area: String in effects.get("car", {}):
		said.append("%s %s" % ["better" if effects.car[area] > 0.0 else "worse", area])
	for skill: String in effects.get("learn", {}):
		said.append("better %s driving" % skill)
	if effects.has("engineer"):
		said.append("the engineer works %s" % ("better" if effects.engineer > 0.0 else "less well"))
	var words := ", ".join(said)
	return words.left(1).to_upper() + words.substr(1) + "."


static func answer(w: TeamWorld, team: Dictionary, choice: int) -> Dictionary:
	var asked: Dictionary = w.state.dilemma
	if asked.is_empty() or team.id != w.player_team_id():
		return w.refuse("Nobody is waiting for an answer.")
	if choice < 0 or choice >= asked.answers.size():
		return w.refuse("There are two answers to choose from.")
	var effects: Dictionary = asked.answers[choice].effects
	if effects.get("money", 0) < 0 and team.money < -effects.money and choice == 0:
		return w.refuse("There isn't enough money for that.")
	if effects.has("money"):
		MoneyRules.book(team, effects.money, "dilemmas")
	PopularityRules.change(team, effects.get("popularity", 0.0))
	for d: Dictionary in w.team_drivers(team.id):
		var asking: bool = d.id == asked.driver_id
		d.trust = clampf(d.trust + effects.get("trust" if asking else "trust_other", 0.0), 0.0, 100.0)
		if asking:
			for skill: String in effects.get("learn", {}):
				d.skills[skill] += maxf(0.0, d.potential[skill] - d.skills[skill]) * effects.learn[skill]
	for area: String in effects.get("car", {}):
		var points: float = effects.car[area]
		team.car[area] = clampf(team.car[area] + points * (CarRules.headroom(team, area) if points > 0.0 else 1.0), 1.0, 100.0)
	if effects.has("engineer"):
		var s := w.staff_in(team.id, asked.who)
		if not s.is_empty():
			s.leadership = clampf(s.leadership + effects.engineer, 8.0, 96.0)
			s.technical = clampf(s.technical + effects.engineer, 8.0, 96.0)
			s.skill = (s.leadership + s.technical) / 2.0
	w.state.dilemma = {}
	w.state.dilemma_week = w.week() + w.rng.randi_range(GAP[0], GAP[1])
	w.note("dilemma_settled", team.id, "%s: %s" % [asked.title, asked.answers[choice].text], {"id": asked.id, "choice": choice})
	return {"ok": true, "note": asked.answers[choice].note}
