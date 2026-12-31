class_name TrackFacts
## What a track asks of cars and drivers, in words and gauges, for the race page and preparation.


static func demands(track: Dictionary) -> Array:
	var asks: Dictionary = track["demands"]
	var ease := 0.0
	for zone: Dictionary in track["overtaking_zones"]:
		ease = maxf(ease, zone["ease"])
	ease = clampf(ease - (float(asks["dirty_air"]) - 1.0) * 0.4, 0.05, 1.0)
	var found := [
		_level("Tire wear", (float(asks["tire_wear"]) - 0.6) / 1.1, ["Low", "Medium", "High"]),
		{"title": "What counts", "word": "Power" if asks["power"] > 0.55 else ("Grip" if asks["power"] < 0.45 else "Power and grip"), "value": asks["power"]},
		_level("Passing", ease, ["Hard", "Possible", "Easy"]),
	]
	# Only worth a line when this track is unusual.
	for extra: Array in [["fuel_use", "Fuel use"], ["cooling", "Engine heat"], ["reliability", "Strain on the car"]]:
		if float(asks[extra[0]]) >= 1.15:
			found.append(_level(extra[1], clampf(float(asks[extra[0]]) - 0.4, 0.0, 1.0), ["High", "High", "Very high"]))
	return found


static func _level(title: String, value: float, words: Array) -> Dictionary:
	value = clampf(value, 0.05, 1.0)
	return {"title": title, "word": words[0 if value < 0.36 else (1 if value < 0.62 else 2)], "value": value}


static func rain(track: Dictionary) -> String:
	var chance: float = track.get("weather", {}).get("rain_chance", 0.0)
	return "Rare" if chance < 0.15 else "Possible" if chance < 0.4 else "Likely"
