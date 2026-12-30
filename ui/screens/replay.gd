extends "res://ui/screens/race.gd"
## The pit wall during a what-if replay of a finished race. Everything works as in a real race,
## but it says it is a replay and can be stopped or skipped to the end at any time.


func _init() -> void:
	super()
	done_words = "See how it compares"
	done_screen = "what_if"


func _update() -> void:
	super()
	_lap.text = "What if? Lap %d of %d" % [data.state.lap, data.state.laps]


func _pause_panel() -> Control:
	var brief: Dictionary = data.replay
	return Ui.col([
		Ui.col([Ui.text(brief.title, "title"), Ui.text(brief.text, "body", Look.MUTED)], 12),
		Tap.words("Take over" if not data.replay.begun else "Back to the replay", "main", "play").then(func() -> void: _pause_sheet.close()),
		Tap.words("Skip to the finish", "plain", "", "Nobody asks you anything on the way.").then(func() -> void:
			_pause_sheet.close()
			act("skip")),
		Tap.words("Stop the replay", "plain", "", "Your real result is safe either way.").then(func() -> void: go("what_if")),
	], 28)
