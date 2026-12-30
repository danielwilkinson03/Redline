class_name UiGame
extends RefCounted
## The running game, shared by every connector as app.game. This is only the
## outline; ui/connect/game.gd is the real one.

var app: UiApp
## The open career, or null. session.career and session.team hold its rules.
var session: GameSession
## The race that has just finished, for the debrief: {result, events}.
var last_race := {}


func opened() -> void:
	pass


## Saves now. Call it after each decision and each lap. The app also calls it when
## Android hides the game, and on back or close. Safe to call at any time.
func save() -> void:
	pass


## Adds events from the rules to the news on the home screen.
func news(_events: Array) -> void:
	pass


## The screen to open when the player asks for this one.
func route(id: String) -> String:
	return id
