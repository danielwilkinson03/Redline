## Sample data for a what-if replay: the pit wall's data and `replay`, the words on its pause panel. Made up.


static func get_data() -> Dictionary:
	var d: Dictionary = load("res://ui/sample/race.gd").get_data()
	d.replay = {"begun": false, "title": "What if, from lap 7",
		"text": "You are on the pit wall again. Okafor is 5th, Vrel is 9th. In the real race, Okafor stopped on lap 9 for wet tires. Stops from your plan still happen. Any other calls you made later are yours to make again."}
	return d
