extends RefCounted
## Turns a track dictionary (docs/ARCHITECTURE.md) into what the simulation needs:
## how fast a normal car goes at each point of the lap, and where passing and pitting happen.

const CELL_M := 8.0
const TOP_SPEED := 95.0
const LATERAL := 40.0  # sideways acceleration at low speed, m/s^2
const DOWNFORCE := 0.0085  # extra sideways acceleration for each (m/s)^2
const ACCELERATION := 25.0
const BRAKING := 50.0
const FAST := 70.0  # above this a long gear helps
const PULLING := 60.0  # speeding up from below this, a short one does

var id: String
var length: float
var laps: int
var race_m: float  # the track's normal race distance; tire life is a share of this
var lap_time: float
var speeds: PackedFloat32Array
var times: PackedFloat32Array  # normal seconds from the start line to each cell
var cell: float
var cells: int

var sector_ends: PackedFloat32Array
var gear_need: float  # the gears that suit this track, from -1 (acceleration) to 1 (top speed)
# Where on the lap each setup choice helps, as loss in percent. Each averages 0 over a lap.
var _aero_feel: PackedFloat32Array
var _gear_feel: PackedFloat32Array

var zone_starts: PackedFloat32Array
var zone_ends: PackedFloat32Array
var zone_ease: PackedFloat32Array

var pit_entry: float
var pit_exit: float
var pit_track_m: float  # road distance the pit lane replaces
var pit_length: float
var pit_limit: float
var pit_side: float  # 1 when the lane is on the right, -1 on the left
var box_first: float
var box_gap: float

var grid_first: float
var grid_gap: float

var tire_wear: float
var fuel_use: float
var tire_warmup: float
var dirty_air: float
var cooling: float
var reliability: float
var power_share: float
var grip_share: float
var safety_car_chance: float
var wet_grip: float
var drying_rate: float
var evolution: float
var air_temp: float
var weather: Dictionary


func _init(track: Dictionary) -> void:
	id = str(track.get("id", ""))
	length = float(track["length_m"])
	laps = int(track.get("race_laps", 14))
	race_m = length * laps
	_build_speeds(track.get("points", []))
	_study_setup()
	for end: float in track.get("sectors_m", [length / 3.0, length * 2.0 / 3.0]):
		sector_ends.append(end)
	sector_ends.append(length)

	for zone: Dictionary in track.get("overtaking_zones", []):
		zone_starts.append(fposmod(float(zone["start_m"]), length))
		zone_ends.append(fposmod(float(zone["end_m"]), length))
		zone_ease.append(clampf(float(zone.get("ease", 0.5)), 0.0, 1.0))

	var pit: Dictionary = track.get("pit_lane", {})
	pit_entry = fposmod(float(pit.get("entry_m", length * 0.94)), length)
	pit_exit = fposmod(float(pit.get("exit_m", length * 0.06)), length)
	pit_track_m = fposmod(pit_exit - pit_entry, length)
	pit_length = maxf(50.0, float(pit.get("length_m", pit_track_m)))
	pit_limit = maxf(10.0, float(pit.get("speed_limit_kph", 80.0)) / 3.6)
	pit_side = -1.0 if pit.get("side", "right") == "left" else 1.0
	box_first = float(pit.get("box_first_m", pit_length * 0.3))
	box_gap = float(pit.get("box_gap_m", pit_length * 0.04))

	var grid: Dictionary = track.get("grid", {})
	grid_first = float(grid.get("first_slot_m", 8.0))
	grid_gap = float(grid.get("slot_gap_m", 8.0))

	var demands: Dictionary = track.get("demands", {})
	tire_wear = float(demands.get("tire_wear", 1.0))
	fuel_use = float(demands.get("fuel_use", 1.0))
	tire_warmup = float(demands.get("tire_warmup", 1.0))
	dirty_air = float(demands.get("dirty_air", 1.0))
	cooling = float(demands.get("cooling", 1.0))
	reliability = float(demands.get("reliability", 1.0))
	power_share = float(demands.get("power", 0.5))
	grip_share = float(demands.get("grip", 0.5))
	safety_car_chance = float(track.get("safety_car_chance", 0.3))

	var surface: Dictionary = track.get("surface", {})
	wet_grip = float(surface.get("wet_grip", 1.0))
	drying_rate = float(surface.get("drying_rate", 1.0))
	evolution = float(surface.get("evolution", 1.0))
	weather = track.get("weather", {})
	var temps: Array = weather.get("air_temp_c", [22.0, 22.0])
	air_temp = (float(temps[0]) + float(temps[1])) * 0.5


