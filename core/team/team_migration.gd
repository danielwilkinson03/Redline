class_name TeamMigration
extends RefCounted
## Brings teams saved by older versions up to date, one version at a time. The numbers here are what
## the old versions used, so they stay as they are when TeamBalance changes.

const OLD_TIER_MONEY: Array[float] = [0.0, 1.0, 2.5, 6.5]
const OLD_PROJECT_COST := 0.13
const OLD_BOLD_COST := 1.25
const OLD_BUILDINGS := {"workshop": "factory", "test_lab": "wind_tunnel"}


static func migrate(saved: Dictionary, from_version: int) -> Dictionary:
	if from_version < 2:
		if not _add_rival_notes(saved):
			return saved  # damaged: validate() says so
	if from_version < 3:
		if not _to_departments(saved):
			return saved
	return saved


static func _add_rival_notes(saved: Dictionary) -> bool:
	saved.merge(RivalRules.new_state_fields())
	for part: String in ["teams", "drivers"]:
		if not saved.get(part) is Dictionary:
			return false
	for t: Variant in saved.teams.values():
		if t is Dictionary:
			t.merge(RivalRules.new_team_fields())
	for d: Variant in saved.drivers.values():
		if d is Dictionary and d.has_all(["id", "age", "honesty"]):
			d.radio = RivalRules.past_record(d)
	saved.version = 2
	return true


## Version 3: car parts, the workshop and the designer became three departments sharing a budget;
## regular money is settled monthly; reputation became popularity; sponsors set a goal for each race.
static func _to_departments(saved: Dictionary) -> bool:
	for part: String in ["teams", "drivers", "staff", "series", "names", "rng"]:
		if not saved.get(part) is Dictionary:
			return false
	if not saved.has_all(["next_id", "week", "season_weeks", "player_team_id", "sponsor_book"]):
		return false
	for t: Variant in saved.teams.values():
		if not t is Dictionary or not t.has_all(["designs", "projects", "base", "building", "cars", "sponsors", "sponsor_offers",
				"tier", "money", "ledger", "reputation"]):
			return false
	saved.merge({"posts": [], "shortlists": {}})
	saved.merge(Dilemmas.new_state_fields())
	saved.dilemma_week = int(saved.week) + 2
	for t: Dictionary in saved.teams.values():
		_team(t, int(saved.series.get(t.series_id, {}).get("races", 8)))
	for s: Variant in saved.staff.values():
		if s is Dictionary and s.get("role", "") == "designer":
			to_department(s)
	saved.version = 3
	_fill_jobs(saved)
	return true


static func _team(t: Dictionary, races: int) -> void:
	var tier := int(t.tier)
	# Both drivers get the best of every part the team owned.
	t.car = {}
	for design: Dictionary in t.designs.values():
		t.car[design.area] = maxf(t.car.get(design.area, 0.0), float(design.rating))
	# Parts still being built can't be finished, so what they cost comes back.
	for project: Dictionary in t.projects:
		var cost := int(round(OLD_PROJECT_COST * 1000.0 * OLD_TIER_MONEY[tier])) * 1000
		if project.bold:
			cost = int(round(cost * OLD_BOLD_COST / 1000.0)) * 1000
		t.money = int(t.money) + cost
		t.ledger.development = int(t.ledger.get("development", 0)) + cost
	for key: String in ["designs", "projects", "testing"]:
		t.erase(key)
	for car: Dictionary in t.cars:
		car.erase("fitted")
	t.base = {
		"wind_tunnel": int(t.base.test_lab), "design_studio": int(t.base.workshop), "factory": int(t.base.workshop),
		"simulator": int(t.base.simulator), "academy": int(t.base.academy),
	}
	if not t.building.is_empty():
		t.building.facility = OLD_BUILDINGS.get(t.building.facility, t.building.facility)
	t.popularity = float(t.reputation)
	t.erase("reputation")
	t.merge(DepartmentRules.new_team_fields(tier))
	t.merge(MoneyRules.new_team_fields())
	for deal: Dictionary in t.sponsors.values():
		if not deal.is_empty():
			_deal(deal, races)


## The fee for each race becomes the same money by the month. A target for each race becomes the goal
## for the next one, and a target for the season is still paid when it ends.
static func _deal(deal: Dictionary, races: int) -> void:
	deal.monthly = int(round(float(deal.per_race) * races / TeamBalance.MONTHS / 1000.0)) * 1000
	deal.erase("per_race")
	deal.goal = {}
	var target: Dictionary = deal.target
	if target.get("kind", "") == "season_position":
		return
	deal.erase("target")
	if not target.is_empty():
		deal.goal = target.merged({"difficulty": "fair", "pay": int(deal.bonus)})


## A designer now runs the department that suits their specialty. Data files still list designers.
static func to_department(s: Dictionary) -> void:
	s.role = {"power": "design", "grip": "aero"}.get(s.get("trait", ""), "manufacturing")
	s.trait = ""
	# The same person always comes out the same.
	StaffRules.give_scores(s, float(str(s.id).hash() % 17) - 8.0)


## Every team had one designer for what are now three jobs, so new people join in the others.
static func _fill_jobs(saved: Dictionary) -> void:
	var w := TeamWorld.new(("departments|" + str(saved.rng.get("state", ""))).hash())
	saved.next_id = int(saved.next_id)
	w.state = saved
	for t: Dictionary in saved.teams.values():
		t.tier = int(t.tier)
		WorldSetup.fill_departments(w, t)
		# Nobody has agreed to the open offers yet, so new ones on today's terms take their place.
		var open := {}
		for offer: Dictionary in t.sponsor_offers:
			open[offer.slot] = true
		t.sponsor_offers = []
		for slot: String in open:
			SponsorRules.add_offers(w, t, slot)
	StaffRules.refill_market(w)
	StaffRules.new_shortlists(w)
