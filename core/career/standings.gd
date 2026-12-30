class_name Standings
extends RefCounted
## Championship tables for one series.
## State is {drivers: {id: row}, teams: {id: row}}; a row is {points, finishes, team_id}.
## finishes[n] counts how often the driver or team came home in position n + 1.


static func empty(team_ids: Array) -> Dictionary:
	var table := {"drivers": {}, "teams": {}}
	for team_id: String in team_ids:
		table["teams"][team_id] = _row(team_id)
	return table


## entries are {driver_id, team_id, position, dnf, points}.
static func add_race(table: Dictionary, entries: Array) -> void:
	for entry: Dictionary in entries:
		var team_id: String = entry["team_id"]
		var driver_id: String = entry["driver_id"]
		if not table["drivers"].has(driver_id):
			table["drivers"][driver_id] = _row(team_id)
		if not table["teams"].has(team_id):
			table["teams"][team_id] = _row(team_id)
		table["drivers"][driver_id]["team_id"] = team_id
		for row: Dictionary in [table["drivers"][driver_id], table["teams"][team_id]]:
			row["points"] += int(entry["points"])
			if not entry.get("dnf", false):
				var finishes: Array = row["finishes"]
				while finishes.size() < int(entry["position"]):
					finishes.append(0)
				finishes[int(entry["position"]) - 1] += 1


## Best first. kind is "drivers" or "teams". Rows gain "id" and "position".
static func ranked(table: Dictionary, kind: String) -> Array:
	var rows := []
	for id: String in table[kind]:
		var row: Dictionary = table[kind][id].duplicate(true)
		row["id"] = id
		rows.append(row)
	rows.sort_custom(_is_ahead)
	for i in rows.size():
		rows[i]["position"] = i + 1
	return rows


static func ranked_ids(table: Dictionary, kind: String) -> Array:
	return ranked(table, kind).map(func(row: Dictionary) -> String: return row["id"])


static func _row(team_id: String) -> Dictionary:
	return {"points": 0, "finishes": [], "team_id": team_id}


## Equal points are split by most wins, then most second places, and so on.
static func _is_ahead(a: Dictionary, b: Dictionary) -> bool:
	if a["points"] != b["points"]:
		return a["points"] > b["points"]
	var fa: Array = a["finishes"]
	var fb: Array = b["finishes"]
	for i in maxi(fa.size(), fb.size()):
		var ca: int = fa[i] if i < fa.size() else 0
		var cb: int = fb[i] if i < fb.size() else 0
		if ca != cb:
			return ca > cb
	return a["id"] < b["id"]
