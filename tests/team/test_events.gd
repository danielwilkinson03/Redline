extends TestCase
## What a special event does to the player's team, and to nobody else.

var world: TeamWorld
var mine: Dictionary


func before_each() -> void:
	world = TeamWorld.create(3, [{"id": "foundry_cup", "tier": 1, "team_count": 10}])
	world.set_player_team(world.team_ids()[4])
	mine = world.team(world.player_team_id())


func test_the_fee_is_paid_or_refused() -> void:
	mine.money = 100_000
	check_equal(world.enter_event(mine.id, _terms({"fee": 40_000})).ok, true)
	check_equal([mine.money, mine.ledger.event_fees], [60_000, -40_000])
	check_equal(world.enter_event(mine.id, _terms({"fee": 70_000})).ok, false)
	check_equal(mine.money, 60_000)


func test_prizes_repairs_and_learning() -> void:
	mine.money = 0
	var d: Dictionary = world.driver(mine.cars[0].driver_id)
	d.skills.wet = 30.0
	d.potential.wet = 80.0
	var record: Dictionary = d.record.duplicate()
	var reliability: float = mine.car.reliability
	var room := CarRules.headroom(mine, "reliability")
	var rivals := _rivals()
	world.on_event_result(_result({mine.cars[0].driver_id: 1, mine.cars[1].driver_id: 20}, true), _terms({"prizes": [90_000, 50_000], "learn": {"wet": 0.1}, "proving": 1.0}))
	check_equal(mine.ledger.event_prizes, 90_000)
	check_equal(mine.money, 90_000 - TeamBalance.money(TeamBalance.CRASH_REPAIR, 1))
	check_near(d.skills.wet, 35.0, 0.5)
	check_equal(d.record, record, "a championship record counts an event")
	check_near(mine.car.reliability, reliability + room, 0.01, "one car finished")
	check_equal(mine.season_races, 0, "it counted as a championship race")
	check(_rivals() == rivals, "a rival changed")
	check_equal(world.validate(), [])


func test_borrowed_cars_cost_no_repairs_and_teach_nothing() -> void:
	mine.money = 0
	var car: Dictionary = mine.car.duplicate()
	world.on_event_result(_result({mine.cars[0].driver_id: 3, mine.cars[1].driver_id: 20}, true), _terms({"same_cars": true, "proving": 1.0}))
	check_equal(mine.money, 0)
	check(mine.car == car, "the car changed")


func test_a_borrowed_car_breaking_costs_no_trust() -> void:
	for same_cars: bool in [true, false]:
		var d: Dictionary = world.driver(mine.cars[1].driver_id)
		d.trust = 50.0
		var result := _result({mine.cars[0].driver_id: 3, mine.cars[1].driver_id: 20}, true)
		result.classification[19].dnf_cause = "mechanical"
		world.on_event_result(result, _terms({"same_cars": same_cars}))
		check_equal(d.trust, 50.0 if same_cars else 47.0)


func _terms(changes: Dictionary) -> Dictionary:
	return {"fee": 0, "prizes": [], "learn": {}, "proving": 0.0, "same_cars": false}.merged(changes, true)


func _rivals() -> Dictionary:
	var out := {}
	for t: Dictionary in world.state.teams.values():
		if t.id != mine.id:
			out[t.id] = [t.duplicate(true), world.team_drivers(t.id).duplicate(true)]
	return out


## The player's drivers in the places given; the car in the last place crashed.
func _result(places: Dictionary, crash: bool) -> Dictionary:
	var rows := []
	var others := []
	for t: Dictionary in world.state.teams.values():
		for car: Dictionary in t.cars:
			if not places.has(car.driver_id):
				others.append(car)
	for place in range(1, 21):
		var driver_id: Variant = places.find_key(place)
		var car: Dictionary = others.pop_back() if driver_id == null else mine.cars.filter(func(c: Dictionary) -> bool: return c.driver_id == driver_id)[0]
		var out := crash and place == 20
		var team_id: String = mine.id if driver_id != null else world.driver(car.driver_id).team_id
		rows.append({"position": place, "car_id": car.car_id, "team_id": team_id, "driver_id": car.driver_id, "grid": place,
			"status": "retired" if out else "finished", "dnf": out, "dnf_cause": "crash" if out else "", "orders_against": 0})
	return {"classification": rows, "wet": false}
