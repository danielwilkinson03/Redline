class_name CarRules
extends RefCounted
## The team's car: four ratings, shared by both drivers. DepartmentRules makes them better.


## 1 at the bottom of the series' range and 0 at the top: how much there is still to find.
static func headroom(team: Dictionary, area: String) -> float:
	var ceiling := TeamBalance.CAR_CEILING[team.tier]
	return clampf((ceiling - team.car[area]) / (ceiling - TeamBalance.CAR_FLOOR[team.tier]), 0.0, 1.2)


static func overall(ratings: Dictionary) -> float:
	var total := 0.0
	for area: String in TeamBalance.AREAS:
		total += ratings[area] * TeamBalance.AREA_WEIGHT[area]
	return total


## Raise everything to at least `share` of the way up the series' range.
static func catch_up(team: Dictionary, share: float) -> void:
	var least := lerpf(TeamBalance.CAR_FLOOR[team.tier], TeamBalance.CAR_CEILING[team.tier], share)
	for area: String in TeamBalance.AREAS:
		team.car[area] = maxf(team.car[area], least)


## Lower everything to at most `share` of the way up the series' range.
static func cut_back(team: Dictionary, share: float) -> void:
	var most := lerpf(TeamBalance.CAR_FLOOR[team.tier], TeamBalance.CAR_CEILING[team.tier], share)
	for area: String in TeamBalance.AREAS:
		team.car[area] = minf(team.car[area], most)


## A new season: rivals catch up with old ideas, and rule changes hit some areas harder.
static func new_season(team: Dictionary, effects: Dictionary) -> void:
	var floor_rating := TeamBalance.CAR_FLOOR[team.tier]
	for area: String in TeamBalance.AREAS:
		var rating := lerpf(team.car[area], floor_rating, TeamBalance.SEASON_CATCH_UP) * float(effects.get(area, 1.0))
		team.car[area] = clampf(rating, floor_rating * 0.85, 100.0)
