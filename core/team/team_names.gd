class_name TeamNames
extends RefCounted
## Made-up names. Keep real racing names, teams and brands out of these lists.

const FIRST: Array[String] = [
	"Ada", "Alio", "Anouk", "Arlo", "Asha", "Bastien", "Bree", "Caio", "Cato", "Dilan",
	"Edda", "Elio", "Emeka", "Esme", "Farid", "Freya", "Goran", "Hana", "Idris", "Ines",
	"Ivo", "Jonah", "Juno", "Kaito", "Keira", "Lena", "Liang", "Luca", "Mara", "Mateus",
	"Mina", "Nadia", "Niko", "Odile", "Omar", "Petra", "Quill", "Rafi", "Rhea", "Rosa",
	"Sana", "Soren", "Tariq", "Tess", "Tomas", "Uma", "Viggo", "Wren", "Yara", "Zane",
]
const LAST: Array[String] = [
	"Abernoth", "Adeyoro", "Almquor", "Ashgrove", "Balewin", "Barrowmere", "Belcastel", "Brindlow",
	"Calloweth", "Castorine", "Chandrakar", "Corvane", "Dalgarrick", "Delacorra", "Drummore", "Eastlund",
	"Ekwensa", "Elverdam", "Fairholt", "Fenmarch", "Ferrandel", "Galbreth", "Greyfell", "Halvorine",
	"Harrowgate", "Hasegane", "Ibarrola", "Ironwell", "Jasperson", "Kaldwin", "Karimora", "Kestrane",
	"Lindqvale", "Lorimond", "Marchetelle", "Merriwick", "Moravane", "Nakashiro", "Northcoat", "Novakine",
	"Okonjara", "Orlandez", "Pellworth", "Petrosane", "Quillfeather", "Ravenhall", "Rosmarch", "Sandoven",
	"Silvarez", "Stormcliff", "Takemori", "Tidewell", "Umberland", "Valcourten", "Vasquelle", "Wexholm",
	"Whitlowe", "Yamagara", "Yarrowby", "Zielonko",
]
const TEAM_FIRST: Array[String] = [
	"Halcyon", "Nightjar", "Copperline", "Tern Valley", "Vantablue", "Ember Row", "Northlight", "Saltmarsh",
	"Lanternfish", "Cinderpath", "Glasshouse", "Moonquarry", "Ravelin", "Thistledown", "Umbra", "Wayfinder",
	"Quarterdeck", "Foxglove", "Slipstone", "Bramblewood", "Kitehawk", "Palisade", "Driftwood", "Overcast",
	"Tinderbox", "Larkspur", "Meltwater", "Signalman", "Blackthistle", "Sundial", "Longshore", "Paperlantern",
	"Hollowmere", "Redfern Hill", "Starling Yard", "Winterquay",
]
const TEAM_LAST: Array[String] = ["Racing", "Motorworks", "Autosport", "Race Team", "Garage", "Speedworks"]
const SPONSOR_FIRST: Array[String] = [
	"Pebble", "Marrow", "Lumen", "Tallow", "Cobble", "Sprocket", "Puffin", "Juniper", "Biscuit", "Harbor",
	"Mossy", "Velvet", "Thimble", "Orchard", "Gravel", "Pickle", "Comet", "Willow", "Copper", "Teacup",
]
const SPONSOR_LAST: Array[String] = [
	"& Daughters Tea", "Freight Co-op", "Noodle House", "Umbrellas", "Night Buses", "Paint Works",
	"Bicycle Repair", "Lamps", "Tool Library", "Ferry Line", "Soap Company", "Weather Radio",
]


static func pick(list: Array, rng: RandomNumberGenerator) -> String:
	return list[rng.randi_range(0, list.size() - 1)]


## A full name nobody in `taken` (name -> true) has. Adds it to `taken`.
static func person(taken: Dictionary, rng: RandomNumberGenerator) -> String:
	var name := ""
	for attempt in 200:
		name = "%s %s" % [pick(FIRST, rng), pick(LAST, rng)]
		if not taken.has(name):
			break
	taken[name] = true
	return name


static func team(taken: Dictionary, rng: RandomNumberGenerator) -> String:
	for attempt in 400:
		var first := pick(TEAM_FIRST, rng)
		# Prefer a first word no other team uses.
		if taken.has(first) and attempt < 200:
			continue
		var name := "%s %s" % [first, pick(TEAM_LAST, rng)]
		if not taken.has(name):
			taken[first] = true
			taken[name] = true
			return name
	return "Team %d" % (taken.size() + 1)


static func sponsor(rng: RandomNumberGenerator) -> String:
	return "%s %s" % [pick(SPONSOR_FIRST, rng), pick(SPONSOR_LAST, rng)]


## Three letters for the timing tower, from the last name.
static func code(full_name: String) -> String:
	return full_name.get_slice(" ", full_name.get_slice_count(" ") - 1).substr(0, 3).to_upper()
