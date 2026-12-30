extends SceneTree
## Runs special events on real careers and reports what they pay strong, middling and weak teams.
##   tools/godot.sh --headless --script res://tools/race/events.gd -- [races] [event ids...]
## Every team is driven by the computer, so a player who makes good calls should beat these.
## Money is in the units of TeamBalance, where a season's income is about 2.8. The aim is written there.


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var races := int(args[0]) if args.size() > 0 else 20
	var data := GameData.load_all()
	var tracks := {}
	for track: Dictionary in data.tracks:
		tracks[track.id] = track
	for special: Dictionary in SpecialEvents.EVENTS:
		if args.size() > 1 and not special.id in args.slice(1):
			continue
		_report(special, races, data, tracks)
	quit()


func _report(special: Dictionary, races: int, data: Dictionary, tracks: Dictionary) -> void:
	var thirds := {"strong": [0, 0, 0], "middling": [0, 0, 0], "weak": [0, 0, 0]}  # won, repairs, entries
	var terms := SpecialEvents.terms(special.id, 1)
	var places: Array = tracks.keys().filter(func(id: String) -> bool: return id not in special.avoid)
	places.sort()
	var minutes := 0.0
	var stops := 0.0
	var retired := 0.0
	var rain := 0
	for i in races:
		var series: Array = data.series.map(func(s: Dictionary) -> Dictionary: return s.merged({"team_count": 10}))
		var world := TeamWorld.create(900 + i, series, data)
		var ids: Array = world.ranked_teams("foundry_cup")
		var normal: Dictionary = tracks[places[i % places.size()]]
		var entries := world.race_entries(ids)
		SpecialEvents.prepare_entries(special, entries, str(i))
		var sim := RaceSim.create({"race_id": "e", "series_id": "foundry_cup", "seed": 100 + i, "laps": SpecialEvents.laps(special, normal),
			"rules": {}, "player_team_id": "", "track": SpecialEvents.track(special, normal), "entries": entries})
		sim.run_to_end()
		var result := sim.result()
		minutes += sim.flag_time / 60.0
		rain += int(result.wet)
		for row: Dictionary in result.classification:
			var rank: int = ids.find(row.team_id)
			var tally: Array = thirds["strong" if rank < 3 else "middling" if rank < 7 else "weak"]
			tally[2] += 1
			stops += row.stops
			if row.dnf:
				retired += 1
				if not terms.same_cars:
					tally[1] += TeamBalance.money(TeamBalance.CRASH_REPAIR if row.dnf_cause == "crash" else TeamBalance.BREAKDOWN_REPAIR, 1)
			elif row.position <= terms.prizes.size():
				tally[0] += terms.prizes[row.position - 1]
	print("\n== %s: %.1f minutes, %.1f stops a car, %.1f cars out, wet in %d of %d" % [special.title, minutes / races, stops / races / 20, retired / races, rain, races])
	for kind: String in thirds:
		var tally: Array = thirds[kind]
		var teams: float = tally[2] / 2.0
		print("   %s teams: won %.3f, repairs %.3f, left with %+.3f after the fee" % [kind, tally[0] / teams / TeamBalance.UNIT,
			tally[1] / teams / TeamBalance.UNIT, (tally[0] - tally[1]) / teams / TeamBalance.UNIT - TeamBalance.EVENT_FEES[special.id]])
