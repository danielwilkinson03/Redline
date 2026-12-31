extends TeamPage
## Your two drivers, the people you could sign, and contract talks. The young drivers' page builds on it.

const SKILLS := [["speed", "Speed"], ["tire_care", "Tire care"], ["racecraft", "Racecraft"], ["wet", "Wet skill"], ["nerve", "Nerve"]]
const LIST_SIZE := 10

## "team" or "market".
var _view := "team"
## The driver being looked at, or "" for both.
var _who := ""
var _start := "now"
var _shown := LIST_SIZE


## Talks are another page, so they start at the top, and so does the page they end on.
func show_data(new_data: Dictionary) -> void:
	if (data.get("talks") == null) != (new_data.get("talks") == null) and is_instance_valid(_scroll):
		_scroll.scroll_vertical = 0
	super(new_data)


func build() -> void:
	if data.get("talks") != null:
		_show_talks(data.talks)
	elif _view == "market":
		_show_market()
	elif _find(data.drivers, _who).is_empty():
		_show_team()
	else:
		_show_driver(_find(data.drivers, _who))


# --- Your drivers ---

func _show_team() -> void:
	_who = ""
	header("Drivers", true, balance(data.money))
	var p := wide_page()
	p.add_child(strip("Your drivers"))
	for d: Dictionary in data.drivers:
		p.add_child(_driver_card(d, {
			"under": "Car %d, age %d" % [d.car, d.age],
			"facts": [["Wage", "%s a season" % Look.money(d.pay)], ["Contract", d.contract]],
			"buttons": [_training_button(d, "plain"), button("Details", d.name, func() -> void:
				_who = d.id
				turn())]}))
	if data.drivers.is_empty():
		p.add_child(loose(Ui.text("You have no drivers.", "body", Look.MUTED)))
	footer([Tap.words("Recruit a driver", "main").then(_to.bind("market"))])


func _to(view: String) -> void:
	_view = view
	_who = ""
	_shown = LIST_SIZE
	turn()


func _show_driver(d: Dictionary) -> void:
	header(d.name, true, balance(data.money))
	var p := wide_page()
	p.add_child(_driver_card(d, {"under": "Car %d, age %d" % [d.car, d.age], "buttons": [_training_button(d)]}))
	p.add_child(strip("How they get on with you"))
	p.add_child(loose(Ui.col([
		Ui.fact("Trust in you", d.trust_word),
		Gauge.make(d.trust / 100.0, -1, 0.25, true),
		Ui.text(d.trust_note, "small", Look.MUTED),
		Ui.space(12),
		Ui.fact("On the radio", d.radio_note),
		Ui.text("How often they judge their tires right. Listening builds trust, and ignoring them when they are right costs it.", "small", Look.MUTED),
	], 12)))
	p.add_child(strip("Contract"))
	var deal := Ui.col([Ui.fact("Wage", "%s a season" % Look.money(d.pay)), Ui.fact("Contract", d.contract)], 16)
	if d.release != null:
		deal.add_child(Tap.words("End the contract early", "limit").then(_ask_release.bind(d)))
	p.add_child(loose(deal))
	if d.no_talks != "":
		footer([Tap.words("Offer a new contract", "plain", "", d.no_talks).set_enabled(false)])
	else:
		footer([Tap.words("Offer a new contract", "main", "", d.contract_hint).then(func() -> void:
			act("open_talks", {"driver_id": d.id, "start": "next"}))])


func _training_button(d: Dictionary, kind := "main") -> Tap:
	return button("Change training", "for %s" % d.name, _open_training.bind(d), kind)


func _training(d: Dictionary) -> String:
	for s: Array in SKILLS:
		if s[0] == d.focus:
			return s[1]
	return "Everything evenly"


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
	ask(d.release.title, d.release.text, [money_effect(d.release.effect)],
		"Pay %s and end it" % Look.money(d.release.cost) if d.release.cost > 0 else "End it",
		func() -> void: act("release_driver", {"driver_id": d.id}), "", "limit")


# --- Recruiting ---