func speed_at(distance: float) -> float:
	var x := fposmod(distance, length) / cell
	var i := int(x)
	return lerpf(speeds[i % cells], speeds[(i + 1) % cells], x - i)


## How a setup changes the speed at one place, as loss in percent. Low drag gains on the straights and
## gives it back in the corners. Over a whole lap it comes to nothing: Rules.setup_loss() is the rest.
func setup_feel(distance: float, gears: int, aero: int) -> float:
	var c := int(fposmod(distance, length) / cell) % cells
	return gears * _gear_feel[c] + aero * _aero_feel[c]


## Normal seconds to reach a distance from the start line. The difference between two cars'
## clocks is a steady gap in seconds, even while one is in a slow corner.
func clock_at(distance: float) -> float:
	var whole := floorf(distance / length)
	var x := (distance - whole * length) / cell
	var i := mini(int(x), cells - 1)
	var next := times[i + 1] if i + 1 < cells else lap_time
	return whole * lap_time + lerpf(times[i], next, x - i)


## Seconds a normal pit visit costs compared with staying on the road, without the stop itself.
func pit_lane_loss() -> float:
	var road := 0.0
	var steps := maxi(1, int(pit_track_m / cell))
	for i in steps:
		road += (pit_track_m / steps) / speed_at(pit_entry + (i + 0.5) * pit_track_m / steps)
	return pit_length / pit_limit - road


## Which overtaking zone starts between two distances, or -1.
func zone_entered(from_m: float, to_m: float) -> int:
	for i in zone_starts.size():
		if fposmod(zone_starts[i] - from_m, length) < to_m - from_m:
			return i
	return -1


func _build_speeds(points: Array) -> void:
	cells = maxi(16, int(round(length / CELL_M)))
	cell = length / cells
	speeds.resize(cells)
	var limit := PackedFloat32Array()
	limit.resize(cells)
	limit.fill(TOP_SPEED)
	var n := points.size()
	if n >= 8:
		var step := length / n
		# Bend over a window of about 24 m, so small wobbles in the points do not read as corners.
		var reach := maxi(1, int(round(12.0 / step)))
		for c in cells:
			var i := int(round(c * cell / step)) % n
			var here := _flat(points[i])
			var into := here - _flat(points[posmod(i - reach, n)])
			var out := _flat(points[(i + reach) % n]) - here
			var run := (into.length() + out.length()) * 0.5
			var bend := absf(into.angle_to(out)) / maxf(run, 0.1)
			var grip_left := bend - DOWNFORCE
			if grip_left > 0.0:
				limit[c] = clampf(sqrt(LATERAL / grip_left), 14.0, TOP_SPEED)
	var v := limit.duplicate()
	for pass_number in 2:
		for c in cells:
			var before := v[posmod(c - 1, cells)]
			var pull := ACCELERATION * (1.0 - pow(before / (TOP_SPEED * 1.05), 2.0))
			v[c] = minf(v[c], sqrt(before * before + 2.0 * pull * cell))
		for back in cells:
			var c := cells - 1 - back
			var after := v[(c + 1) % cells]
			v[c] = minf(v[c], sqrt(after * after + 2.0 * BRAKING * cell))
	speeds = v
	lap_time = 0.0
	times = PackedFloat32Array()
	for c in cells:
		times.append(lap_time)
		lap_time += cell / ((speeds[c] + speeds[(c + 1) % cells]) * 0.5)


func _study_setup() -> void:
	var fast := 0.0
	var pulling := 0.0
	var aero_sum := 0.0
	for c in cells:
		var next := speeds[(c + 1) % cells]
		var seconds := cell / ((speeds[c] + next) * 0.5)
		var pulls := 1.0 if next > speeds[c] + 0.05 and speeds[c] < PULLING else 0.0
		var quick := 1.0 if speeds[c] > FAST else 0.0
		fast += quick * seconds
		pulling += pulls * seconds
		_gear_feel.append(1.5 * (pulls - quick))
		_aero_feel.append(-4.0 * speeds[c] / TOP_SPEED)
		aero_sum += _aero_feel[c] * seconds
	gear_need = clampf((fast - pulling) / lap_time * 2.3 - 0.33, -1.0, 1.0)
	for c in cells:
		_gear_feel[c] -= 1.5 * (pulling - fast) / lap_time
		_aero_feel[c] -= aero_sum / lap_time


static func _flat(p: Array) -> Vector2:
	return Vector2(float(p[0]), float(p[2]))
