class_name WeekendGame
extends "res://ui/connect/game.gd"
## The real game with a career already at its first race week, for testing and photographing the
## race weekend screens. Saves go in a folder of their own.

const FOLDER := "user://test_weekend"
const Game := preload("res://ui/connect/game.gd")


static func make(career_seed := 5, team := "copper_finch") -> WeekendGame:
	Game.root = FOLDER
	Game.fixed_seed = career_seed
	var game := WeekendGame.new()
	game.opened()
	game.start_career(team)
	while game.session.career.phase == Career.MANAGE:
		game.next_week()
	return game


static func clean_up() -> void:
	var store := SaveStore.new(FOLDER)
	store.erase(SLOT)
	store.erase(NEXT_SLOT)
	Game.root = "user://saves"
	Game.fixed_seed = -1


## Closes the game and opens the save again, as if Android had ended the app.
func reopen() -> void:
	save_now()
	session = null
	last_race = {}
	open_career()
