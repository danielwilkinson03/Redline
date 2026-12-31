extends TeamConnector
## Staff: who has each job, who could have it, and what a change would do.

const TITLES := {"aero": "Aerodynamics engineer", "design": "Design engineer", "manufacturing": "Manufacturing engineer",
	"race_engineer": "Race engineer", "crew_chief": "Crew chief"}
const RECRUITS := {"aero": "Recruit an engineer", "design": "Recruit an engineer", "manufacturing": "Recruit an engineer",
	"race_engineer": "Recruit a race engineer", "crew_chief": "Recruit a crew chief"}
const ICONS := {"aero": "grip", "design": "power", "manufacturing": "wrench", "race_engineer": "radio", "crew_chief": "pit"}
const EFFECTS := {
	"aero": "Runs aerodynamics, which finds grip.",
	"design": "Runs design, which finds power.",
	"manufacturing": "Runs manufacturing, which improves cooling and reliability.",
	"race_engineer": "Forecasts tire life and rain. The better they are, the narrower the range you see.",
	"crew_chief": "Runs your pit stops. A better chief means quicker stops and fewer mistakes, and trains the crew over the years.",
}
const TRAITS := {
	"rain_reader": "Reads rain well.", "tire_reader": "Reads tires well.", "calm_voice": "Keeps drivers calm.",
	"fast_hands": "Quicker stops.", "steady_hands": "Fewer mistakes in stops.", "teacher": "Trains the crew faster.",
}
const LIST_SIZE := 6


func get_data() -> Dictionary:
	return {"money": team().money, "staff": TeamBalance.STAFF_ROLES.map(_job)}


func on_action(name: String, payload: Dictionary) -> bool:
	if name not in ["hire_staff", "renew_staff", "reject_staff"]:
		return false
	if race_running():
		return true
	if name == "hire_staff":
		done(world().hire_staff(team_id(), payload.person_id, payload.seasons))
	elif name == "reject_staff":
		done(world().reject_candidates(team_id(), payload.role))
	else:
		done(world().renew_staff(team_id(), payload.person_id, payload.seasons))
	return true


func _job(role: String) -> Dictionary:
	var w := world()
	var t := team()
	var holder := w.staff_in(t.id, role)
	var payoff := 0 if holder.is_empty() else StaffRules.severance(w, holder)
	var listed := role in TeamBalance.DEPARTMENTS
	var out_of_reach := 0
	if not listed:
		for s: Dictionary in w.state.staff.values():
			if s.team_id == "" and s.role == role and not StaffRules.ask(w, t, s).ok:
				out_of_reach += 1
	var free: Array = w.candidates(t.id, role).slice(0, LIST_SIZE).map(func(s: Dictionary) -> Dictionary:
		return _person(s, holder, StaffRules.ask(w, t, s).salary, payoff))
	var can_reject := listed and not free.is_empty()
	if not holder.is_empty():
		free.push_front(_person(holder, holder, StaffRules.ask(w, t, holder).salary, 0))
	return {
		"id": role, "role": TITLES[role], "title": RECRUITS[role], "icon": ICONS[role], "department": listed, "person_id": holder.get("id", ""), "effect": EFFECTS[role], "empty": holder.is_empty(), "out_of_reach": out_of_reach, "can_reject": can_reject,
		"list_note": "" if not listed else "New names come each month." if can_reject else "Nobody is left on this month's list. New names come next month.",
		"leadership": holder.get("leadership", -1), "technical": holder.get("technical", -1), "trait": TRAITS.get(holder.get("trait", ""), ""),
		"name": holder.get("name", "Nobody"), "skill": holder.get("skill", StaffRules.STAND_IN_SKILL), "pay": holder.get("salary", 0),
		"contract": "" if holder.is_empty() else contract_words(holder.seasons_left), "candidates": free,
	}


func _person(s: Dictionary, holder: Dictionary, salary: int, payoff: int) -> Dictionary:
	var renewal: bool = s.id == holder.get("id", "")
	return {
		"id": s.id, "name": s.name, "skill": s.skill, "leadership": s.get("leadership", -1), "technical": s.get("technical", -1), "trait": TRAITS.get(s.trait, ""), "pay": salary, "cost": payoff, "renewal": renewal,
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
	return gain_rows(s.role, s, -1)
