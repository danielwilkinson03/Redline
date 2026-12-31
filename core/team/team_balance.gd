class_name TeamBalance
extends RefCounted
## Every tuning number for running a team, in one place.
## All are game-design choices, not real-world figures. Money is in whole credits.

const AREAS: Array[String] = ["power", "grip", "cooling", "reliability"]
const SKILLS: Array[String] = ["speed", "tire_care", "racecraft", "wet", "nerve"]
const AREA_WEIGHT := {"power": 0.34, "grip": 0.34, "cooling": 0.14, "reliability": 0.18}
## The three departments improve the car. Each has its own areas, its own building and an engineer in charge,
## whose job (a staff `role`) has the department's id.
const DEPARTMENTS: Array[String] = ["aero", "design", "manufacturing"]
const DEPARTMENT_AREAS := {"aero": ["grip"], "design": ["power"], "manufacturing": ["cooling", "reliability"]}
const DEPARTMENT_BUILDING := {"aero": "wind_tunnel", "design": "design_studio", "manufacturing": "factory"}
const STAFF_ROLES: Array[String] = ["aero", "design", "manufacturing", "race_engineer", "crew_chief"]
const STAFF_TRAITS := {
	"race_engineer": ["rain_reader", "tire_reader", "calm_voice"],
	"crew_chief": ["fast_hands", "steady_hands", "teacher"],
}
const FACILITIES: Array[String] = ["wind_tunnel", "design_studio", "factory", "simulator", "academy"]
const SPONSOR_SLOTS: Array[String] = ["main", "side_a", "side_b"]

# Indexed by tier, 1 (Foundry Cup) to 3 (World Title). Index 0 is unused.
const TIER_MONEY: Array[float] = [0.0, 1.0, 2.5, 6.5]
const DRIVER_MEAN: Array[float] = [0.0, 38.0, 54.0, 74.0]
const STAFF_MEAN: Array[float] = [0.0, 36.0, 54.0, 74.0]
const CAR_FLOOR: Array[float] = [0.0, 22.0, 40.0, 60.0]
const CAR_CEILING: Array[float] = [0.0, 56.0, 76.0, 98.0]
const START_FACILITY: Array[int] = [0, 0, 2, 3]

const UNIT := 1_000_000.0
const DEFAULT_SEASON_WEEKS := 26
const DEFAULT_RACES: Array[int] = [0, 8, 10, 12]
## Wages, bills, the departments' budget and sponsors' regular money build up weekly and are settled this often.
const MONTHS := 6

# Average per team per season, multiplied by TIER_MONEY.
const SPONSOR_POT := 1.65
const RACE_PURSE := 0.5
const FINAL_PRIZE := 0.8
const RUNNING_COST := 0.35
const START_MONEY := 0.9
## Share of the money they could put into the car that computer teams do, by series. Small teams play safe.
## They never stop altogether: AI_LEAST is the least they spend, against a usual month.
const AI_LEAST := 0.15
const AI_DRIVE := [0.0, 0.2, 0.35, 0.75]
## Going broke: the least money the player's next team has, and the popularity it loses by hiring them.
const NEW_JOB_MONEY := 0.2
const NEW_JOB_DOUBT := 12.0
const RESERVE := 0.15
const PARACHUTE := 0.35
const RELEGATION_PAY_CUT := 0.45
## A promoted team gets a grant and standard parts at least this far up the new series' range.
const PROMOTION_GRANT := 0.6
const PROMOTION_PARTS := 0.6
## A car built for a higher series is cut back to at most this far up the lower one's range. Without
## this, the two teams coming down win both promotion places back every year and nobody else moves.
const RELEGATION_PARTS := 0.42
## Drivers this far above the lower series' usual level leave a team that is relegated.
const RELEGATION_LEAVE := 6.0

const CRASH_REPAIR := 0.02
const BREAKDOWN_REPAIR := 0.012

