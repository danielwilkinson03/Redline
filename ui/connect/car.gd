extends TeamConnector
## The car: what the departments may spend each month, how they share it, and what that brings.

const TITLES := {"aero": "Aerodynamics", "design": "Design", "manufacturing": "Manufacturing"}
const ICONS := {"aero": "grip", "design": "power", "manufacturing": "wrench"}
## Percent of the budget moved by one press.
const SHARE_STEP := 5
## Presses from nothing to a usual budget.
const BUDGET_STEPS := 10

## The budget being tried out. Nothing changes until it is set.
var _monthly := -1
var _split := {}


func get_data() -> Dictionary:
	var w := world()
	var t := team()
	if _monthly < 0:
		_monthly = t.budget
		_split = _whole(t.split)
	var rivals := w.teams_in(t.series_id).filter(func(x: Dictionary) -> bool: return x.id != t.id)
	var outlook := w.budget_outlook(t.id, _monthly, _split)
	var gains := {}
	for department: String in outlook:
		gains.merge(outlook[department].gains)
	var car := {}
	for area: String in TeamBalance.AREAS:
		var theirs := 0.0
		for r: Dictionary in rivals:
			theirs += r.car[area]
		car[area] = {"value": t.car[area], "rivals": theirs / maxi(1, rivals.size()), "gain": gains[area]}
	return {
		"color": t.colors.ribbon, "money": t.money, "car": car,
		"monthly": _monthly, "can_raise": _monthly < DepartmentRules.most_budget(t.tier), "can_lower": _monthly > 0,
		"usual": DepartmentRules.usual_budget(t.tier),
		"stopped": DepartmentRules.stopped(t),
		"changed": not t.budget_set or _monthly != int(t.budget) or _split != _whole(t.split),
		"departments": TeamBalance.DEPARTMENTS.map(func(d: String) -> Dictionary: return _department(t, d, outlook[d])),
		"effect": effect({"budget": _monthly}),
	}


func on_action(name: String, payload: Dictionary) -> bool:
	if name not in ["try_budget", "try_share", "set_budget"]:
		return false
	if race_running():
		return true
	match name:
		"try_budget":
			var step := float(DepartmentRules.usual_budget(team().tier)) / BUDGET_STEPS
			_monthly = clampi(TeamBalance.round_money((roundf(_monthly / step) + payload.by) * step), 0, DepartmentRules.most_budget(team().tier))
			app.refresh()
		"try_share":
			_move_share(payload.id, payload.by)
			app.refresh()
		"set_budget":
			done(world().set_budget(team_id(), _monthly, _split))
	return true


func _department(t: Dictionary, id: String, view: Dictionary) -> Dictionary:
	var engineer := world().staff_in(t.id, id)
	var building: String = TeamBalance.DEPARTMENT_BUILDING[id]
	return {
		"id": id, "title": TITLES[id], "share": _split[id], "spend": view.spend,
		"can_raise": _split[id] < 100, "can_lower": _split[id] > 0,
		"icon": ICONS[id], "engineer_id": engineer.get("id", ""), "engineer": "Nobody runs it" if engineer.is_empty() else engineer.name,
		"note": "%s level %d" % [BUILDING_NAMES[building], BaseRules.level(t, building)],
		"areas": TeamBalance.DEPARTMENT_AREAS[id],
	}


## What one department gains comes from the others, a percent at a time from the one with the most, and goes
## back to the one with the least.
func _move_share(id: String, by: int) -> void:
	var others: Array = TeamBalance.DEPARTMENTS.filter(func(d: String) -> bool: return d != id)
	for i in SHARE_STEP:
		others.sort_custom(func(a: String, b: String) -> bool: return _split[a] > _split[b] if _split[a] != _split[b] else a < b)
		var other: String = others[0] if by > 0 else others[-1]
		if (_split[other] if by > 0 else _split[id]) <= 0:
			return
		_split[id] += by
		_split[other] -= by


## Numbers read from a save are floats.
func _whole(split: Dictionary) -> Dictionary:
	var whole := {}
	for d: String in TeamBalance.DEPARTMENTS:
		whole[d] = int(split[d])
	return whole
