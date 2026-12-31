class_name Look
## Redline's visual language: every color, type style and box comes from here.
##
## The idea: a pit wall screen. Dark slate pages, narrow lettering, slanted edges, and one
## red for everything the player can act on. The team's own color marks what is theirs.
## Teams and tires bring their own colors from data.

const NIGHT := Color("1b202c")   # page
const DEEP := Color("12161f")    # strips and bars that sit on the page
const PANEL := Color("262d3c")   # quiet surface
const RAISED := Color("333c4f")  # something you can press
const PRESSED := Color("465069")
const LINE := Color("465069")    # hairlines, empty gauges
const CREAM := Color("f4f1ea")   # words
const MUTED := Color("aeb6c5")   # secondary words
const INK := Color("141822")     # words on a light team color
const ACTION := Color("c93a34")  # buttons, and the option that is chosen
const ACTION_PRESSED := Color("9f2a26")
const LIMIT := Color("ff8478")   # at the limit, or lost. Never decoration.
const WET := Color("5bb8f0")
const GAIN := Color("7fd694")

const PAGE_WIDTH := 1280.0
const MARGIN := 64
const GAP := 32
const TAP := 156  # smallest height or width of anything you press (about 50 dp)
const RADIUS := 6
const SLANT := 40.0  # how far a slanted edge leans

## name: [size, weight, width, tabular figures]
const STYLES := {
	"hero": [168, 820, 92, false],
	"title": [84, 480, 76, false],
	"head": [66, 640, 78, false],
	"body": [50, 430, 82, true],
	"strong": [50, 660, 80, true],
	"small": [44, 500, 82, true],
	"button": [58, 640, 78, false],
	"num": [58, 620, 76, true],
	"bignum": [136, 640, 76, true],
}

## 1.0 normally, larger when the player picks large text. Screens must be
## rebuilt after changing it.
static var text_scale := 1.0
static var reduce_motion := false

## The color of the team being played, for accents. The app sets it.
static var accent := CREAM

static var _fonts := {}
static var _base: FontFile


static func size(style: String) -> int:
	return roundi(STYLES[style][0] * (text_scale if STYLES[style][0] < 90 else 1.0))


static func font(style: String) -> Font:
	if _fonts.has(style):
		return _fonts[style]
	if _base == null:
		_base = load("res://ui/assets/fonts/Archivo.ttf")
	var spec: Array = STYLES[style]
	var ts := TextServerManager.get_primary_interface()
	var made := FontVariation.new()
	made.base_font = _base
	made.variation_opentype = {
		ts.name_to_tag("wght"): spec[1],
		ts.name_to_tag("wdth"): spec[2],
	}
	if spec[3]:
		made.opentype_features = {ts.name_to_tag("tnum"): 1}
	_fonts[style] = made
	return made


## Data may carry colors as Color or as "#rrggbb" text.
static func col(value: Variant, fallback := MUTED) -> Color:
	if value is Color:
		return value
	if value is String and Color.html_is_valid(value):
		return Color.html(value)
	return fallback


static func box(fill: Color, radius := RADIUS, pad_x := 40, pad_y := 32) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_corner_radius_all(radius)
	b.content_margin_left = pad_x
	b.content_margin_right = pad_x
	b.content_margin_top = pad_y
	b.content_margin_bottom = pad_y
	return b


## Words that stay readable on any team's color.
static func ink_on(fill: Color) -> Color:
	# Where dark and light words stand out equally, by the usual contrast formula.
	return INK if fill.srgb_to_linear().get_luminance() > 0.18 else CREAM


## A team color light enough to show on a dark page.
static func lit(color: Color) -> Color:
	var out := color
	while out.get_luminance() < 0.22:
		out = out.lightened(0.12)
	return out


static func outline(color: Color, width := 4, radius := RADIUS) -> StyleBoxFlat:
	var b := box(Color.TRANSPARENT, radius, 0, 0)
	b.draw_center = false
	b.border_color = color
	b.set_border_width_all(width)
	return b


static func money(amount: float) -> String:
	var sign_text := "-" if amount < 0 else ""
	var a := absf(amount)
	if a >= 1_000_000.0:
		return "%s$%.2fM" % [sign_text, a / 1_000_000.0]
	if a >= 1000.0:
		return "%s$%dk" % [sign_text, roundi(a / 1000.0)]
	return "%s$%d" % [sign_text, roundi(a)]


## "Season 2, week 5". Week 0 is the time before the season begins.
static func date(season: int, week: int) -> String:
	return "Season %d, week %d" % [season, week] if week > 0 else "Season %d, preseason" % season


static func ordinal(n: int) -> String:
	if n % 100 in [11, 12, 13]:
		return "%dth" % n
	return "%d%s" % [n, {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")]
