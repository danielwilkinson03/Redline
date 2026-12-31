extends UiGame
## Opens, starts, saves and erases the one career the phone holds.

const SLOT := "career"
## Holds a new career until the one it replaces is gone.
const NEXT_SLOT := "career_next"
const NOTICES := {
	"older_save_used": "The newest save could not be read, so your career carries on from the one before it.",
	"damaged_save_found": "One of your recent saves was damaged. The last few moments may be missing.",
	"race_restarted": "The race you were in could not be reopened, so it starts again. The rest of your career is safe.",
}
const PROBLEMS := {
	GameSession.NEWER_VERSION: "Your career was saved by a newer version of Redline. Update the game to open it.",
	GameSession.UNREADABLE: "Your saved career is damaged and could not be opened.",
}

## Where careers are kept. Tests use their own folder.
static var root := "user://saves"
## Set by tests and pictures so that every new career is the same one.
static var fixed_seed := -1

## Things to tell the player once: how a save was recovered, or that saving failed.
var notices: Array[String] = []
## Why the saved career would not open, or "".
var problem := ""

var _store: SaveStore
var _world := {}
var _draft: TeamWorld
var _draft_seed := 0
var _save_failed := false
## The career put aside during a quick race.
var _kept: GameSession
var _quick := false


func opened() -> void:
	_store = SaveStore.new(root)
	if _store.exists(NEXT_SLOT) and not _store.exists(SLOT):
		# The game stopped while replacing a career, after the old one was erased.
		_store.move(NEXT_SLOT, SLOT)


# --- The career ---

func has_career() -> bool:
	return session != null or _store.exists(SLOT)


## One line about the saved career, such as "Copper Finch, season 1, week 4".
func about() -> String:
	var facts := GameSession.describe(_store, SLOT)
	if facts.is_empty():
		return "A saved career that could not be read" if has_career() else ""
	var line := "%s, %s" % [facts.get("team_name", ""), Look.date(int(facts.get("season", 1)), int(facts.get("week", 0))).to_lower()]
	return line + ", mid-race" if facts.get("in_race", false) else line


## Opens the saved career. Returns false, with the reason in `problem`, if it can't be.
func open_career() -> bool:
	if session != null:
		return true
	var found := GameSession.resume(_store, SLOT, _parts(), world().tracks)
	problem = PROBLEMS.get(found.error, "")
	session = found.session
	for notice: String in found.notices:
		notices.append(NOTICES[notice])
	return session != null


## The teams a new career could begin with, as they will be on its first day.
func draft() -> TeamWorld:
	if _draft == null:
		_draft_seed = randi() if fixed_seed < 0 else fixed_seed
		var data := world()
		var series: Array = data.series.map(func(s: Dictionary) -> Dictionary:
			return s.merged({"team_count": 10, "races": SeasonFormat.RACES[s.id]}))
		_draft = TeamWorld.create(_draft_seed, series, data)
	return _draft


## Starts a career with one of the draft's teams, in place of any other, so ask first.
## The old career is only erased once the new one is safely written. Returns false, with the
## reason in `problem`, if it could not be started.
## own: a team the player made up, as OwnTeam describes, to start with instead.
func start_career(new_team_id: String, own := {}) -> bool:
	var team := draft()
	if not own.is_empty():
		var made := team.found_team(own)
		if not made.ok:
			problem = made.reason
			return false
		new_team_id = made.team_id
	_draft = null
	var career := Career.create(_draft_seed, new_team_id, world().tracks, team)
	_store.erase(NEXT_SLOT)
	var first: GameSession = GameSession.start(_store, NEXT_SLOT, _parts(), career, team).session
	if first == null or first.save(_now(), _version()) != OK:
		_store.erase(NEXT_SLOT)
		problem = "The new career could not be saved, so nothing was changed. The phone may be out of space."
		return false
	erase_career()
	session = GameSession.start(_store, SLOT, _parts(), career, team).session
	if session == null:
		problem = "The old career could not be erased, so the new one was not started."
		_store.erase(NEXT_SLOT)
		return false
	save()
	if not _save_failed:
		_store.erase(NEXT_SLOT)
	return true


func erase_career() -> void:
	session = null
	last_race = {}
	notices.clear()
	problem = ""
	_save_failed = false
	_store.erase(SLOT)


func save() -> void:
	_save(true)


func save_now() -> void:
	_save(false)


func finish_saving() -> void:
	if _store != null:
		_store.wait()


func _save(in_background: bool) -> void:
	if session == null or _quick:
		return
	var failed := session.save(_now(), _version(), in_background) != OK
	if failed and not _save_failed:
		notices.append("Your career could not be saved. The phone may be out of space. Your last save is safe.")
	_save_failed = failed


func _now() -> int:
	return int(Time.get_unix_time_from_system())


func _version() -> String:
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	return version if version != "" else "dev"


