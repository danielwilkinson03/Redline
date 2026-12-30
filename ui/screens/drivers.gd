extends UiScreen
## Your two drivers, the people you could sign, your academy, and contract talks.

const SKILLS := [["speed", "Speed"], ["tire_care", "Tire care"], ["racecraft", "Racecraft"], ["wet", "Wet skill"], ["nerve", "Nerve"]]
const LIST_SIZE := 12

## "team", "market" or "academy".
var _view := "team"
var _who := ""
var _start := "now"
var _shown := LIST_SIZE


func build() -> void:
	if data.get("talks") != null:
		_show_talks(data.talks)
		return
	header("Drivers", false, balance(data.money))
	var t := Tabs.make([{"id": "team", "title": "Yours"}, {"id": "market", "title": "Available"}, {"id": "academy", "title": "Academy"}], _view)
	t.picked.connect(func(id: String) -> void:
		_view = id
		_who = ""
		_shown = LIST_SIZE
		refresh())
	fixed(t)
	match _view:
		"market":
			_show_market()
		"academy":
			_show_academy()
		_:
			_show_team()


# --- Your drivers ---

func _show_team() -> void:
	var mine: Array = data.drivers
	if mine.is_empty():
		page().add_child(Ui.text("You have no drivers. Sign one from Available.", "body", Look.MUTED))
		return
	if _find(mine, _who).is_empty():
		_who = mine[0].id
	var d := _find(mine, _who)
	var p := page()
	var tabs: Array = mine.map(func(x: Dictionary) -> Dictionary:
		return {"car_id": x.id, "name": x.name.get_slice(" ", 1), "color": data.color, "note": "Car %d" % x.car})
	var pick := CarTabs.make(tabs, _who)
	pick.picked.connect(func(id: String) -> void:
		_who = id
		refresh())
	p.add_child(pick)
	p.add_child(_person(d))
	p.add_child(_skills(d))
	p.add_child(_promise(d))
	p.add_child(_training(d))
	p.add_child(Ui.col([
		Ui.fact("Trust in you", d.trust_word),
		Gauge.make(d.trust / 100.0, -1, 0.25, true),
		Ui.text(d.trust_note, "small", Look.MUTED),
	], 12))
	p.add_child(Ui.col([
		Ui.fact("On the radio", d.radio_note),
		Ui.text("How often they judge their tires right. Listening builds trust, and ignoring them when they are right costs it.", "small", Look.MUTED),
	], 12))
	p.add_child(Ui.rule())
	p.add_child(Ui.col([
		Ui.fact("Pay for a season", Look.money(d.pay)),
		Ui.fact("Contract", d.contract),
	], 16))
	if d.release != null:
		p.add_child(Tap.words("End the contract early", "limit").then(_ask_release.bind(d)))
	if d.no_talks != "":
		footer([Tap.words("Offer a new contract", "plain", "", d.no_talks).set_enabled(false)])
	else:
		footer([Tap.words("Offer a new contract", "main", "", d.contract_hint).then(func() -> void:
			act("open_talks", {"driver_id": d.id, "start": "next"}))])


func _training(d: Dictionary) -> Control:
	var now := "Everything evenly"
	for s: Array in SKILLS:
		if s[0] == d.focus:
			now = s[1]
	return Ui.col([Ui.fact("Training", now), Tap.words("Change training").then(_open_training.bind(d))], 16)


func _open_training(d: Dictionary) -> void:
	var s := [null]
	var options: Array = [{"id": "", "title": "Everything evenly"}]
	for skill: Array in SKILLS:
		options.append({"id": skill[0], "title": skill[1]})
	var c := Choice.make(options, d.focus, true)
	c.picked.connect(func(id: String) -> void:
		s[0].close()
		act("train_driver", {"driver_id": d.id, "skill": id}))
	s[0] = open_sheet(Ui.col([Ui.text("What should %s work on?" % d.name, "head"),
		Ui.text(data.training_note, "body", Look.MUTED), c,
		Tap.words("Close", "bare").then(func() -> void: s[0].close())]))


