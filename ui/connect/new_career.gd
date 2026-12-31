extends UiConnector
## Starting a career, with a team of the player's own or one that already races.

## Names offered to anyone who can't think of one. None belongs to a team in data/.
const NAMES: Array[String] = ["Red Kite Racing", "Longshot Motorsport", "Second Gear", "Tin Roof Racing", "Night Shift Motors",
	"Blue Heron Racing", "Harbor Street", "Ninth Hour Racing", "Loose Wheel", "Granite & Sons"]


func needs_career() -> bool:
	return false


func get_data() -> Dictionary:
	var world: TeamWorld = app.game.draft()
	var teams := []
	for t: Dictionary in world.teams_in(SeasonFormat.SERIES_ORDER[0]):
		var story: Dictionary = app.game.team_story(t.id)
		var cars: Array = world.race_entries([t.id])
		var ratings := {}
		for area: String in ["power", "grip", "cooling", "reliability"]:
			ratings[area] = (cars[0].car[area] + cars[1].car[area]) / 2.0
		teams.append({
			"id": t.id, "name": t.name, "color": t.colors.ribbon, "home": story.get("home", ""),
			"blurb": story.get("blurb", ""), "starter": story.get("starter_pick", false),
			"money": t.money, "place": world.strength_rank(t.id), "ratings": ratings,
			"drivers": world.team_drivers(t.id).map(func(d: Dictionary) -> String: return d.name),
		})
	teams.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a.starter if a.starter != b.starter else a.place < b.place)
	return {
		"problem": app.game.problem,
		"intro": "Every career begins in the %s, with a small team and a long way to go." % SeasonFormat.SERIES_NAMES[SeasonFormat.SERIES_ORDER[0]],
		"teams": teams,
		"own": _own(world),
		"replaces": app.game.about() if app.game.has_career() else "",
	}


func on_action(name: String, payload: Dictionary) -> bool:
	if name == "check_team":
		screen.problem = OwnTeam.problem(app.game.draft(), payload)
		refused = screen.problem != ""
		return true
	if name in ["start_career", "start_own_team"]:
		if app.game.start_career(payload.get("id", ""), payload.spec if name == "start_own_team" else {}):
			app.go("home")
		else:
			refused = true
			app.refresh.call_deferred()
		return true
	return false


func _own(world: TeamWorld) -> Dictionary:
	var first: String = SeasonFormat.SERIES_ORDER[0]
	var seller := OwnTeam.seller(world, first)
	var series := []
	for s: Dictionary in app.game.world().series:
		series.append({"id": s.id, "name": s.name, "blurb": s.blurb, "open": s.id == first})
	return {"names": NAMES, "longest": OwnTeam.LONGEST_NAME, "series": series,
		"seller": {"name": seller.name, "money": seller.money, "drivers": world.team_drivers(seller.id).map(func(d: Dictionary) -> String: return d.name)}}
