class_name UiStage
extends Control
## Shows one screen inside the real app with its sample data, for a picture.

@export var screen := "menu"
## Properties to set on the screen, such as {"_step": "cars"}.
@export var setup := {}
## Function on the sample file that gives the data.
@export var sample := "get_data"
## Function to call on the screen once it is showing, such as "_open_pit".
@export var then_call := ""
## Start of the spoken name of a button to press once the screen is showing.
@export var press := ""
@export var text_scale := 1.0

## An estimate of the room a Pixel 9 Pro keeps for its camera and gesture bar.
const INSETS := Vector2(152, 72)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiScreen.pretend_insets = INSETS
	var app := UiApp.new()
	app.current = "stage"
	add_child(app)
	# After the app has applied the player's own settings.
	Look.reduce_motion = true
	Look.text_scale = text_scale
	app.go(screen)
	for key: String in setup:
		app.screen.set(key, setup[key])
	app.screen.show_data(load("res://ui/sample/%s.gd" % screen).call(sample))
	if then_call != "":
		app.screen.call(then_call)
	if press != "":
		_press.call_deferred(app)


func _press(app: UiApp) -> void:
	for b: Button in app.find_children("*", "Button", true, false):
		if b.accessibility_name.begins_with(press):
			b.pressed.emit()
			return


func _exit_tree() -> void:
	UiScreen.pretend_insets = Vector2(-1, -1)
	Look.reduce_motion = false
	Look.text_scale = 1.0
