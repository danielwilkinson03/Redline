class_name TeamConnector
extends UiConnector
## What the drivers, car and Team screens share when joined to the rules. Choices go through
## TeamWorld and are saved at once. Previews come from WhatIf and the rule files, so what the
## player is told and what happens are worked out by the same code.

const AREA_WORDS := {"power": "Power", "grip": "Grip", "cooling": "Cooling", "reliability": "Reliability"}
const PART_NAMES := {"power": "Engine", "grip": "Wings and floor", "cooling": "Radiators", "reliability": "Gearbox"}
const BUILDING_NAMES := {"workshop": "Workshop", "simulator": "Simulator", "test_lab": "Test lab", "academy": "Driver academy"}


func world() -> TeamWorld:
	return app.game.session.team


func career() -> Career:
	return app.game.session.career


func team_id() -> String:
	return career().player_team_id


func team() -> Dictionary:
	return world().team(team_id())


## True, with a message to the player, while a race is under way: its cars and drivers are set.
func race_running() -> bool:
	if app.game.session.live == null:
		return false
	refused = true
	app.refresh()
	screen.tell("Finish the race first", "Your team can't change while the cars are on track.")
	return true


## Saves and redraws after a choice, or says why it was refused.
func done(answer: Dictionary) -> void:
	if answer.ok:
		app.game.save()
	app.refresh()
	if not answer.ok:
		refused = true
		screen.tell("That didn't work", answer.reason)


## For UiScreen.money_effect(). See WhatIf.money() for `change`.
func effect(change := {}) -> Dictionary:
	return WhatIf.money(world(), team(), change)


## "Ready in 5 weeks, in time for Cinder Quay."
func ready_words(weeks: int) -> String:
	var c := career()
	var words := "Ready in %s" % count(weeks, "week")
	if c.phase == Career.SEASON_OVER:
		return words + "."
	for race: Dictionary in c.calendar[c.player_series()]:
		if race.week >= c.week + weeks:
			return "%s, in time for %s." % [words, app.game.track(race.track_id).get("name", "the next race")]
	return words + ", after this season's last race."


static func count(n: int, thing: String) -> String:
	return "%d %s%s" % [n, thing, "" if n == 1 else "s"]


## How many more seasons, in words. seasons_left counts the one being raced.
static func contract_words(seasons_left: int) -> String:
	return "ends this season" if seasons_left <= 1 else "%s after this" % count(seasons_left - 1, "season")