func _show_market() -> void:
	header("Recruit a driver", true, balance(data.money))
	var when := Choice.make([{"id": "now", "title": "Race now"}, {"id": "next", "title": "Next season"}], _start)
	when.picked.connect(func(id: String) -> void:
		_start = id
		_shown = LIST_SIZE
		turn())
	fixed(when)
	var p := wide_page()
	var list: Array = data.market.filter(func(d: Dictionary) -> bool: return d.start == _start)
	p.add_child(strip("Available drivers", "Compared with %s" % list[0].versus if not list.is_empty() and list[0].versus != "" else ""))
	if data.market_notes[_start] != "" or list.is_empty():
		p.add_child(loose(Ui.text(data.market_notes[_start] if data.market_notes[_start] != "" else "Nobody is available.", "body", Look.MUTED)))
	for d: Dictionary in list.slice(0, _shown):
		var facts := [["On the radio", d.radio_note], ["Asks", "%s a season" % Look.money(d.pay)]]
		if d.fee > 0:
			facts.append(["To their team", Look.money(d.fee)])
		p.add_child(_driver_card(d, {"under": "Age %d" % d.age, "facts": facts, "buttons": [button("Open talks", "with %s" % d.name, func() -> void:
			act("open_talks", {"driver_id": d.id, "start": d.start}))]}))
	if list.size() > _shown:
		p.add_child(loose(Tap.words("Show more", "plain", "", "%d more drivers" % (list.size() - _shown)).then(func() -> void:
			_shown += LIST_SIZE
			refresh())))


# --- Contract talks ---

func _show_talks(t: Dictionary) -> void:
	header("Contract talks", true, balance(data.money))
	var p := wide_page()
	p.add_child(_driver_card(t.driver, {"under": "Age %d" % t.driver.age}))
	if t.message != "":
		p.add_child(strip(t.message))
	var terms := Ui.col([], 40)
	if t.starts.size() > 1:
		terms.add_child(_ask("Starting", t.starts, t.start, "start"))
	if t.start == "now" and t.seats.size() > 0:
		terms.add_child(_ask("Takes the seat of", t.seats, t.replaces, "replaces"))
	terms.add_child(_ask("For", [{"id": "1", "title": "1 season"}, {"id": "2", "title": "2 seasons"}, {"id": "3", "title": "3 seasons"}], str(int(t.seasons)), "seasons"))
	if t.old_deal != "":
		terms.add_child(Ui.text(t.old_deal, "small", Look.MUTED))
	terms.add_child(_ask("Promise number one status?", [{"id": "no", "title": "No"}, {"id": "yes", "title": "Yes"}], "yes" if t.lead else "no", "lead"))
	terms.add_child(Ui.text(t.lead_note, "small", Look.MUTED))
	if not t.offers.is_empty() and not t.changes.is_empty():
		p.add_child(strip("What changes"))
		p.add_child(loose(Ui.col(shifts(t.changes), 12)))
	p.add_child(strip("Your offer"))
	p.add_child(loose(terms))
	if t.offers.is_empty():
		footer([Ui.text(t.refusal, "body", Look.LIMIT), Tap.words("Leave the talks", "main").then(func() -> void: act("end_talks"))])
		return
	terms.add_child(_ask("Wage for a season", t.offers, t.share, "share", true))
	terms.add_child(Ui.text(t.tries_note, "small", Look.MUTED))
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
	if data.get("talks") != null:
		act("end_talks")
	elif _who != "" or _view != "team":
		_to("team")
	else:
		return false
	return true


# --- Shared ---

## A driver with all their skills. The paler part of Overall is how good they might become.
func _driver_card(d: Dictionary, extra: Dictionary) -> Control:
	var scores: Array = [score("Overall", d.overall, 0.0, d.best_high)]
	for s: Array in SKILLS:
		scores.append(score(s[1], d[s[0]], d.get("change", {}).get(s[0], 0)))
	var rows := [pairs(scores), Ui.text(d.best_note, "small", Look.MUTED)]
	if d.get("line", "") != "":
		rows.append(Ui.text(d.line, "small"))
	if d.has("focus") and d.get("joined", true):
		rows.append(Ui.fact("Training", _training(d)))
	return card(face_of(d.id), {"name": d.name, "icon": "drivers", "title": d.summary, "rows": rows}.merged(extra))


func _find(list: Array, id: String) -> Dictionary:
	for d: Dictionary in list:
		if d.id == id:
			return d
	return {}
