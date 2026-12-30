class_name UiGame
extends RefCounted
## The running game, shared by every connector as app.game. The career work adds
## ui/connect/game.gd extending this. Until then every screen uses sample data.

var app: UiApp


func opened() -> void:
	pass


## Called when Android hides the game, and on back or close. Must be quick, and
## safe to call at any time.
func save() -> void:
	pass
