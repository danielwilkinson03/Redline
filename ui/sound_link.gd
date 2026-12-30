class_name UiSound
## Sends interface sounds to the `Sound` autoload, and stays silent without it,
## as in tests of a single screen.


## How many sounds have been asked for. Lets a button tell whether its press already made one.
static var asked := 0


static func _sound() -> Node:
	var loop := Engine.get_main_loop() as SceneTree
	return loop.root.get_node_or_null("Sound") if loop != null else null


static func play(effect: String) -> void:
	asked += 1
	var s := _sound()
	if s != null and s.has_method("play"):
		s.call("play", StringName(effect))


static func music(piece: String) -> void:
	var s := _sound()
	if s != null and s.has_method("play_music"):
		s.call("play_music", StringName(piece))


## which: "sound" or "music". value: 0 to 1.
static func set_volume(which: String, value: float) -> void:
	var s := _sound()
	if s != null:
		s.set("music_volume" if which == "music" else "effects_volume", value)


static func get_volume(which: String) -> float:
	var s := _sound()
	var value: Variant = s.get("music_volume" if which == "music" else "effects_volume") if s != null else null
	return value if value is float else 0.7
