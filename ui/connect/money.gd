extends TeamConnector
## The team's money: where it goes, where it is heading, and the loan.

const LABELS := {
	"driver_wages": "Drivers", "staff_wages": "Staff", "running": "Running the team", "upkeep": "Buildings", "loan": "Loan",
	"race_prizes": "Race prizes", "repairs": "Repairs", "final_prize": "Season prize", "promotion_grant": "Promotion grant",
	"relegation_support": "Relegation support", "owner_help": "Help from the owner", "development": "Building parts",
	"testing": "Test lab", "building": "Expanding the base", "sponsors": "Sponsors", "sponsor_bonuses": "Sponsor bonuses",
	"payoffs": "Ending contracts", "event_fees": "Special event fees", "event_prizes": "Special event prizes", "transfer_fees": "Driver transfers",
}


func get_data() -> Dictionary:
	var t := team()
	var f := world().money_forecast(t.id)
	var bills := MoneyRules.weekly_bills(world(), t)
	var weekly := []
	for key: String in bills:
		if bills[key] != 0:
			weekly.append({"label": LABELS[key], "amount": -bills[key]})
	var testing := 0
	if t.designs.has(t.testing):
		testing = CarRules.testing(t, t.designs[t.testing]).weekly
		weekly.append({"label": LABELS.testing, "amount": -testing})
	var season := []
	var total := 0
	for key: String in t.ledger:
		if t.ledger[key] != 0:
			season.append({"label": LABELS.get(key, key.capitalize()), "amount": t.ledger[key]})
			total += t.ledger[key]
	season.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.amount > b.amount)
	var terms := WhatIf.loan(world(), t)
	return {
		"money": t.money, "forecast": f,
		"forecast_note": "Counts wages, bills, signed sponsors and typical race prizes. %sThe prize for your final place comes on top." % (
			"" if t.sponsor_offers.is_empty() else "Sponsor spaces you haven't sold are not counted. "),
		"warning": _warning(t), "weekly": weekly, "weekly_total": f.weekly_costs + testing,
		"season": season, "season_total": total,
		"loan": {"owed": t.loan, "weekly": t.loan_weekly if t.loan > 0 else terms.weekly, "amount": terms.amount, "repay": terms.owed, "effect": terms},
	}


func on_action(name: String, _payload: Dictionary) -> bool:
	if name != "take_loan":
		return false
	if not race_running():
		done(world().take_loan(team_id()))
	return true


func _warning(t: Dictionary) -> String:
	var limit := MoneyRules.debt_limit(t)
	if t.money < -limit:
		return "You are past the debt limit of %s. The team folds in %s unless the balance recovers." % [
			Look.money(limit), count(maxi(1, TeamBalance.DEBT_WEEKS - t.debt_weeks), "week")]
	if t.money < 0:
		return "You are in debt. More than %s for %d weeks in a row and the team folds." % [Look.money(limit), TeamBalance.DEBT_WEEKS]
	return ""
