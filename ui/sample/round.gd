## Sample data for one race of the season. Made up.


static func get_data() -> Dictionary:
	return {
		"title": "Cinder Quay", "subtitle": "Foundry Cup, round 4 of 8, week 12", "points": SampleWorld.loop("cinder_quay"),
		"blurb": "A lap of a retired steel harbor, under the cranes and past the old furnace halls.",
		"problem": {"title": "One stop or two?", "problem": "Both take almost the same time here. Choose the one that keeps your cars out of traffic."},
		"facts": [{"title": "Laps", "value": "12"}, {"title": "One lap", "value": "2.2 km"}, {"title": "Rain", "value": "Possible"}],
		"demands": [{"title": "Tire wear", "word": "Medium", "value": 0.4}, {"title": "What counts", "word": "Power and grip", "value": 0.5}, {"title": "Passing", "word": "Easy", "value": 0.7}],
		"goals": [{"sponsor": "Voltane Batteries", "text": "Finish a car 4th or higher", "pay": 48_000}, {"sponsor": "Harbor Rope Co", "text": "Finish ahead of Halden Motor", "pay": 26_000}],
		"order": [], "podium": [], "notes": [],
	}


## The same race once it has been run.
static func get_result() -> Dictionary:
	var race := UiApp.sample("results")
	return get_data().merged({"goals": [], "order": race.order, "podium": race.podium, "notes": race.notes}, true)
