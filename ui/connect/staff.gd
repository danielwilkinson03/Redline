extends TeamConnector
## Staff: who has each job, who could have it, and what a change would do.

const TITLES := {"race_engineer": "Race engineer", "designer": "Designer", "crew_chief": "Crew chief"}
const EFFECTS := {
	"race_engineer": "Forecasts tire life and rain. The better they are, the narrower the range you see.",
	"designer": "Designs new parts. A better designer finds more speed, sooner.",
	"crew_chief": "Runs your pit stops. A better chief means quicker stops and fewer mistakes, and trains the crew over the years.",
}
const TRAITS := {
	"rain_reader": "Reads rain well.", "tire_reader": "Reads tires well.", "calm_voice": "Keeps drivers calm.",
	"power": "Best at engines.", "grip": "Best at grip.", "cooling": "Best at cooling.", "reliability": "Best at parts that last.",
	"fast_hands": "Quicker stops.", "steady_hands": "Fewer mistakes in stops.", "teacher": "Trains the crew faster.",
}
const LIST_SIZE := 6


func get_data() -> Dictionary:
	return {"money": team().money, "staff": TeamBalance.STAFF_ROLES.map(_job)}


func on_action(name: String, payload: Dictionary) -> bool:
	if name not in ["hire_staff", "renew_staff"]:
		return false
	if race_running():
		return true
	if name == "hire_staff":
		done(world().hire_staff(team_id(), payload.person_id, payload.seasons))
	else:
		done(world().renew_staff(team_id(), payload.person_id, payload.seasons))
	return true


func _job(role: String) -> Dictionary:
	var w := world()
	var t := team()
	var holder := w.staff_in(t.id, role)
	var payoff := 0 if holder.is_empty() else StaffRules.severance(w, holder)
	var out_of_reach := 0
	var free := []
	for s: Dictionary in w.state.staff.values():
		if s.team_id == "" and s.role == role:
			var wants := StaffRules.ask(w, t, s)
			if wants.ok:
				free.append(_person(s, holder, wants.salary, payoff))
			else:
				out_of_reach += 1
	free.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.skill > b.skill if a.skill != b.skill else a.id < b.id)
	free = free.slice(0, LIST_SIZE)
	if not holder.is_empty():
		free.push_front(_person(holder, holder, StaffRules.ask(w, t, holder).salary, 0))
	return {
		"id": role, "role": TITLES[role], "effect": EFFECTS[role], "empty": holder.is_empty(), "out_of_reach": out_of_reach,
		"name": holder.get("name", "Nobody"), "skill": holder.get("skill", StaffRules.STAND_IN_SKILL), "pay": holder.get("salary", 0),
		"contract": "" if holder.is_empty() else contract_words(holder.seasons_left), "candidates": free,
	}


func _person(s: Dictionary, holder: Dictionary, salary: int, payoff: int) -> Dictionary:
	var renewal: bool = s.id == holder.get("id", "")
	return {
		"id": s.id, "name": s.name, "skill": s.skill, "note": TRAITS.get(s.trait, ""), "pay": salary, "cost": payoff, "renewal": renewal,
		"changes": [] if renewal else _changes(s),
		"effect": effect({"cost": payoff, "season_pay": salary - int(holder.get("salary", 0))}),
	}


func _changes(s: Dictionary) -> Array:
	var w := world()
	var t := team()
	var now := w.staff_skill(t.id, s.role)
	var better := signf(roundf(s.skill) - roundf(now))
	match s.role:
		"race_engineer":
			var level := BaseRules.level(t, "simulator")
			return [["Forecast skill in a race", str(roundi(w.forecast_skill(now, level))), str(roundi(w.forecast_skill(s.skill, level))), better]]
		"crew_chief":
			return [["Pit crew in a race", str(roundi(w.crew_skill(t, now))), str(roundi(w.crew_skill(t, s.skill))), better]]
	var rows := [["Weeks to build a part", str(CarRules.project_weeks(w, t)), str(CarRules.project_weeks(w, t, s)), better]]
	for area: String in TeamBalance.AREAS:
		var before := CarRules.project_range(w, t, area, false)
		var after := CarRules.project_range(w, t, area, false, s)
		rows.append(["%s: a new part adds up to" % PART_NAMES[area], "%.1f" % before.high, "%.1f" % after.high, signf(after.high - before.high)])
	return rows
