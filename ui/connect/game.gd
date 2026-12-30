extends UiGame
## Opens, starts, saves and erases the one career the phone holds.

const SLOT := "career"
## Season news the season end and job offers screens already tell.
const TOLD_ELSEWHERE: Array[String] = ["season_over", "season_started", "team_lost", "team_taken_over", "final_prize"]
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


func opened() -> void:
	_store = SaveStore.new(root)


# --- The career ---

func has_career() -> bool:
	return session != null or _store.exists(SLOT)


## One line about the saved career, such as "Copper Finch, season 1, week 4".
func about() -> String:
	var facts := GameSession.describe(_store, SLOT)
	if facts.is_empty():
		return "A saved career that could not be read" if has_career() else ""
	var line := "%s, season %d, week %d" % [facts.get("team_name", ""), int(facts.get("season", 1)), int(facts.get("week", 0))]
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


## Starts a career with one of the draft's teams. Erases any other career, so ask first.
func start_career(new_team_id: String) -> void:
	var team := draft()
	session = null
	last_race = {}
	notices.clear()
	problem = ""
	_store.erase(SLOT)
	var career := Career.create(_draft_seed, new_team_id, world().tracks, team)
	session = GameSession.start(_store, SLOT, _parts(), career, team).session
	_draft = null
	save()


func erase_career() -> void:
	session = null
	last_race = {}
	notices.clear()
	problem = ""
	_store.erase(SLOT)


func save() -> void:
	if session == null:
		return
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	var failed := session.save(int(Time.get_unix_time_from_system()), version if version != "" else "dev") != OK
	if failed and not _save_failed:
		notices.append("Your career could not be saved. The phone may be out of space. Your last save is safe.")
	_save_failed = failed


func route(id: String) -> String:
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


func series_name() -> String:
	return SeasonFormat.SERIES_NAMES[session.career.player_series()]


func news(events: Array) -> void:
	var career := session.career
	for e: Dictionary in events:
		var about_team: String = e.get("team_id", "")
		# A signing in another series is no news here.
		var near: bool = about_team == "" or career.series_of.get(about_team, "") == career.player_series()
		if near and e.get("text", "") != "" and not e.type in TOLD_ELSEWHERE:
			career.news.append({"type": e.type, "team_id": about_team, "text": e.text})


# --- Moving on ---

func next_week() -> void:
	session.career.news.clear()
	news(session.career.advance_week(session.team))
	save()


func next_season() -> void:
	news(session.career.start_next_season(session.team))
	save()


func take_over(new_team_id: String) -> void:
	session.career.news.clear()
	news(session.career.take_over(new_team_id, session.team))
	save()


## Opens whichever screen the race weekend has reached.
func go_racing() -> void:
	const WEEKEND := "res://ui/connect/race_weekend.gd"
	if ResourceLoader.exists(WEEKEND):
		app.go(load(WEEKEND).screen_for(session))
		return
	# Until the race screens are connected, the race is decided from the ratings.
	var setup := session.career.race_setup(session.team)
	news(session.career.finish_race(QuickRace.run(session.career.due_race(), setup.entries, setup.laps, str(setup.seed)), session.team))
	save()
	app.go("home")
	if app.current == "home":
		app.refresh.call_deferred()


func _parts() -> Dictionary:
	var parts := {"team": TeamWorld}
	for part: Array in [["race", "race_sim"], ["qualifying", "qualifying_sim"]]:
		var path := "res://core/race/%s.gd" % part[1]
		if ResourceLoader.exists(path):
			parts[part[0]] = load(path)
	return parts
