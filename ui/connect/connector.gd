class_name UiConnector
extends RefCounted
## Joins one screen to the game's rules. To connect a screen, add
## ui/connect/<screen id>.gd extending this. The app finds it by name, so
## connecting two screens never means editing the same file.

var app: UiApp
var screen: UiScreen
## Set in on_action when the rules turn the player down, such as when money is short.
var refused := false


## Everything the screen shows. The keys are those in ui/sample/<screen id>.gd.
func get_data() -> Dictionary:
	return {}


## The player did something. Return true if it is dealt with; otherwise the app
## handles "go" and "back" itself.
func on_action(_name: String, _payload: Dictionary) -> bool:
	return false


## Every frame while the screen is showing, for live screens.
func tick(_delta: float) -> void:
	pass


## The screen is about to go away.
func closing() -> void:
	pass
