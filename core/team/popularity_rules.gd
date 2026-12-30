class_name PopularityRules
extends RefCounted
## How much the public likes a team, 0 to 100. Popular teams get bigger sponsor offers, and drivers
## join them for less. Beating expectations raises it, and so do some dilemma answers.
##
## The player's team also hears about it: state.posts holds what fans, the press and sponsors say,
## newest first: {season, week, from: "fan", "press" or "sponsor", name, text, good}.

const KEPT := 24
const WIN := 2.0
const PODIUM := 1.0
const BOTH_OUT := -1.5
## Weekly pull back toward 50, so old glory fades.
const FADE := 0.015
## The place the public hopes for sits halfway between what the car deserves and this one, mid-field in a
## grid of 20, so a team can't stay loved only for being less bad than feared.
const MIDDLE_PLACE := 10.0
## How far the final table moves a team toward what its place deserves.
const SEASON_PULL := 0.25

const FANS: Array[String] = ["gravel_trap_gail", "apex_and_onions", "third_row_theo", "box_box_bex", "wet_weather_wim",
	"pitlane_pippa", "slipstream_sid", "marshal_mo", "chicane_charlie", "late_apex_lou"]
const PRESS: Array[String] = ["The Paddock Lantern", "Grid & Garage", "Sunday Circuit", "The Chequered Post", "Tarmac Weekly"]

## {team} is the team, {driver} its best finisher and {place} where they came.
const WORDS := {
	"fan": {
		"great": ["{driver} was unreal today. I have no voice left.", "Best day I've had at a track in years. Go on, {team}!",
			"My kids have painted the shed in {team} colors. I didn't stop them."],
		"good": ["{place} for {driver}. We'll take that all day long.", "{team} keep making me look clever for backing them.",
			"Quietly brilliant from {team} again."],
		"poor": ["{place}? I got sunburned for {place}?", "Something isn't right at {team}. You can hear it from the grandstand.",
			"I'll still be there next time. But I'll be sighing."],
		"awful": ["Drove four hours to watch both cars get towed.", "{team} finished the day with the same number of cars as me.",
			"I'm not angry with {team}. I'm just wearing a plain hat now."],
	},
	"press": {
		"great": ["{team} made a strong field look ordinary, and {driver} was at the heart of it.", "Remember the date: {driver} and {team} have arrived."],
		"good": ["{team} left with more than the form book said they should.", "Tidy stops, clear thinking: {place} was no accident for {team}."],
		"poor": ["{team} had the car for better than {place}.", "Rivals no longer check their mirrors for {team}."],
		"awful": ["Two cars, no finishers. {team} need a long look at themselves.", "A day {team} will want to forget, and we intend to remind them."],
	},
}
const SPONSOR_WORDS := {
	true: ["We asked, {team} delivered. Money well spent.", "Our name looks good on a team like this."],
	false: ["We believe in {team}. We'd believe harder with a result.", "Not the afternoon we paid for, but there's always the next one."],
}


static func change(team: Dictionary, amount: float) -> void:
	team.popularity = clampf(team.popularity + amount, 0.0, 100.0)


static func advance(team: Dictionary) -> void:
	team.popularity = lerpf(team.popularity, 50.0, FADE)


## `places` are the team's finishing places, best first; `expected` is where its better car ought to have come.
static func after_race(w: TeamWorld, team: Dictionary, places: Array, expected: int, driver_name: String) -> void:
	var amount := BOTH_OUT
	if not places.is_empty():
		amount = clampf(((expected + MIDDLE_PLACE) / 2.0 - places[0]) * 0.35, -1.5, 2.0)
		amount += WIN if places[0] == 1 else PODIUM if places[0] <= 3 else 0.0
	change(team, amount)
	if team.id != w.player_team_id():
		return
	var mood := "awful" if places.is_empty() else "great" if amount >= 2.0 else "good" if amount >= 0.0 else "poor"
	var facts := {"team": team.short_name, "driver": driver_name, "place": "" if places.is_empty() else ordinal(places[0])}
	_post(w, "fan", TeamNames.pick(FANS, w.rng), TeamNames.pick(WORDS.fan[mood], w.rng).format(facts), amount >= 0.0)
	_post(w, "press", TeamNames.pick(PRESS, w.rng), TeamNames.pick(WORDS.press[mood], w.rng).format(facts), amount >= 0.0)


## The main sponsor has its say too.
static func sponsor_post(w: TeamWorld, team: Dictionary, deal: Dictionary, met: bool) -> void:
	if team.id == w.player_team_id() and deal.slot == "main":
		_post(w, "sponsor", deal.name, TeamNames.pick(SPONSOR_WORDS[met], w.rng).format({"team": team.short_name}), met)


static func season_end(team: Dictionary, position: int, count: int) -> void:
	team.popularity = lerpf(team.popularity, lerpf(85.0, 20.0, float(position - 1) / maxi(1, count - 1)), SEASON_PULL)


static func _post(w: TeamWorld, from: String, name: String, text: String, good: bool) -> void:
	w.state.posts.push_front({"season": w.state.season, "week": w.state.week, "from": from, "name": name, "text": text, "good": good})
	w.state.posts = w.state.posts.slice(0, KEPT)


static func ordinal(n: int) -> String:
	return "%d%s" % [n, "th" if n % 100 in [11, 12, 13] else {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")]
