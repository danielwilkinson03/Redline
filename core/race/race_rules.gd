extends RefCounted
## The numbers and formulas that decide how fast a car is.
## Anything called a "loss" is a percentage of lap time: +1.0 means 1% slower.
## These are game balance values, not measurements of real racing.

const TIRES: Array[String] = ["sprint", "steady", "wet"]
## What players read. The ids above are in saved games, so they never change.
const TIRE_WORDS := {"sprint": "soft", "steady": "hard", "wet": "wet"}
const PACES: Array[String] = ["save", "steady", "attack"]
## The two setup choices, in the order -1, 0, 1.
const GEARS: Array[String] = ["acceleration", "neutral", "top_speed"]
const AEROS: Array[String] = ["cornering", "neutral", "straights"]
enum Tire { SPRINT, STEADY, WET }
enum Pace { SAVE, STEADY, ATTACK }

## Where a car's time goes. Order matches the arrays kept for each car.
const LOSS_NAMES: Array[String] = [
	"tires", "surface", "pace", "fuel", "traffic", "mistake", "trouble", "pit", "safety_car", "setup",
]
enum Loss { TIRES, SURFACE, PACE, FUEL, TRAFFIC, MISTAKE, TROUBLE, PIT, SAFETY_CAR, SETUP }

# Ratings: percent of lap time for each rating point away from 50.
const DRIVER_PER_POINT := 0.055
const CAR_PER_POINT := 0.085
const WET_PER_POINT := 0.06

# Tires.
const TIRE_LIFE: Array[float] = [0.33, 0.51, 0.56]  # share of the normal race distance
const TIRE_FRESH: Array[float] = [-4.3, 0.0, 0.0]
const TIRE_SLOPE := 3.7
const TIRE_CLIFF_AT := 0.6
const TIRE_CLIFF := 28.0
const TIRE_LOSS_MAX := 45.0

const SETUP_LOSS := 0.3  # for being one whole choice away from ideal; twice as far costs four times as much

const PACE_LOSS: Array[float] = [1.35, 0.0, -1.35]
const PACE_WEAR: Array[float] = [0.92, 1.0, 1.09]
const PACE_FUEL: Array[float] = [0.92, 1.0, 1.08]
const PACE_MISTAKES: Array[float] = [0.45, 1.0, 1.9]
const PACE_STRESS: Array[float] = [0.6, 1.0, 1.5]

const FUEL_WEIGHT := 1.0  # loss with a full tank
const FUEL_SHORT_LOSS := 2.4
const FUEL_SHORT_BURN := 0.8

const MISTAKE_PER_LAP := 0.016
const FAILURE_PER_LAP := 0.0032
const TROUBLE_LOSS := 1.3

## Seconds a stop usually costs on top of the time in the lane, in slower cars to get past again.
const TRAFFIC_S := 3.0


static func tire_loss(tire: int, wear: float) -> float:
	var over := maxf(0.0, wear - TIRE_CLIFF_AT)
	return TIRE_FRESH[tire] + minf(TIRE_LOSS_MAX, TIRE_SLOPE * wear + TIRE_CLIFF * over * over)


## Loss from the track being wet, and from being on the wrong tire for it.
static func surface_loss(tire: int, wetness: float, wet_grip: float = 1.0) -> float:
	var common := 7.0 * wetness / maxf(0.5, wet_grip)
	if tire == Tire.WET:
		var dry := 1.0 - wetness
		return common + 5.5 * dry * dry
	return common + 26.0 * pow(wetness, 1.5)


static func surface_wear(tire: int, wetness: float) -> float:
	if tire == Tire.WET:
		return lerpf(2.4, 0.8, clampf(wetness * 2.0, 0.0, 1.0))
	return lerpf(1.0, 0.7, wetness)


## Wear added for each metre driven at steady pace on a dry track.
static func wear_per_m(tire: int, track_wear: float, normal_race_m: float) -> float:
	return track_wear / (TIRE_LIFE[tire] * normal_race_m)


static func care_factor(tire_care: float) -> float:
	return 1.0 - (tire_care - 50.0) * 0.004


static func rating_loss(driver_speed: float, power: float, grip: float, power_share: float, grip_share: float) -> float:
	return (50.0 - driver_speed) * DRIVER_PER_POINT \
		+ (50.0 - (power * power_share + grip * grip_share)) * CAR_PER_POINT


## What suits a track: -1 is short gears or cornering wings, 1 is long gears or low drag for the
## straights. A wet track wants gentler, longer gears and more grip.
static func ideal_gears(gear_need: float, wetness: float) -> float:
	return clampf(gear_need + 0.3 * wetness, -1.0, 1.0)


static func ideal_aero(power_share: float, wetness: float) -> float:
	return clampf((power_share - 0.5) * 6.0 - 0.6 * wetness, -1.0, 1.0)


static func setup_loss(gears: int, aero: int, gear_need: float, power_share: float, wetness: float) -> float:
	var gears_off := gears - ideal_gears(gear_need, wetness)
	var aero_off := aero - ideal_aero(power_share, wetness)
	return SETUP_LOSS * (gears_off * gears_off + aero_off * aero_off)


## Which choice a name stands for: -1, 0 or 1. `names` is GEARS or AEROS. `fallback` if it is neither.
static func setup_step(names: Array[String], value: String, fallback: int) -> int:
	var i := names.find(value)
	return i - 1 if i >= 0 else fallback


## An entry's own gears and aero as Vector2i(gears, aero), or `fallback` for what it leaves out.
## Entries from before there were two choices have one number, `setup`, from -1 for corners to 1 for
## straights. That is now the aerodynamics, and the gears are left to `fallback`.
static func entry_setup(entry: Dictionary, fallback: Vector2i) -> Vector2i:
	if entry.has("setup"):
		var number := float(entry["setup"])
		fallback.y = int(signf(number)) if absf(number) >= 0.3 else 0
	return Vector2i(setup_step(GEARS, str(entry.get("gears", "")), fallback.x),
		setup_step(AEROS, str(entry.get("aero", "")), fallback.y))


## Laps of fuel put in before the start. Thirsty tracks leave less to spare.
static func fuel_load(laps: int, fuel_use: float) -> float:
	return laps * (1.0 + clampf(0.035 - 0.1 * (fuel_use - 1.0), 0.0, 0.07))


static func stop_time(quick: bool, crew: float) -> float:
	return (2.3 if quick else 3.1) - (crew - 50.0) * 0.008


static func stop_error_chance(quick: bool, crew: float) -> float:
	return (0.2 if quick else 0.03) * (1.6 - crew * 0.012)


static func tire_index(tire_name: String, fallback: int = -1) -> int:
	var i := TIRES.find(tire_name)
	return i if i >= 0 else fallback
