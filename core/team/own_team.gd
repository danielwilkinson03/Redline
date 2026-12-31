class_name OwnTeam
extends RefCounted
## A team the player makes up. Every series has a fixed number of places, so the new team buys the
## entry of the weakest one there, and keeps its drivers, engineers and buildings to begin with.

const ID := "own_team"
const LONGEST_NAME := 26


## What is wrong with a team before it is made, for the screen to show. "" when it will do.
## spec: {name, series_id, colors: {primary, secondary, ribbon}, badge: {shape, mark}, code?}
static func problem(w: TeamWorld, spec: Dictionary) -> String:
	var name := clean(str(spec.get("name", "")))
	if name.length() < 2:
		return "The team needs a name."
	if name.length() > LONGEST_NAME:
		return "That name is too long. Up to %d letters fit." % LONGEST_NAME
	for t: Dictionary in w.state.teams.values():
		if t.name.to_lower() == name.to_lower() or t.short_name.to_lower() == name.to_lower():
			return "There is already a team called %s." % t.name
	if not w.state.series.has(spec.get("series_id", "")):
		return "Choose a championship to enter."
	var colors: Dictionary = spec.get("colors", {})
	for key: String in ["primary", "secondary", "ribbon"]:
		if not Color.html_is_valid(str(colors.get(key, ""))):
			return "Choose the team's colors."
	for key: String in ["shape", "mark"]:
		if not str(spec.get("badge", {}).get(key, "")).is_valid_identifier():
			return "Choose a badge."
	if w.state.teams.has(ID):
		return "You have already made a team."
	return ""


## One line of ordinary text: no line breaks, no double spaces.
static func clean(name: String) -> String:
	var words: Array[String] = []
	for word: String in name.strip_escapes().split(" ", false):
		words.append(word)
	return " ".join(words)


## The team whose entry a new one would buy.
static func seller(w: TeamWorld, series_id: String) -> Dictionary:
	return w.team(w.ranked_teams(series_id)[-1])


## Call before the career begins. Returns {ok, team_id, replaced} or {ok, reason}.
static func found(w: TeamWorld, spec: Dictionary) -> Dictionary:
	var wrong := problem(w, spec)
	if wrong != "":
		return w.refuse(wrong)
	var old := seller(w, spec.series_id)
	var replaced := {"id": old.id, "name": old.name}
	var team: Dictionary = old
	var name := clean(spec.name)
	w.state.teams.erase(old.id)
	w.state.names.erase(old.name)
	w.state.names[name] = true
	team.id = ID
	team.name = name
	team.short_name = name
	team.code = _code(w, str(spec.get("code", "")), name)
	team.colors = {}
	for key: String in ["primary", "secondary", "ribbon"]:
		team.colors[key] = "#" + Color.html(spec.colors[key]).to_html(false)
	team.badge = {"shape": str(spec.badge.shape), "mark": str(spec.badge.mark)}
	for i in team.cars.size():
		team.cars[i].car_id = "%s_%d" % [ID, i + 1]
	for person: Dictionary in w.state.drivers.values() + w.state.staff.values():
		if person.team_id == replaced.id:
			person.team_id = ID
		if person.get("next", {}).get("team_id", "") == replaced.id:
			person.next.team_id = ID
	w.state.teams[ID] = team
	# Nobody knows the newcomer yet.
	team.popularity = 40.0
	SponsorRules.new_offers(w, team)
	return {"ok": true, "team_id": ID, "replaced": replaced}


## Three letters nobody else in the world uses.
static func _code(w: TeamWorld, wanted: String, name: String) -> String:
	var used := {}
	for t: Dictionary in w.state.teams.values():
		used[t.code] = true
	var letters := ""
	for letter: String in (wanted + name).to_upper():
		if letter >= "A" and letter <= "Z":
			letters += letter
	letters = letters.rpad(3, "X")
	if not used.has(letters.left(3)):
		return letters.left(3)
	for i in range(1, letters.length()):
		for j in range(i + 1, letters.length()):
			var code := letters[0] + letters[i] + letters[j]
			if not used.has(code):
				return code
	for n in range(65, 91):
		if not used.has(letters.left(2) + char(n)):
			return letters.left(2) + char(n)
	return letters.left(3)
