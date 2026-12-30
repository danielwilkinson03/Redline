class_name Look
## Redline's visual language: every color, type style and box comes from here.
##
## The idea: a night race under floodlights. Racing green so dark it reads as
## night, floodlight cream for words and for the one thing to press next, and red
## kept for bad news: something is at its limit, or was lost. Team colors are data,
## and appear as ribbons of light.

const NIGHT := Color("0a1a15")   # page
const PANEL := Color("132c24")   # quiet surface
const RAISED := Color("1e4035")  # something you can press
const PRESSED := Color("2b5648")
const LINE := Color("2c5144")    # hairlines, empty ticks
const CREAM := Color("f6edd8")   # words, main button
const CREAM_PRESSED := Color("d9ceb4")
const MUTED := Color("a8beb2")   # secondary words
const INK := Color("0a1a15")     # words on cream
const INK_MUTED := Color("40544b")
const LIMIT := Color("ff5f45")   # at the limit, or lost. Never decoration.
const WET := Color("82ccf5")
const GAIN := Color("8be3a8")

const PAGE_WIDTH := 1280.0
const MARGIN := 64
const GAP := 32
const TAP := 156  # smallest height or width of anything you press (about 50 dp)
const RADIUS := 20

## name: [size, weight, width, tabular figures]
const STYLES := {
	"hero": [168, 850, 125, false],
	"title": [88, 800, 116, false],
	"head": [62, 720, 104, false],
	"body": [48, 460, 100, true],
	"strong": [48, 700, 100, true],
	"small": [42, 520, 98, true],
	"button": [54, 740, 104, false],
	"num": [56, 700, 90, true],
	"bignum": [136, 800, 92, true],
}

## 1.0 normally, larger when the player picks large text. Screens must be
## rebuilt after changing it.
static var text_scale := 1.0
static var reduce_motion := false

## Paint for drivers' helmets.
const HELMETS := ["#f6edd8", "#e0483a", "#2f6f9f", "#ffc53d", "#8be3a8", "#7f8cff", "#ff8fb3", "#40304f", "#ff8a3d", "#2aa198"]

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


static func ordinal(n: int) -> String:
	if n % 100 in [11, 12, 13]:
		return "%dth" % n
	return "%d%s" % [n, {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")]
