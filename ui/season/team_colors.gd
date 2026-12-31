class_name TeamColors
## The paints a player can choose for a team of their own: [name, color].

const PAINTS := [
	["Scarlet", "#d8382e"], ["Orange", "#f07f24"], ["Yellow", "#f7cf3a"], ["Lime", "#9bd53f"], ["Green", "#1f9d5a"],
	["Teal", "#23b5ae"], ["Sky", "#58b7f2"], ["Blue", "#2a5bd7"], ["Purple", "#8a4fd3"], ["Pink", "#f0669c"],
	["White", "#f4f1ea"], ["Silver", "#a9b2c0"], ["Gold", "#c79a3c"], ["Maroon", "#7d1f35"], ["Black", "#1c1f28"],
]


## The colors a team needs. The ribbon marks its cars on the track, so it is never too dark to see.
static func of(main: String, second: String) -> Dictionary:
	return {"primary": main, "secondary": second, "ribbon": "#" + Look.lit(Look.col(main)).to_html(false)}
