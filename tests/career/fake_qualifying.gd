class_name FakeQualifying
extends RefCounted
## Stands in for qualifying: one step, and the grid is the entry list backwards.

const SAVE_VERSION := 1

var setup := {}
var done := false


static func create(race_setup: Dictionary) -> FakeQualifying:
	var qualifying := FakeQualifying.new()
	qualifying.setup = race_setup
	return qualifying


func is_finished() -> bool:
	return done


func result() -> Dictionary:
	var grid: Array = setup["entries"].map(func(e: Dictionary) -> String: return e["car_id"])
	grid.reverse()
	return {"grid": grid}


func to_dict() -> Dictionary:
	return {"phase": "qualifying", "setup": setup.duplicate(true), "done": done}


static func from_dict(data: Dictionary) -> FakeQualifying:
	var qualifying := FakeQualifying.new()
	qualifying.setup = data["setup"]
	qualifying.done = data["done"]
	return qualifying


static func migrate(data: Dictionary, _from_version: int) -> Dictionary:
	return data
