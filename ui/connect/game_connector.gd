class_name UiGame
extends RefCounted
## The running game, shared by every connector as app.game. This is only the
## outline; ui/connect/game.gd is the real one.

var app: UiApp
## The open career, or null. session.career and session.team hold its rules.
var session: GameSession
## The race that has just finished, for the results and the debrief. See finish_race().
var last_race := {}


func opened() -> void:
	pass


## Call it after each decision and each lap. During a race it saves in the
## background, to keep the picture smooth.
func save() -> void:
	pass


## Saves and waits until it is done. The app calls it when Android hides the game,
## and on back or close.
func save_now() -> void:
	pass


## Finishes any save still being written. The app calls it as it closes: Godot crashes
## on the way out if a background save was never waited for.
func finish_saving() -> void:
	pass


## Scores the live race once it is over, and keeps what the results need in last_race.
func finish_race() -> void:
	pass


## True during a quick race, which is never saved.
func is_quick() -> bool:
	return false


## Called just before a screen opens.
func entering(_id: String) -> void:
	pass


## The screen to open when the player asks for this one.
func route(id: String) -> String:
	return id


## The color of the team being played.
func color() -> Color:
	return Look.CREAM


## What the team is likely to gain or lose in a month, on average, until the season ends.
func money_a_month() -> int:
	return 0


## How a team's badge is drawn: {shape, mark}.
func badge(id: String) -> Dictionary:
	return TeamBadge.look_for(id)
