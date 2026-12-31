class_name CareerStage
extends Control
## Shows one screen of the real app on a real career, for a picture.

@export var screen := "home"
## Play this many weeks first. Races are decided from the ratings.
@export var weeks := 0
## Properties to set on the screen, such as {"_step": "teams"}.
@export var setup := {}
## Whole seasons to play before those weeks.
@export var seasons := 0
@export var press := ""
## Play on to the week of a special event.
@export var to_event := false
## Run out of money after those weeks and take over another team.
@export var go_broke := false
## Show the bottom of a long screen.
@export var to_end := false

const Game := preload("res://ui/connect/game.gd")
const ROOT := "user://career_pictures"


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiScreen.pretend_insets = UiStage.INSETS
	Game.root = ROOT
	Game.fixed_seed = 7
	SaveStore.new(ROOT).erase(Game.SLOT)
	var app := UiApp.new()
	add_child(app)
	Look.reduce_motion = true
	Look.text_scale = 1.0
	app.game.start_career("copper_finch")
	var career: Career = app.game.session.career
	if to_event:
		weeks = career.planned_events()[0].week
	for i in seasons:
		_play(app, career, SeasonFormat.WEEKS)
		app.game.next_season()
	_play(app, career, weeks)
	if go_broke:
		while career.phase != Career.TEAM_LOST:
			if career.phase == Career.RACE:
				_play(app, career, career.week)
			app.game.session.team.team(career.player_team_id).money = -9_000_000
			app.game.next_week()
		app.game.take_over(career.team_offers()[0])
	app.go(screen)
	if app.current == "menu" and screen == "menu":
		app.refresh()
	for key: String in setup:
		app.screen.set(key, setup[key])
	if not setup.is_empty():
		app.refresh()
	if press != "":
		_press.call_deferred(app)
	if to_end:
		await get_tree().process_frame
		await get_tree().process_frame
		for box: ScrollContainer in app.screen.find_children("*", "ScrollContainer", true, false):
			box.scroll_vertical = 100_000


func _play(app: UiApp, career: Career, to_week: int) -> void:
	while career.week < to_week or (to_week > 0 and career.phase == Career.RACE):
		if career.phase == Career.RACE:
			var setup := career.race_setup(app.game.session.team)
			career.finish_race(QuickRace.run(career.due_race(), setup.entries, setup.laps, str(setup.seed)), app.game.session.team)
		else:
			# Nobody is signing sponsors here, so keep the team from running out of money.
			var mine: Dictionary = app.game.session.team.team(career.player_team_id)
			mine.money = maxi(int(mine.money), 500_000)
			app.game.next_week()


func _press(app: UiApp) -> void:
	for b: Button in app.find_children("*", "Button", true, false):
		if b.accessibility_name.begins_with(press):
			b.pressed.emit()
			return


func _exit_tree() -> void:
	SaveStore.new(ROOT).erase(Game.SLOT)
	Game.root = "user://saves"
	Game.fixed_seed = -1
	UiScreen.pretend_insets = Vector2(-1, -1)
	Look.reduce_motion = false
