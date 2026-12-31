extends UiScreen
## Where the money goes, where the season is heading, and the loan.


func build() -> void:
	header("Money", true, balance(data.money))
	var p := page()
	var f: Dictionary = data.forecast
	var c := Ui.col([Ui.text("Likely %s at season's end" % Look.money(f.expected), "head")], 16)
	if f.low != f.high:
		c.add_child(Ui.text("From %s if you meet no sponsor goals to %s if you meet them all." % [Look.money(f.low), Look.money(f.high)], "body", Look.MUTED))
	c.add_child(Ui.text(data.forecast_note, "small", Look.MUTED))
	p.add_child(c)
	if data.warning != "":
		p.add_child(Ui.panel(Ui.text(data.warning, "body", Look.LIMIT)))
	p.add_child(_list("Each month", data.monthly, Look.money(data.monthly_total)))
	p.add_child(Ui.text("%s Race prizes and sponsors' goals are paid straight after a race." % data.month_note, "small", Look.MUTED))
	if not data.season.is_empty():
		p.add_child(_list("This season so far", data.season, Look.money(data.season_total)))
	p.add_child(Ui.rule())
	var l: Dictionary = data.loan
	p.add_child(Ui.text("Loan", "head"))
	if l.owed > 0:
		p.add_child(Ui.fact("Still to repay", Look.money(l.owed)))
		p.add_child(Ui.text("%s is taken each week. You can borrow again once it is paid off." % Look.money(l.weekly), "body", Look.MUTED))
		return
	p.add_child(Ui.text("Borrow %s now and repay %s, at %s a week." % [Look.money(l.amount), Look.money(l.repay), Look.money(l.weekly)], "body"))
	p.add_child(Tap.words("See what a loan does").then(_ask))


func _ask() -> void:
	var l: Dictionary = data.loan
	var s := [null]
	s[0] = open_sheet(Ui.col([
		Ui.text("Borrow %s?" % Look.money(l.amount), "head"),
		Ui.text("It costs %s in interest. Repayments of %s a week start next week." % [Look.money(l.repay - l.amount), Look.money(l.weekly)], "body", Look.MUTED),
		money_effect(l.effect),
		Tap.words("Take the loan", "main").then(func() -> void:
			s[0].close()
			act("take_loan")),
		Tap.words("Not now", "bare").then(func() -> void: s[0].close()),
	], 32))


func _list(title: String, rows: Array, total: String) -> Control:
	var c := Ui.col([Ui.row([Ui.text(title, "head"), Ui.text(total, "num", Look.CREAM, false)])], 12)
	for r: Dictionary in rows:
		c.add_child(Ui.fact(r.label, ("+" if r.amount > 0 else "") + Look.money(r.amount)))
	return c