# Special events, by id (core/career/special_events.gd). Two come up each season.
# Aim, over a season: about +0.03 for an average computer-driven team that enters both, about
# +0.15 for a strong one, and no worse than about -0.10 for one that does badly. tools/race/events.gd measures it.
const EVENT_FEES := {"long_haul": 0.035, "back_to_front": 0.035, "storm_run": 0.035, "level_field": 0.045, "all_or_nothing": 0.04}
## What each car earns for 1st, 2nd and so on.
const EVENT_PRIZES := {
	"long_haul": [0.155, 0.12, 0.095, 0.08, 0.065, 0.055, 0.045, 0.035, 0.03, 0.025],
	"back_to_front": [0.14, 0.105, 0.085, 0.07, 0.06, 0.05, 0.04, 0.035, 0.03, 0.025],
	"storm_run": [0.145, 0.115, 0.095, 0.08, 0.065, 0.055, 0.045, 0.035, 0.03, 0.025],
	"level_field": [0.165, 0.13, 0.11, 0.09, 0.075, 0.06, 0.05, 0.04, 0.03, 0.025],
	"all_or_nothing": [0.29, 0.17, 0.1],
}
## How far a driver who finishes moves toward their best. A normal race is 0.006.
const EVENT_LEARNING := {"back_to_front": {"racecraft": 0.04}, "storm_run": {"wet": 0.05}, "level_field": {"nerve": 0.03}}
## Reliability gained for each car that finishes, before allowing for how much is left to find.
const EVENT_PROVING := {"long_haul": 0.8}

# Debt: past the limit for this many weeks in a row, the team is finished.
const DEBT_LIMIT := 0.25
const DEBT_WEEKS := 6
const LOAN_SIZE := 0.5
const LOAN_INTEREST := 0.15

## What a usual team spends on its departments in a season.
const DEVELOPMENT := 0.9
## The most a budget can be, against the usual one, and what a team that never sets one spends.
const BUDGET_MOST := 2.5
const BUDGET_START := 0.4
## Share of a series' whole car range a department covers in a season with usual money, people and
## buildings, when its part of the car is at the bottom of that range. It slows down nearer the top.
const DEVELOPMENT_PACE := 0.33
## How much each point of an engineer's scores, and each building level, adds.
const TECHNICAL_GAIN := 0.03
const LEADERSHIP_ROOM := 0.012
const BUILDING_GAIN := 0.08
const BUILDING_ROOM := 0.06
const SEASON_CATCH_UP := 0.30

const FACILITY_MAX := 5
const FACILITY_COST := 0.35
const FACILITY_COST_GROWTH := 1.9
const FACILITY_WEEKS := 5
const FACILITY_UPKEEP := 0.03
const ACADEMY_SLOTS: Array[int] = [0, 1, 1, 2, 2, 3]
const ACADEMY_MAX_AGE := 21
const PROSPECT_WEEKS := 8

const DRIVER_PAY := 0.3
## Department engineers cost half as much as the race engineer and crew chief: there are three of them.
const STAFF_PAY := {"aero": 0.06, "design": 0.06, "manufacturing": 0.06, "race_engineer": 0.12, "crew_chief": 0.12}
const SHORTLIST := 3
const MIN_SALARY := 40_000
const ACADEMY_PAY := 30_000
const MARKET_OPENS := 0.5
const SEVERANCE := 0.5
const TALKS_PATIENCE := 3
const TALKS_COOLDOWN := 5
const RETIRE_AGE := 36


static func money(share: float, tier: int) -> int:
	return int(round(share * UNIT * TIER_MONEY[tier] / 1000.0)) * 1000


static func round_money(amount: float) -> int:
	return int(round(amount / 1000.0)) * 1000


## Share of a pot for finishing `position` of `count`: first gets `top`, last gets 2 - top.
static func position_share(position: int, count: int, top: float) -> float:
	if count <= 1:
		return 1.0
	return lerpf(top, 2.0 - top, float(position - 1) / float(count - 1))
