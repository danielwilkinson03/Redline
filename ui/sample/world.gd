class_name SampleWorld
## Made-up facts shared by the sample data. Nothing here is used once a screen
## is connected to the game.

const COLOR := "#ffc53d"
const RIVALS := {
	"halden_1": ["Mira Solheim", "#6fd3ff"], "halden_2": ["Otto Brandvik", "#6fd3ff"],
	"cobalt_1": ["Rafe Quill", "#7f8cff"], "cobalt_2": ["Noor Castellane", "#7f8cff"],
	"ember_1": ["Sable Whitlock", "#ff8fb3"], "ember_2": ["Juno Pereval", "#ff8fb3"],
	"tern_1": ["Bram Ostrow", "#b9f27c"], "tern_2": ["Lio Marchetti-Vane", "#b9f27c"],
	"foxglove_1": ["Ada Kinvara", "#d79bff"], "foxglove_2": ["Teo Lindqvist", "#d79bff"],
}
const LOOPS := {
	"cinder_quay": [[0, 0], [30, -6], [58, 2], [66, 20], [50, 30], [56, 46], [84, 48], [92, 66], [74, 80], [44, 72], [30, 54], [16, 64], [-2, 52], [-12, 24]],
	"saltmarsh": [[0, 0], [40, 0], [72, 10], [70, 34], [44, 30], [30, 46], [48, 62], [30, 78], [0, 66], [-14, 34]],
	"high_kiln": [[0, 0], [24, 14], [52, 4], [80, 14], [88, 40], [62, 42], [54, 60], [26, 56], [10, 72], [-12, 58], [-8, 26]],
	"orchard_ring": [[0, 0], [50, -8], [88, 12], [90, 50], [54, 66], [38, 44], [18, 62], [-10, 44]],
	"glasswater": [[0, 0], [18, -14], [40, -4], [60, -16], [86, 0], [78, 28], [92, 52], [64, 64], [46, 44], [20, 50], [-6, 34]],
}


static func loop(id: String) -> Array:
	return LOOPS[id]


static func menu_loop() -> Array:
	return [[0, 0], [30, -4], [54, 10], [44, 32], [18, 36], [12, 54], [36, 62], [60, 54], [74, 72], [56, 92], [24, 88], [-4, 96], [-20, 74], [-8, 48], [-24, 24]]
