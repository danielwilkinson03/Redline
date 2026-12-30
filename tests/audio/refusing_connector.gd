extends UiConnector
## Stands in for rules that turn the player down.


func on_action(_name: String, _payload: Dictionary) -> bool:
	refused = true
	return true
