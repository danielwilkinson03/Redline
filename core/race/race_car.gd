extends RefCounted
## One car in a race: what it started with, and everything about it that changes.

const Rules := preload("res://core/race/race_rules.gd")

enum Status { RACING, PIT_LANE, PIT_BOX, OUT }

## Everything that changes during a race. Only these are saved; the rest comes from the setup.
const SAVED: Array[String] = [
	"dist", "speed", "from_dist", "from_speed", "lateral", "from_lateral", "status", "done", "finish_time",
	"tire", "wear", "tire_age", "tire_m", "old_tire", "old_wear", "old_age", "fuel", "fuel_short", "pace", "base_loss",
	"delay", "delay_total", "trouble", "heat", "yield_time", "passing", "pass_time", "pass_why", "held_time", "gap_m",
	"pit_tire", "pit_quick", "pit_planned", "pit_from", "pit_m", "pit_wait", "pit_time_in", "stops", "worn_told",
	"laps_done", "lap_started", "last_lap", "best_lap", "yield_to", "yield_until", "orders_against",
	"order_counted", "dnf_cause", "position", "checkpoint", "follow_plan", "grid",
	"ask", "said", "asked_tires", "asked_stay", "radio_right", "radio_wrong", "trust_change", "gave_way", "team_ordered", "wait_lap",
]
## The fields above that saves from version 1 lack, with what they start as.
const ADDED_IN_2 := {
	"ask": {}, "said": {}, "asked_tires": -1, "asked_stay": -1, "radio_right": 0, "radio_wrong": 0,
	"trust_change": 0.0, "gave_way": false, "team_ordered": false, "wait_lap": -1,
}

# From the setup.
var index: int
var car_id: String
var team_id: String
var driver_id: String
var team_slot: int
var mate := -1
var is_player: bool
var tire_care: float
var racecraft: float
var wet: float
var nerve: float
var trust: float
var honesty: float
var cooling: float
var reliability: float
var crew: float
var engineer: float
var engineer_trait: String
var tire_doubt: float  # how unsure the engineer is about tires
var chief_trait: String
var rain_gamble: float
var early_pit: float
var aggression: float
var team_orders: float
var style: String
## What this rival has learned about the player. See RivalRules.reads().
var read: float  # 0 to 1: how sure they are
var read_stop: float  # share of a set's life the player usually uses
var read_rain: float  # -1 to 1: how the player's rain stops have turned out
var gears: int  # -1 for acceleration, 1 for top speed
var aero: int  # -1 for cornering, 1 for straights
var grid: int
var plan: Array[Dictionary] = []
var rating_loss: float
var wear_factor: float
var launch: float

# Changes during the race.
var dist: float
var speed: float
var from_dist: float
var from_speed: float
var lateral: float
var from_lateral: float
var status: int = Status.RACING
var done: bool
var finish_time: float
var tire: int
var wear: float
var tire_age: int
var tire_m: float
# The set just taken off, until the lap it was used on is logged. -1 when there is none.
var old_tire: int = -1
var old_wear: float
var old_age: int
var fuel: float
var fuel_short: bool
var pace: int = Rules.Pace.STEADY
var base_loss: float
var delay: float
var delay_total: float
var trouble: bool
var heat: float = 0.45
var yield_time: float
var passing: int = -1
var pass_time: float
var pass_why: String = ""
var held_time: float
var gap_m: float = 1.0e6
var pit_tire: int = -1
var pit_quick: bool
var pit_planned: bool
var pit_from: float
var pit_m: float
var pit_wait: float
var pit_time_in: float
var stops: int
var worn_told: bool
var laps_done: int
var lap_started: float
var last_lap: float
var best_lap: float
var yield_to: int = -1
var yield_until: float
var orders_against: int
var order_counted: bool
var dnf_cause: String = ""
var position: int
var checkpoint: int
var follow_plan: bool
var team_ordered: bool  # this car's team has asked its teammate to move over
var wait_lap: int = -1  # the lap a stop was put off on, to let the player stop first

# The radio, for the player's cars. Replace these dictionaries, never change them in place:
# a save being written may still be reading them.
var ask: Dictionary = {}  # the question waiting for an answer: {kind, other, until}
var said: Dictionary = {}  # the claim waiting to be checked: {kind, right, agreed, lap, laps}
var asked_tires: int = -1  # the set, counted in stops, each thing was last said about
var asked_stay: int = -1
var radio_right: int
var radio_wrong: int
var trust_change: float
var gave_way: bool  # the player has given way to this driver over team orders

## Current loss by cause, in percent, and seconds lost so far this lap. See Rules.Loss.
var losses: PackedFloat64Array
var lap_lost: PackedFloat64Array


func _init() -> void:
	losses.resize(Rules.LOSS_NAMES.size())
	lap_lost.resize(Rules.LOSS_NAMES.size())


func to_dict() -> Dictionary:
	var d := {}
	for field in SAVED:
		d[field] = get(field)
	d["plan"] = plan.duplicate(true)
	d["losses"] = Array(losses)
	d["lap_lost"] = Array(lap_lost)
	return d


func load_dict(d: Dictionary) -> void:
	for field in SAVED:
		# JSON turns whole numbers into decimals, so put each value back to its own type.
		set(field, type_convert(d[field], typeof(get(field))))
	plan.clear()
	for stop: Dictionary in d["plan"]:
		plan.append({"lap": int(stop["lap"]), "tire": str(stop["tire"]), "quick": bool(stop.get("quick", false))})
	losses = PackedFloat64Array(d["losses"])
	lap_lost = PackedFloat64Array(d["lap_lost"])
