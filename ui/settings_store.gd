class_name UiSettings
## The player's settings, kept apart from saved games so that erasing a career
## or a damaged save never touches them. Sound keeps its own volumes.

const DEFAULTS := {"text_scale": 1.0, "reduce_motion": false, "slow_for_calls": true, "tips": true, "tips_seen": []}

static var path := "user://settings.cfg"


static func get_all() -> Dictionary:
	var file := ConfigFile.new()
	file.load(path)  # A missing or damaged file just means the defaults.
	var out := {}
	for key: String in DEFAULTS:
		var value: Variant = file.get_value("settings", key, DEFAULTS[key])
		out[key] = value if typeof(value) == typeof(DEFAULTS[key]) else DEFAULTS[key]
	out.tips_seen = out.tips_seen.duplicate()  # Never hand out the default itself.
	out.text_scale = clampf(out.text_scale, 1.0, 1.12)
	return out


static func put(key: String, value: Variant) -> void:
	remember(key, value)
	apply()


## Keeps a value that changes nothing about how screens look.
static func remember(key: String, value: Variant) -> void:
	var file := ConfigFile.new()
	file.load(path)
	file.set_value("settings", key, value)
	if file.save(path) != OK:
		push_warning("Settings could not be saved")


static func apply() -> void:
	var all := get_all()
	Look.text_scale = all.text_scale
	Look.reduce_motion = all.reduce_motion
