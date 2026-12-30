extends SceneTree
## Plays whole careers and writes one JSON line for each. tools/career/check_careers.py runs several
## of these at once and sums them up; use that.
##   tools/godot.sh --headless --script res://tools/career/careers.gd -- <kind> <first seed> <careers> <seasons> [name=value...]
## name=value changes one of the player's habits (see career_player.gd), and quick=1 skips real races.

const Player := preload("res://tools/career/career_player.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var changes := {}
	for pair: String in args.slice(4):
		var value: Variant = JSON.parse_string(pair.get_slice("=", 1))
		changes[pair.get_slice("=", 0)] = pair.get_slice("=", 1) if value == null else value
	var data := GameData.load_all()
	for i in int(args[2]):
		var career_seed := int(args[1]) + i
		var started := Time.get_ticks_msec()
		var player := Player.new(career_seed, career_seed % 10, Player.policy_for(args[0], changes), data)
		player.quick = changes.get("quick", 0) != 0
		var seasons := player.play(int(args[3]))
		print("CAREER ", JSON.stringify({"kind": args[0], "seed": career_seed, "changes": changes, "seasons": seasons,
			"seconds": (Time.get_ticks_msec() - started) / 1000.0}))
	quit()
