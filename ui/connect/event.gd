extends TeamConnector
## An invitation to a special event: its rules and stakes, worked out before the player commits.

const RoadModel := preload("res://core/race/track_model.gd")


func get_data() -> Dictionary:
	var offer := career().open_event()
	if offer.is_empty():
		app.go.call_deferred("home")
		return app.sample("event")
	var event := SpecialEvents.find(offer.id)
	var terms := career().event_terms(offer.id)
	var setup := career().event_preview(offer, world())
	var normal: Dictionary = app.game.track(offer.track_id)
	var mine := RaceWeekend.mine(setup)
	var facts := [
		{"title": "Length", "value": "%d laps, about %d minutes" % [setup.laps, roundi(RoadModel.new(normal).lap_time * setup.laps * 1.04 / 60.0)]},
		{"title": "Rivals", "value": "The %s" % app.game.series_name().trim_prefix("Redline ")},
	]
	if event.get("grid", "") == "weakest_first":
		var places := mine.map(func(e: Dictionary) -> String: return Look.ordinal(e.grid))
		facts.append({"title": "You would start", "value": " and ".join(places)})
	elif event.has("grid"):
		facts.append({"title": "You would start", "value": "Drawn after you enter"})
	return {
		"money": team().money, "title": event.title, "twist": event.twist, "text": event.text,
		"track": {"name": normal.name, "points": normal.points, "problem": normal.get("strategy", {}).get("title", "")},
		"facts": facts, "keep": event.keep, "risk": event.risk, "fee": terms.fee, "prizes": terms.prizes,
		"effect": effect({"cost": terms.fee}), "can_enter": team().money >= terms.fee,
	}


func on_action(name: String, _payload: Dictionary) -> bool:
	if name != "enter_event":
		return false
	var answer := career().enter_event(world())
	if not answer.ok:
		done(answer)
		return true
	app.game.save()
	app.go("home")
	app.game.go_racing()
	return true
