extends UiConnector

## Opens in the phone's browser, so the game itself never needs the internet permission.
const NEWEST := "https://github.com/danielwilkinson03/Redline/releases/latest"

## A test puts its own here, so that no browser opens.
static var open_link: Callable = OS.shell_open


func needs_career() -> bool:
	return false


func get_data() -> Dictionary:
	var d := UiSettings.get_all()
	d.sound = UiSound.get_volume("sound")
	d.music = UiSound.get_volume("music")
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	d.version = version if version != "" else "preview"
	d.has_career = app.game.has_career()
	d.career_note = app.game.about() + "."
	return d


func on_action(name: String, payload: Dictionary) -> bool:
	if name == "see_newest":
		open_link.call(NEWEST)
		return true
	if name == "erase_career" and payload.get("confirmed", false):
		app.game.erase_career()
		app.go("menu")
		return true
	return false