func _ask_release(d: Dictionary) -> void:
	var s := [null]
	s[0] = open_sheet(Ui.col([
		Ui.text(d.release.title, "head"),
		Ui.text(d.release.text, "body", Look.MUTED),
		money_effect(d.release.effect),
		Tap.words("Pay %s and end it" % Look.money(d.release.cost) if d.release.cost > 0 else "End it", "limit").then(func() -> void:
			s[0].close()
			act("release_driver", {"driver_id": d.id})),
		Tap.words("Keep %s" % d.name, "bare").then(func() -> void: s[0].close()),
	], 32))


# --- Available ---

func _show_market() -> void:
	var p := page(24)
	var when := Choice.make([{"id": "now", "title": "Race now"}, {"id": "next", "title": "Next season"}], _start)
	when.picked.connect(func(id: String) -> void:
		_start = id
		_shown = LIST_SIZE
		refresh())
	p.add_child(when)
	p.add_child(Ui.text(data.market_notes[_start], "body", Look.MUTED))
	var list: Array = data.market.filter(func(d: Dictionary) -> bool: return d.start == _start)
	for d: Dictionary in list.slice(0, _shown):
		p.add_child(_row(d, "Asks %s a season%s" % [Look.money(d.pay), ", and %s to their team" % Look.money(d.fee) if d.fee > 0 else ""]).then(_open.bind(d)))
	if list.is_empty() and data.market_notes[_start] == "":
		p.add_child(Ui.text("Nobody is available.", "body", Look.MUTED))
	if list.size() > _shown:
		p.add_child(Tap.words("Show more", "plain", "", "%d more drivers" % (list.size() - _shown)).then(func() -> void:
			_shown += LIST_SIZE
			refresh()))


func _row(d: Dictionary, line: String) -> Tap:
	return Tap.make(Ui.row([
		Portrait.make(d.id, Look.col(data.color), 148),
		Ui.col([
			Ui.row([Ui.text(d.name, "strong"), Ui.text(str(roundi(d.overall)), "num", Look.CREAM, false)]),
			Ui.text("Age %d. %s" % [d.age, d.summary], "small", Look.MUTED),
			Ui.text("On the radio: %s" % (d.radio_note.left(1).to_lower() + d.radio_note.substr(1)), "small", Look.MUTED),
			Ui.text(line, "small"),
		], 2),
		Ui.icon("next", 60, Look.MUTED),
	]), "plain", d.name)


func _open(d: Dictionary) -> void:
	var s := [null]
	var note: Control = Ui.text("Changes are compared with %s." % d.versus, "small", Look.MUTED) if d.versus != "" else null
	s[0] = open_sheet(Ui.col([_person(d), _skills(d), note, _promise(d),
		Tap.words("Open talks", "main", "", "Free, and nothing is signed yet").then(func() -> void:
			s[0].close()
			act("open_talks", {"driver_id": d.id, "start": d.start})),
		Tap.words("Not now", "bare").then(func() -> void: s[0].close()),
	], 32))


# --- Academy ---

func _show_academy() -> void:
	var a: Dictionary = data.academy
	var p := page(24)
	p.add_child(Ui.text(a.title, "head"))
	p.add_child(Ui.text(a.note, "body", Look.MUTED))
	if a.level < 1:
		p.add_child(Tap.words("Go to home base").then(func() -> void: go("base")))
		return
	for d: Dictionary in a.drivers:
		p.add_child(_row(d, d.line).then(_open_young.bind(d)))
	if not a.could_join.is_empty():
		p.add_child(Ui.text("Could join", "head"))
	for d: Dictionary in a.could_join:
		p.add_child(_row(d, d.line).then(_open_young.bind(d)))


func _open_young(d: Dictionary) -> void:
	var s := [null]
	var body := Ui.col([_person(d), _skills(d), _promise(d)], 32)
	if d.joined:
		if d.no_talks == "":
			body.add_child(Tap.words("Offer a race seat", "main").then(func() -> void:
				s[0].close()
				act("open_talks", {"driver_id": d.id, "start": d.start})))
		else:
			body.add_child(Ui.text(d.no_talks, "body", Look.MUTED))
		body.add_child(Tap.words("Change training").then(func() -> void:
			s[0].close()
			_open_training(d)))
		if d.release != null:
			body.add_child(Tap.words("Let %s go" % d.name, "limit").then(func() -> void:
				s[0].close()
				_ask_release(d)))
	else:
		body.add_child(money_effect(d.effect))
		body.add_child(Tap.words("Add to the academy" if d.blocked == "" else d.blocked, "main" if d.blocked == "" else "plain").set_enabled(d.blocked == "").then(func() -> void:
			s[0].close()
			act("join_academy", {"driver_id": d.id})))
	body.add_child(Tap.words("Close", "bare").then(func() -> void: s[0].close()))
	s[0] = open_sheet(body)