## A race with no career around it: a random World Title team, a random track, nothing saved.
func start_quick_race() -> void:
	save()
	var team := draft()
	_draft = null
	var teams := team.teams_in(SeasonFormat.SERIES_ORDER[-1])
	var career := Career.create(_draft_seed, teams[_draft_seed % teams.size()].id, world().tracks, team)
	while career.phase == Career.MANAGE:
		career.advance_week(team)
	_kept = session
	_quick = true
	session = GameSession.start(_store, "quick", _parts(), career, team).session


func is_quick() -> bool:
	return _quick


## Leaving for the menu ends a quick race and brings the career back.
func entering(id: String) -> void:
	if _quick and id == "menu":
		_quick = false
		session = _kept
		_kept = null
		last_race = {}


func route(id: String) -> String:
	if _quick and id == "home":
		return "menu"
	if session == null or id != "home":
		return id
	return {Career.SEASON_OVER: "season_end", Career.TEAM_LOST: "job_offers"}.get(session.career.phase, id)


# --- Facts the screens share ---

## The starting world from data/, read once.
func world() -> Dictionary:
	if _world.is_empty():
		_world = GameData.load_all()
	return _world


func track(id: String) -> Dictionary:
	for t: Dictionary in world().tracks:
		if t.id == id:
			return t
	return {}


## A team's entry in data/teams.json: its home, story and habits.
func team_story(id: String) -> Dictionary:
	for t: Dictionary in world().teams:
		if t.id == id:
			return t
	return {}


func team_id() -> String:
	return session.career.player_team_id


func color() -> Color:
	return Look.col(session.team.team(team_id()).colors.ribbon)


func money_a_month() -> int:
	return session.team.money_month(team_id()).profit


func series_name() -> String:
	return SeasonFormat.SERIES_NAMES[session.career.player_series()]


## How a team's badge is drawn: the one its player chose, or the one it has always had.
func badge(id: String) -> Dictionary:
	return session.team.team(id).get("badge", TeamBadge.look_for(id))


# --- Moving on ---

func next_week() -> void:
	session.career.advance_week(session.team)
	save()


## last_race is {result, setup, event, tier, points: {driver_id: points}, earned: {category: money},
## goals: [{sponsor, text, pay, met}], popularity: [before, after], learned: text}.
func finish_race() -> void:
	if session.live == null or not session.live.is_finished():
		return
	var career := session.career
	var mine: Dictionary = session.team.team(team_id())
	var before: Dictionary = mine.ledger.duplicate()
	var liked: float = mine.popularity
	var goals: Array = session.team.race_goals(team_id())
	var setup: Dictionary = session.live.setup
	var series := career.player_series()
	var known := _rival_habits()
	var last_letter: int = career.mail[0].id if not career.mail.is_empty() else 0
	var done := session.finish_live()
	var earned := {}
	for source: String in mine.ledger:
		var change := int(mine.ledger[source]) - int(before.get(source, 0))
		if change != 0:
			earned[source] = change
	var points := {}
	for race: Dictionary in career.calendar[series]:
		if race.race_id == setup.race_id:
			for row: Dictionary in race.get("order", []):
				points[row.driver_id] = int(row.points)
	var met: Array = done.events.filter(func(e: Dictionary) -> bool: return e.type == "sponsor_bonus") \
		.map(func(e: Dictionary) -> String: return e.data.get("slot", ""))
	last_race = {"result": done.result, "setup": setup, "earned": earned, "points": points,
		"learned": _new_habits(known), "event": setup.get("event", ""), "tier": SeasonFormat.tier(series), "popularity": [liked, mine.popularity],
		# Sponsors set no goals for a special event.
		"goals": [] if setup.has("event") else goals.map(func(goal: Dictionary) -> Dictionary:
			return goal.merged({"met": goal.slot in met}))}
	# The results tell the player about these, so they need no opening later.
	for letter: Dictionary in career.mail:
		if int(letter.id) > last_letter and letter.type == "sponsor_bonus":
			career.read_mail(int(letter.id))
	save()


## {team_id: what the notebook says about that rival}, for the player's series.
func _rival_habits() -> Dictionary:
	var career := session.career
	var habits := {}
	for id: String in career.teams_in(career.player_series()):
		if id != team_id():
			habits[id] = session.team.rival_notes(id).notes
	return habits


## What this race has just added to the notebook, or "".
func _new_habits(known: Dictionary) -> String:
	var lines := PackedStringArray()
	var now := _rival_habits()
	for id: String in now:
		for note: String in now[id]:
			if note not in known.get(id, []):
				lines.append("%s: %s" % [session.team.team_info(id).name, note])
	return "\n".join(lines)


func next_season() -> void:
	session.career.start_next_season(session.team)
	save()


func take_over(new_team_id: String) -> void:
	session.career.take_over(new_team_id, session.team)
	save()


## Opens whichever screen the race weekend has reached.
func go_racing() -> void:
	app.go(RaceWeekend.screen_for(session))


func _parts() -> Dictionary:
	return {"team": TeamWorld, "race": RaceSim, "qualifying": QualifyingSim}
