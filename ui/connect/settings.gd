extends UiConnector
## Settings are real already. The career parts are added when careers are.


func get_data() -> Dictionary:
	var d := UiSettings.get_all()
	d.sound = UiSound.get_volume("sound")
	d.music = UiSound.get_volume("music")
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	d.version = version if version != "" else "preview"
	d.has_career = false
	return d