# --- Contract talks ---

func _show_talks(t: Dictionary) -> void:
	header("Talks", true, balance(data.money))
	var p := page(40)
	p.add_child(_person(t.driver))
	if t.message != "":
		p.add_child(Ui.panel(Ui.text(t.message, "body")))
	if not t.offers.is_empty() and not t.changes.is_empty():
		var changes := Ui.col([], 12)
		for line: Array in t.changes:
			changes.add_child(Ui.shift(line[0], line[1], line[2], line[3]))
		p.add_child(changes)
	if t.starts.size() > 1:
		p.add_child(_ask("Starting", t.starts, t.start, "start"))
	if t.start == "now" and t.seats.size() > 0:
		p.add_child(_ask("Takes the seat of", t.seats, t.replaces, "replaces"))
	p.add_child(_ask("For", [{"id": "1", "title": "1 season"}, {"id": "2", "title": "2 seasons"}, {"id": "3", "title": "3 seasons"}], str(int(t.seasons)), "seasons"))
	p.add_child(_ask("Promise number one status?", [{"id": "no", "title": "No"}, {"id": "yes", "title": "Yes"}], "yes" if t.lead else "no", "lead"))
	p.add_child(Ui.text(t.lead_note, "small", Look.MUTED))
	if t.offers.is_empty():
		footer([Ui.text(t.refusal, "body", Look.LIMIT), Tap.words("Leave the talks", "main").then(func() -> void: act("end_talks"))])
		return
	p.add_child(_ask("Pay for a season", t.offers, t.share, "share", true))
	p.add_child(Ui.text(t.tries_note, "small", Look.MUTED))
	var under: Array = []
	for c: Dictionary in t.costs:
		under.append(Ui.fact(c.label, Look.money(c.amount)))
	under.append(money_effect(t.effect))
	if t.refusal != "":
		under.append(Ui.text(t.refusal, "body", Look.LIMIT))
	under.append(Tap.words("Make the offer", "main" if t.refusal == "" else "plain", "", t.odds).set_enabled(t.refusal == "").then(func() -> void: act("make_offer")))
	footer(under)


func _ask(title: String, options: Array, current: String, key: String, stacked := false) -> Control:
	var c := Choice.make(options, current, stacked)
	c.picked.connect(func(id: String) -> void: act("change_offer", {"key": key, "value": id}))
	return Ui.col([Ui.text(title, "strong"), c], 16)


func handle_back() -> bool:
	if super():
		return true
	if data.get("talks") == null:
		return false
	act("end_talks")
	return true


# --- Shared ---

func _person(d: Dictionary) -> Control:
	return Ui.row([Portrait.make(d.id, Look.col(data.color), 220), Ui.col([
		Ui.text(d.name, "title"),
		Ui.text("Age %d. %s" % [d.age, d.summary], "body", Look.MUTED),
	], 8)], 40)


func _skills(d: Dictionary) -> Control:
	var c := Ui.col([], 24)
	for s: Array in SKILLS:
		c.add_child(Ui.stat(s[1], d[s[0]], d.get("change", {}).get(s[0], 0)))
	return c


## Where they are now and how good they might become.
func _promise(d: Dictionary) -> Control:
	return Ui.col([
		Ui.row([Ui.text("Overall", "body", Look.MUTED), Ui.text(str(roundi(d.overall)), "num", Look.CREAM, false)]),
		Gauge.make(d.overall / 100.0, d.best_high / 100.0),
		Ui.text(d.best_note, "small", Look.MUTED),
	], 8)


func _find(list: Array, id: String) -> Dictionary:
	for d: Dictionary in list:
		if d.id == id:
			return d
	return {}
