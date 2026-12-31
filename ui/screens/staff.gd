extends TeamPage
## Engineers: the people who run the three departments, the race forecasts and the pit stops.

## The job being filled, or "" for all of them.
var _role := ""
var _seasons := 2


func build() -> void:
	for s: Dictionary in data.staff:
		if s.id == _role:
			_show_job(s)
			return
	_role = ""
	header("Engineers", true, balance(data.money))
	var p := wide_page()
	for group: Array in [[true, "Department engineers"], [false, "Race crew"]]:
		p.add_child(strip(group[1]))
		for s: Dictionary in data.staff:
			if s.department == group[0]:
				p.add_child(_holder(s, button("Hire" if s.empty else "Change", s.role, func() -> void:
					_role = s.id
					turn())))


func _holder(s: Dictionary, tap: Tap) -> Control:
	return card(emblem("help", "", true) if s.empty else face_of(s.person_id, "staff"), {
		"name": s.name, "icon": s.icon, "title": s.role,
		"rows": _scores(s) + [Ui.text(s.effect, "small", Look.MUTED)],
		"facts": [["Wage", "None"]] if s.empty else [["Wage", "%s a season" % Look.money(s.pay)], ["Contract", s.contract]],
		"buttons": [tap] if tap != null else []})


func _scores(s: Dictionary) -> Array:
	if s.leadership >= 0:
		return [score("Leadership", s.leadership), score("Technical", s.technical)]
	return [score("Skill", s.skill), Ui.text(s.trait, "small") if s.trait != "" else null]


func _show_job(s: Dictionary) -> void:
	header(s.title, true, balance(data.money))
	var p := wide_page()
	var others: Array = s.candidates.filter(func(x: Dictionary) -> bool: return not x.renewal)
	for x: Dictionary in s.candidates:
		if x.renewal:
			p.add_child(strip("In the job now"))
			p.add_child(_holder(s, button("New contract", "for %s" % x.name, _ask_terms.bind(s, x))))
	p.add_child(strip("Available now", s.list_note))
	if others.is_empty() and s.list_note == "":
		p.add_child(loose(Ui.text("Nobody is available for this job right now.", "body")))
	for x: Dictionary in others:
		p.add_child(card(face_of(x.id, "staff"), {"name": x.name, "icon": s.icon, "title": s.role, "rows": _scores(x),
			"facts": [["Wage", "%s a season" % Look.money(x.pay)]], "buttons": [button("Hire", x.name, _ask_terms.bind(s, x))]}))
	if s.out_of_reach > 0:
		p.add_child(loose(Ui.text("%d more want to work for a stronger team." % s.out_of_reach if s.out_of_reach > 1 else "One more wants to work for a stronger team.", "small", Look.MUTED)))
	if s.can_reject:
		footer([Tap.words("Reject all", "main", "", "New names come next month").then(_ask_reject.bind(s))])


func _ask_reject(s: Dictionary) -> void:
	ask("Reject everyone on this list?", "It is free, but nobody new can be hired for this job until next month.", [],
		"Reject them all", func() -> void: decide("reject_staff", {"role": s.id}), "", "limit")


func _ask_terms(s: Dictionary, x: Dictionary) -> void:
	var terms := Choice.make([{"id": "1", "title": "1 season"}, {"id": "2", "title": "2 seasons"}, {"id": "3", "title": "3 seasons"}], str(_seasons))
	terms.picked.connect(func(id: String) -> void: _seasons = int(id))
	var rows: Array = shifts(x.changes)
	if x.cost > 0:
		rows.append(Ui.fact("Paid now to end %s's deal" % s.name, Look.money(x.cost)))
	rows.append(money_effect(x.effect))
	rows.append(Ui.col([Ui.text("Contract", "strong"), terms], 16))
	var poor: bool = x.cost > 0 and x.cost > data.money
	ask(("Keep %s?" if x.renewal else "Hire %s?") % x.name,
		"%s a season.%s" % [Look.money(x.pay), " The new wage starts now. The seasons are added after this one." if x.renewal else ""],
		rows, ("Keep %s" if x.renewal else "Hire %s") % x.name, _agree.bind(s.id, x), "Too expensive right now" if poor else "")


func _agree(role: String, x: Dictionary) -> void:
	_role = ""
	decide("renew_staff" if x.renewal else "hire_staff", {"role": role, "person_id": x.id, "seasons": _seasons})


func handle_back() -> bool:
	if super():
		return true
	if _role == "":
		return false
	_role = ""
	turn()
	return true
