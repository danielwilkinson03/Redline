extends UiGame
## Opens, starts, saves and erases the one career the phone holds.

const SLOT := "career"
## Holds a new career until the one it replaces is gone.
const NEXT_SLOT := "career_next"
const NEWS_AT_ONCE := 6
## How many unread stories about rivals are kept.
const RIVAL_NEWS_KEPT := 9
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
## News the player has had in front of them, which the next week clears away.
var news_shown: Array = []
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


## Starts a career with one of the draft's teams, in place of any other, so ask first.
## The old career is only erased once the new one is safely written. Returns false, with the
## reason in `problem`, if it could not be started.
func start_career(new_team_id: String) -> bool:
	var team := draft()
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
	var f: Dictionary = session.team.money_forecast(team_id())
	# Over the last weeks of a season, what is left is all there is, so it is never scaled up.
	var weeks := maxi(4, session.team.season_weeks() - session.team.week())
	return roundi((f.expected - session.team.team(team_id()).money) * 4.0 / weeks)


func series_name() -> String:
	return SeasonFormat.SERIES_NAMES[session.career.player_series()]


func news(events: Array) -> void:
	var career := session.career
	var my_drivers: Array = session.team.team_drivers(team_id()).map(func(d: Dictionary) -> String: return d.id)
	for e: Dictionary in events:
		var about_team: String = e.get("team_id", "")
		# One of the player's drivers signing elsewhere is the player's news.
		if e.get("data", {}).get("driver_id", "") in my_drivers:
			about_team = team_id()
		# A signing in another series is no news here.
		var near: bool = about_team == "" or career.series_of.get(about_team, "") == career.player_series()
		if near and e.get("text", "") != "" and not e.type in TOLD_ELSEWHERE:
			career.news.append({"type": e.type, "team_id": about_team, "text": e.text})


## The news to show now, the player's own first. The rest waits its turn.
func latest_news() -> Array:
	var all := session.career.news
	var own := all.filter(func(n: Dictionary) -> bool: return n.team_id in ["", team_id()])
	return (own + all.filter(func(n: Dictionary) -> bool: return not n in own)).slice(0, NEWS_AT_ONCE)


## Rivals' news nobody opened does not pile up for ever. The player's own is always kept.
func _drop_old_news() -> void:
	var news_now: Array = session.career.news
	var rivals := news_now.filter(func(n: Dictionary) -> bool: return not n.team_id in ["", team_id()])
	for item: Dictionary in rivals.slice(0, maxi(0, rivals.size() - RIVAL_NEWS_KEPT)):
		news_now.erase(item)


func news_read() -> void:
	for item: Dictionary in latest_news():
		session.career.news.erase(item)


# --- Moving on ---

func next_week() -> void:
	for item: Dictionary in news_shown:
		session.career.news.erase(item)
	news_shown = []
	_drop_old_news()
	news(session.career.advance_week(session.team))
	save()


func next_season() -> void:
	news(session.career.start_next_season(session.team))
	save()


func take_over(new_team_id: String) -> void:
	news_read()
	news(session.career.take_over(new_team_id, session.team))
	save()


## Opens whichever screen the race weekend has reached.
func go_racing() -> void:
	app.go(RaceWeekend.screen_for(session))


func _parts() -> Dictionary:
	return {"team": TeamWorld, "race": RaceSim, "qualifying": QualifyingSim}
