extends TeamPage
## Where the money goes, where the season is heading, and the loan.


func build() -> void:
	header("Money", true, balance(data.money))
	var p := wide_page()
	var f: Dictionary = data.forecast
	p.add_child(strip("Likely %s at season's end" % Look.money(f.expected)))
	var c := Ui.col([], 16)
	if f.low != f.high:
		c.add_child(Ui.fact("If you meet no sponsors' goals", Look.money(f.low)))
		c.add_child(Ui.fact("If you meet them all", Look.money(f.high)))
	c.add_child(Ui.text(data.forecast_note, "small", Look.MUTED))
	if data.warning != "":
		c.add_child(Ui.text(data.warning, "body", Look.LIMIT))
	p.add_child(loose(c))
	p.add_child(strip("Each month"))
	p.add_child(_table(data.monthly, "Profit" if data.monthly_total >= 0 else "Loss", data.monthly_total))
	p.add_child(loose(Ui.text("%s Race prizes and sponsors' rewards are paid straight after a race." % data.month_note, "small", Look.MUTED)))
	if not data.season.is_empty():
		p.add_child(strip("This season so far"))
		p.add_child(_table(data.season, "Total", data.season_total))
	var l: Dictionary = data.loan
	p.add_child(strip("Loan"))
	if l.owed > 0:
		p.add_child(card(emblem("money"), {"name": "The bank", "title": "Being repaid", "rows": [Ui.text("You can borrow again once it is paid off.", "body")],
			"facts": [["Still to repay", Look.money(l.owed)], ["Taken each week", Look.money(l.weekly)]]}))
		return
	if l.get("refusal", "") != "":
		p.add_child(card(emblem("money"), {"name": "The bank", "title": "No loans for now", "rows": [Ui.text(l.refusal, "body")]}))
		return
	p.add_child(card(emblem("money"), {"name": "The bank", "title": "Money now, repaid each week",
		"rows": [Ui.fact("Borrow", Look.money(l.amount)), Ui.fact("Repay in all", Look.money(l.repay))],
		"facts": [["Taken each week", Look.money(l.weekly)]], "buttons": [button("Borrow", Look.money(l.amount), _ask)]}))


func _ask() -> void:
	var l: Dictionary = data.loan
	ask("Borrow %s?" % Look.money(l.amount),
		"It costs %s in interest. Repayments of %s a week start next week." % [Look.money(l.repay - l.amount), Look.money(l.weekly)],
		[money_effect(l.effect)], "Take the loan", func() -> void: act("take_loan"))


func _table(rows: Array, total: String, sum: float) -> Control:
	var c := Ui.col([], 4)
	for r: Dictionary in rows:
		c.add_child(_line(r.label, r.amount, Look.DEEP))
	c.add_child(_line(total, sum, Look.RAISED))
	return c


func _line(label: String, amount: float, fill: Color) -> Control:
	var p := Ui.panel(Ui.fact(label, ("+" if amount > 0 else "") + Look.money(amount), Look.LIMIT if amount < 0 else Look.GAIN))
	p.add_theme_stylebox_override("panel", Look.box(fill, 0, Look.MARGIN, 14))
	return p
