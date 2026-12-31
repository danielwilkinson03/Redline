extends UiScreen
## After a race, one page at a time: the finishing order, the drivers' table, the teams' table, and
## what it all paid. The debrief is there from the first page for anyone who wants to know why.

const TITLES := {"drivers": "Drivers' championship", "teams": "Teams' championship", "earned": "What it paid"}

var _page := 0


func build() -> void:
	var id: String = data.pages[_page]
	header(TITLES.get(id, data.title))
	fixed(SeasonPage.subtitle(data.subtitle if id in ["race", "earned"] else data.table_subtitle))
	var under := []
	match id:
		"race":
			_race(page(28))
			under.append(Tap.words("See what decided it").then(func() -> void: go("debrief")))
		"earned":
			_earned(page(28), data.earned)
		_:
			var p := page(28)
			p.add_child(SeriesCrest.make(data.series, 230))
			var rows: Array = data[id].map(func(r: Dictionary) -> Dictionary: return r.merged({"cells": ["%d" % r.points]}))
			p.add_child(SeasonTable.make("Driver" if id == "drivers" else "Team", [{"title": "Points", "wide": 200}], rows))
	var last: bool = _page == data.pages.size() - 1
	under.append(Tap.words(data.done if last else "Continue", "main").then(_next))
	footer(under)


func _next() -> void:
	if _page < data.pages.size() - 1:
		_page += 1
		_scroll.scroll_vertical = 0
		refresh()
	else:
		_done()


func _done() -> void:
	act("results_done")
	go("home")


func handle_back() -> bool:
	if super():
		return true
	if _page > 0:
		_page -= 1
		_scroll.scroll_vertical = 0
		refresh()
	else:
		_done()
	return true


func _race(p: VBoxContainer) -> void:
	p.add_child(SeasonPage.podium(data.podium))
	var columns := [{"title": "Gap", "wide": 260}]
	if data.scored:
		columns.append({"title": "Points", "wide": 150})
	p.add_child(SeasonTable.make("Driver", columns, data.order.map(func(r: Dictionary) -> Dictionary:
		var gone: bool = r.place == 0
		return {"pos": "Out" if gone else r.place, "name": r.name, "color": r.color, "mine": r.mine, "moved": r.moved, "out": gone,
			"cells": [r.gap, "%d" % r.points if r.points > 0 else "-"].slice(0, columns.size())})))
	for note: Dictionary in data.notes:
		p.add_child(Ui.fact(note.title, note.value))


func _earned(p: VBoxContainer, e: Dictionary) -> void:
	if not e.goals.is_empty():
		p.add_child(SeasonPage.band("Sponsors' goals"))
	for goal: Dictionary in e.goals:
		var pay := Ui.text(Look.money(goal.pay) if goal.met else "Missed", "head", Look.GAIN if goal.met else Look.LIMIT, false)
		pay.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		p.add_child(Ui.panel(Ui.row([Avatar.make("sponsor", goal.sponsor, Look.accent, 130),
			Ui.col([Ui.text(goal.sponsor, "strong"), Ui.text(goal.text, "body", Look.MUTED)], 2), pay], 28), Look.PANEL, 32, 24))
	p.add_child(SeasonPage.band("Money"))
	var sums := Ui.col([], 18)
	for line: Dictionary in e.lines:
		sums.add_child(Ui.fact(line.title, _signed(line.amount) if line.amount != 0 else "None", Look.LIMIT if line.amount < 0 else Look.CREAM))
	sums.add_child(Ui.rule())
	sums.add_child(Ui.fact("From this race", _signed(e.total), Look.LIMIT if e.total < 0 else Look.GAIN))
	sums.add_child(Ui.fact("Bank balance", Look.money(e.money), Look.LIMIT if e.money < 0 else Look.CREAM))
	p.add_child(Ui.panel(sums))
	if e.popularity.size() == 2:
		p.add_child(SeasonPage.band("Popularity"))
		var change: int = int(e.popularity[1]) - int(e.popularity[0])
		p.add_child(Ui.panel(Ui.col([
			Ui.shift("How much people like the team", "%d%%" % e.popularity[0], "%d%%" % e.popularity[1], change),
			Gauge.make(e.popularity[1] / 100.0)], 12)))


func _signed(amount: float) -> String:
	return ("+" if amount > 0 else "") + Look.money(amount)
