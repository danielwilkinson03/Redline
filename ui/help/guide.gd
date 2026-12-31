class_name Guide
## Plain explanations of every term and choice, for the "?" button. Help finds the ones to
## offer by looking for `words` in what is on the screen, so screens need no wiring.
##
## Each topic: title, group, text, and words, a pattern that matches whole words in any case.
## on: the only screens where the words mean this. Left out, they mean it everywhere.
## Say only what the rules really do. Numbers that can change belong on the screen, not here.

const GROUPS: Array[String] = ["During the race", "Before the race", "The car", "Drivers", "The team", "The season"]

const ABOUT := {
	"home": "Your team between races. Each part of it has a score out of 100. Press one to improve it. Mail holds anything that needs an answer.",
	"drivers": "The two people in your cars, and everyone you could hire instead.",
	"young": "Your academy: young drivers you train until one is ready for a race seat.",
	"car": "Your car against your rivals'. Three departments improve it, and you set what they may spend.",
	"staff": "Three engineers who improve the car, one who predicts the race, and the chief of your pit crew.",
	"base": "Five buildings that pay off slowly, over seasons.",
	"sponsors": "Companies that pay for space on your car.",
	"money": "What comes in, what goes out, and where the season is likely to leave you.",
	"mail": "Questions that need your answer, then news of your team and your rivals.",
	"popularity": "How much people like your team, and what they are saying about it.",
	"history": "Every season you have finished, and what you have won.",
	"calendar": "Every race this season, and what has changed in the rules. Press a race to read about it.",
	"round": "One race of the season: what the track asks for, or who finished where.",
	"event": "An optional race with one rule changed. Read what it costs and pays, then enter or leave it.",
	"standings": "Points so far, for teams and for drivers, and what a good season is worth.",
	"prep": "Before qualifying, learn the track and choose what to practice. After it, set up each car and choose when to stop for tires.",
	"qualifying": "A session of 12 minutes. The fastest lap each car sets decides where it starts the race.",
	"race": "The pit wall. The cars drive themselves. You choose how hard they push, when they stop, and on which tires.",
	"results": "Where everyone finished, how the championships stand now, and what the race paid you.",
	"debrief": "What won and lost places, so the next race goes better.",
	"what_if": "Run the race you just finished again with different calls, and compare. Nothing here changes your career.",
	"replay": "The pit wall again, in a copy of a race you have already finished. Nothing here counts.",
	"season_end": "Where everyone finished, who invites you up, and what changes next season.",
	"new_career": "Make a team of your own, or pick one that already races. A weaker team is a harder start.",
	"job_offers": "Your team ran out of money. Your career goes on with one of these.",
	"settings": "Sound, text size and help. Changes are kept straight away.",
}

const TOPICS := {
	# --- During the race ---
	"pace": {"group": "During the race", "title": "Push, Neutral or Conserve", "on": ["race"], "words": "strategy|push|pushing|conserve|conserving|spare the tires|hold the plan",
		"text": "How hard the driver pushes. Push is faster, but wears tires, burns fuel and brings more mistakes and breakdowns. Conserve is slower and gentler on everything. Neutral sits between them. Change it as often as you like."},
	"tires": {"group": "During the race", "title": "Soft, Hard and Wet tires", "on": ["prep", "race", "qualifying"], "words": "tires|tire",
		"text": "Soft tires are the fastest when new, but wear out first. Hard tires are slower at first and last about half as long again. Wet tires are for a wet track. On a dry one they are slow and wear out quickly."},
	"tire_life": {"group": "During the race", "title": "Laps left", "on": ["prep", "race"], "words": "laps? left|worn out|\\d+ to \\d+ laps|\\d+ laps",
		"text": "Your engineer's guess at how long tires will last. A tire slows a little every lap, then a lot once it is nearly finished. The aim is to stop just before that."},
	"ticks": {"group": "During the race", "title": "Solid and pale bars", "on": ["race", "car", "drivers", "young"], "words": "laps left|paler part|is possible|overall",
		"text": "The solid part of a bar is certain. The paler part is a guess: the true answer is somewhere in it. A short pale part means your people are fairly sure."},
	"fuel": {"group": "During the race", "title": "Fuel", "words": "fuel|fuel use",
		"text": "In a race, the number is how many laps of fuel you have to spare. Below zero, the car will have to slow down before the end. Conserve uses less. There is no refueling at a stop."},
	"timing": {"group": "During the race", "title": "The list of cars", "on": ["race"], "words": "stops|\\+\\d+\\.\\d|leader|pits",
		"text": "The cars just ahead of and behind yours, in race order. A gap of +1.4 means 1.4 seconds behind the car in front. S, H and W are its tires. An arrow means it has just gained or lost a place. Live timings shows every car."},
	"pit": {"group": "During the race", "title": "Pit stop", "on": ["race", "prep", "debrief"], "words": "pit|pits|pitted|pit stop|stops?|stopped",
		"text": "The car leaves the track, gets new tires and comes back. That costs time and usually some places, but fresh tires are faster. Stop too early and they may not last to the end. Too late and you crawl on worn ones."},
	"rejoin": {"group": "During the race", "title": "Back out in 8th", "on": ["race"], "words": "back out|no one else stops",
		"text": "Where your car would be after a stop, if no other car stopped. Rivals who still have to stop will drop back later, so losing places now can be worth it."},
	"pit_crew": {"group": "During the race", "title": "Careful or Quick stop", "on": ["race"], "words": "careful|quick|pit crew",
		"text": "Quick saves under a second, but goes wrong far more often, and a stop that goes wrong costs much more than it saves. A better crew chief makes both kinds faster and safer."},
	"orders": {"group": "During the race", "title": "Team orders", "on": ["race", "drivers", "young"], "words": "orders|hold position|race freely|let .+ by|ordering",
		"text": "Tell your two cars whether to fight each other. Useful when one is faster, or on fresher tires. A driver told to give up a place may argue first. Insist, or let them keep it. Drivers held back or moved aside trust you less."},
	"safety_car": {"group": "During the race", "title": "Safety car", "words": "safety car",
		"text": "After a crash or debris, every car slows down and closes up behind the safety car, and nobody may pass. A pit stop costs much less time while it is out."},
	"rain": {"group": "During the race", "title": "Rain", "on": ["prep", "race", "qualifying", "debrief"], "words": "rain|raining|damp|wet track|dry|shower",
		"text": "Dry tires slide more and more as the track gets wet, and wet tires suffer as it dries. The forecast is a range because nobody knows for sure. A better race engineer narrows it, and so does practicing for it."},
	"radio": {"group": "During the race", "title": "Questions on the radio", "on": ["race"], "words": "on the radio|dilemma",
		"text": "A moment that needs your decision. The race slows while you think, unless you turned that off in Settings. If you don't answer, the car carries on with whatever was already planned, and nobody holds it against you."},
	"driver_says": {"group": "During the race", "title": "Should you believe your driver?", "on": ["race", "drivers", "young"], "words": "right \\d+ times?|record on the radio|on the radio|good for another lap|nearly finished|let them race|keep the place|insist",
		"text": "Drivers go by feel, and some are right more often than others. Once the tires come off, the crew checks who was right and it goes on the driver's record. Overruling a driver who was right costs trust."},
	"race_buttons": {"group": "During the race", "title": "Speed, pause and camera", "on": ["race", "qualifying"], "words": "live timings|swap|paused",
		"text": "One, two or three arrows change how fast time runs. The two bars pause it. Swap moves to your other car. The small screen changes the camera. Pinch or double tap the track for a closer look, and tap a car to follow it."},

	# --- Before the race ---
	"passing": {"group": "Before the race", "title": "Passing and traffic", "on": ["prep", "race", "calendar", "home", "debrief"], "words": "passing|traffic|to pass|passed|cars to pass",
		"text": "A car stuck behind a slower one loses time. Each track has only a few good places to pass. Where passing is hard, a good starting place and staying ahead matter more than fresh tires."},
	"what_counts": {"group": "Before the race", "title": "What counts", "on": ["prep"], "words": "what counts|power|power and grip",
		"text": "What this track rewards. Power means long straights, where a strong engine helps. Grip means corners matter more. A setup that matches is faster."},
	"tire_wear": {"group": "Before the race", "title": "Tire wear", "on": ["prep"], "words": "tire wear",
		"text": "How quickly this track uses up tires. High wear means shorter runs, so Hard tires or an extra stop look better."},
	"setup": {"group": "Before the race", "title": "Gear ratio and aerodynamics", "on": ["prep", "qualifying"], "words": "setup|gear ratio|gears|aerodynamics|aero|acceleration|neutral|top speed|cornering|straights",
		"text": "Two ways to make the car suit the track. Each track rewards one choice of each, and rain can change it. Your engineer's guess gets better with every lap. Change one thing between runs, and the lap times tell you if it helped."},
	"practice": {"group": "Before the race", "title": "Practice", "on": ["prep"], "words": "practice|a bit of everything|the sky",
		"text": "One thing to study before the race, for both cars. It doesn't make them faster. It makes your engineer's guesses about that thing more exact. You can't change it afterwards. Skip it and you learn a bit of everything."},
	"plan": {"group": "Before the race", "title": "The plan", "on": ["prep"], "words": "plan|plans|one stop|two stops|three stops|no stops|wait for rain",
		"text": "When the car will stop and which tires it gets. More stops mean fresher tires, but each one costs time and puts slower cars in your way. Nothing is final: you can change or cancel a stop during the race."},
	"engine_heat": {"group": "Before the race", "title": "Engine heat", "on": ["prep"], "words": "engine heat",
		"text": "This track runs engines hot. A hot engine is more likely to fail. Better cooling helps, and so does not pushing for the whole race."},
	"strain": {"group": "Before the race", "title": "Strain on the car", "on": ["prep"], "words": "strain on the car",
		"text": "This track breaks more cars than most. Reliability matters more here."},
	"grid": {"group": "Before the race", "title": "Qualifying and the grid", "on": ["qualifying", "prep", "debrief"], "words": "qualifying|grid|starts|started",
		"text": "Before the race, every car tries to set one fast lap. The fastest starts at the front. That starting order is called the grid."},
	"send_out": {"group": "Before the race", "title": "When to send a car out", "on": ["qualifying"], "words": "send out|ready|runs? left|out lap|flying lap|cancel lap",
		"text": "Each car can go out three times. The track gets quicker as more cars drive on it, but later it is full of cars, and catching one spoils a lap. Cancel lap brings a car back early, which saves time but not the run once its lap has begun."},
	"run_laps": {"group": "Before the race", "title": "1, 2 or 3 laps", "on": ["qualifying"], "words": "send out for|[123] laps?|lap \\d of \\d",
		"text": "How many fast laps to try before coming in. New tires need a lap to warm up on some tracks, so the second can be the best. More laps need more fuel, and that weight slows the first ones."},
	"sectors": {"group": "Before the race", "title": "Diamond, triangle and ring", "on": ["qualifying"], "words": "sector|so far",
		"text": "Each lap is timed in three parts, called sectors. A purple diamond is the fastest anyone has done that part. A green triangle is that driver's own best. A ring is neither. So far compares your lap with that driver's best times."},

	# --- The car ---
	"power": {"group": "The car", "title": "Power", "on": ["car", "new_career", "staff", "base"], "words": "power|engine|engines",
		"text": "Speed on the straights. The design department finds it, and it counts most on tracks with long straights."},
	"grip": {"group": "The car", "title": "Grip", "on": ["car", "new_career", "staff"], "words": "grip",
		"text": "Speed through the corners. The aerodynamics department finds it, and it counts most on twisty tracks."},
	"cooling": {"group": "The car", "title": "Cooling", "on": ["car", "new_career", "staff"], "words": "cooling",
		"text": "Keeps the engine from overheating, which makes breakdowns less likely. It matters most on hot tracks and when you push or follow closely."},
	"reliability": {"group": "The car", "title": "Reliability", "on": ["car", "new_career", "staff"], "words": "reliability",
		"text": "How likely the car is to finish. A breakdown can slow the car or end its race."},
	"rivals": {"group": "The car", "title": "The number in brackets", "on": ["car"], "words": "in brackets|\\d+ \\(\\d+\\)",
		"text": "The average of the teams you race against. If yours is lower, you are slower there than most. Out of 100, higher is better."},
	"budget": {"group": "The car", "title": "Budget each month", "on": ["car", "mail"], "words": "budget|departments?|spend",
		"text": "What the three departments may spend, taken from your money every month. More money improves the car faster, but each extra bit helps less. In debt, all work stops. You can change it at any time."},
	"share": {"group": "The car", "title": "Sharing the budget", "on": ["car"], "words": "aerodynamics|design|manufacturing|share",
		"text": "Aerodynamics finds grip, design finds power, and manufacturing improves cooling and reliability. What one gets, the others lose. The closer a rating is to the best in your series, the slower it grows."},

	# --- Drivers ---
	"overall": {"group": "Drivers", "title": "Overall", "on": ["drivers", "young"], "words": "overall",
		"text": "All five skills in one number, out of 100. Speed counts for the most."},
	"speed": {"group": "Drivers", "title": "Speed", "on": ["drivers", "young"], "words": "speed|fast",
		"text": "How quick the driver is over a lap when nothing gets in the way."},
	"tire_care": {"group": "Drivers", "title": "Tire care", "on": ["drivers", "young", "prep"], "words": "tire care|(easy|hard|gentle) on tires",
		"text": "How gently the driver treats tires. Good tire care means longer runs, so fewer stops become possible."},
	"racecraft": {"group": "Drivers", "title": "Racecraft", "on": ["drivers", "young", "prep", "debrief"], "words": "racecraft|hard to pass|good at passing|struggles to pass",
		"text": "Skill at passing, and at keeping others behind. It matters most when you start further back."},
	"wet_skill": {"group": "Drivers", "title": "Wet skill", "on": ["drivers", "young", "prep"], "words": "wet skill|in the rain",
		"text": "How well the driver copes with a wet track: quicker, and with fewer mistakes."},
	"nerve": {"group": "Drivers", "title": "Nerve", "on": ["drivers", "young", "prep"], "words": "nerve|under pressure|makes mistakes",
		"text": "Staying calm. A driver with good nerve makes fewer mistakes, above all with a rival close behind."},
	"trust": {"group": "Drivers", "title": "Trust", "words": "trust",
		"text": "How much the driver believes in you. Better results than expected raise it. Breakdowns, orders to give way and overruling them when they are right lower it. A driver who trusts you obeys orders more often and asks for less pay."},
	"training": {"group": "Drivers", "title": "Training", "on": ["drivers", "young", "base"], "words": "training|learn|learns|evenly|work on",
		"text": "Drivers improve a little every week, young ones fastest. Pick one skill and it grows faster while the others grow a bit slower. It is free, and you can change it any time."},
	"potential": {"group": "Drivers", "title": "How good they could become", "on": ["drivers", "young"], "words": "scouts|is possible|at their best|best years",
		"text": "Your scouts' guess at the driver's best ever rating. Young drivers can get close to it with time and racing. They stop improving in their early thirties, then slowly lose speed."},
	"talks": {"group": "Drivers", "title": "Contract talks", "on": ["drivers", "young", "home"], "words": "talks|offer|say yes|asks|asked",
		"text": "Offer what they ask and they accept. Offer less and they may refuse, and after a few refusals they stop talking for some weeks. Opening talks costs nothing."},
	"contract": {"group": "Drivers", "title": "Contracts", "on": ["drivers", "young", "staff", "home"], "words": "contract|deal|wage|\\d seasons?|more seasons?",
		"text": "How long someone is yours. When it ends, they can leave for another team. Longer deals keep good people, but ending one early costs money."},
	"number_one": {"group": "Drivers", "title": "Number one status", "on": ["drivers", "young"], "words": "number one",
		"text": "A promise that this driver comes first. They accept less pay, but ordering them to let your other car by then hurts their trust twice as much."},
	"fee": {"group": "Drivers", "title": "Paying their team", "on": ["drivers", "young"], "words": "to their team|takes the seat|paid now to",
		"text": "A driver under contract must be bought out of it, and so must a driver of yours who loses a seat early. You pay that once, on top of the wages."},
	"when_start": {"group": "Drivers", "title": "Race now or next season", "on": ["drivers", "young"], "words": "race now|next season|starting",
		"text": "Race now lists people who can take a seat straight away. Next season is for deals that begin when this season is over."},

	# --- The team ---
	"money": {"group": "The team", "title": "Your money", "words": "-?\\$[\\d.]+[kM]?",
		"text": "Wages, bills and sponsors are settled every month. Prizes come straight after a race. If the team stays deep in debt for six weeks in a row, you lose it."},
	"effect": {"group": "The team", "title": "Likely at season's end", "words": "season's end|money left after this",
		"text": "Where your money should be after the last race, with and without the choice you are looking at. It counts typical prizes, so good results leave you better off. Red means you would end in debt."},
	"loan": {"group": "The team", "title": "Loan", "on": ["money"], "words": "loan|borrow|repay",
		"text": "Money now, paid back a little each week with interest. Good for something that earns more than the loan costs. Risky if you are already losing money every week."},
	"sponsor": {"group": "The team", "title": "Sponsors and their goals", "on": ["sponsors", "home", "money", "debrief"], "words": "sponsors?|bonus|goals?|a month|main|left side|right side",
		"text": "A sponsor pays every month and sets a goal for each race, worth extra if you meet it. Some pay mostly by the month and ask for little. Others pay mostly for harder goals. A deal lasts for the season."},
	"on_paper": {"group": "The team", "title": "On paper", "words": "on paper|strength",
		"text": "Where your cars and drivers rank in your series before any racing. Luck and good decisions can beat it."},
	"race_engineer": {"group": "The team", "title": "Race engineer", "words": "race engineer|forecast skill",
		"text": "Predicts rain and tire life for you. A better one is more certain, so your decisions in the race are easier."},
	"engineer": {"group": "The team", "title": "Department engineers", "words": "(aerodynamics|design|manufacturing) engineer|leadership|technical",
		"text": "One runs each department. Leadership is how much money they can put to good use. Technical is how much they find with it. Each month brings a short list of names. Reject it and you wait for the next one."},
	"crew_chief": {"group": "The team", "title": "Crew chief", "words": "crew chief|pit crew",
		"text": "Runs the people who change your tires. A better one means faster stops and fewer that go wrong."},
	"department_buildings": {"group": "The team", "title": "Department buildings", "words": "wind tunnel|design studio|factory",
		"text": "The wind tunnel helps aerodynamics, the design studio helps design, and the factory helps manufacturing. A bigger one finds more with the same budget, and can make use of a larger one."},
	"simulator": {"group": "The team", "title": "Simulator", "words": "simulator",
		"text": "Drivers practice here between races, so they improve faster. It also helps your engineer's forecasts."},
	"academy": {"group": "The team", "title": "Driver academy", "words": "academy|young driver|young drivers",
		"text": "Finds and trains young drivers. They cost little, learn quickly, and can take a race seat when they are good enough. A patient way to a great driver."},
	"upkeep": {"group": "The team", "title": "Upkeep", "words": "upkeep|buildings",
		"text": "What a building costs to keep open, every season, for as long as you have it. Bigger buildings cost more."},

	"dilemma": {"group": "The team", "title": "Decisions between races", "on": ["mail"], "words": "trusts you|fans|costs money|brings in money",
		"text": "Every few weeks someone asks you something. Both answers cost you something, and the note under each says what. Leave it for two weeks and it settles itself, the way the second answer would."},

	# --- The season ---
	"week": {"group": "The season", "title": "Next week", "on": ["home", "car", "base", "calendar"], "words": "next week|race week|weeks?",
		"text": "Time only moves when you press the button. Each week the departments work and drivers train. Bills are settled every month. In a race week the button takes you to the track."},
	"series": {"group": "The season", "title": "The three series", "words": "foundry cup|meridian series|world title|series|round \\d+",
		"text": "You start in the Foundry Cup. Above it is the Meridian Series, and at the top the Redline World Title. Each step up has faster rivals and more money."},
	"promotion": {"group": "The season", "title": "Moving up and down", "words": "promotion|promoted|moves? up|drops?|title|invites? you|invited up|join them|stay here",
		"text": "The best two teams in a series are invited to the one above. You may say no, and the next team goes instead. The last two teams drop down. Nobody drops out of the lowest series, and in the top one the winner takes the title."},
	"own_team": {"group": "The team", "title": "A team of your own", "on": ["new_career"], "words": "create your team|championships?|what is it called",
		"text": "You choose the name, colors and badge. The team takes the place of the weakest one in the Foundry Cup, with its people and money, so expect a hard first season. None of these choices changes how fast the car is."},
	"popularity": {"group": "The team", "title": "Popularity", "on": ["popularity", "home", "results"], "words": "popularity|popular|likes you",
		"text": "How many people like your team, from 0 to 100%. It rises when you finish higher than expected and falls when you disappoint. Sponsors offer popular teams more, and drivers ask them for less pay. Some decisions in the mail change it too."},
	"goals": {"group": "The team", "title": "Sponsors' goals", "on": ["results", "round", "prep"], "words": "sponsors' goals|what sponsors want",
		"text": "Before each race every sponsor asks for one thing, such as finishing 8th or higher. Do it and they pay the extra sum. Miss it and nothing is taken away. Their monthly payments carry on either way."},
	"mail": {"group": "The season", "title": "Mail", "on": ["mail", "home"], "words": "mail|open talks|ask to wait|see offers|see staff|see drivers|set the budget|have a look|not now",
		"text": "News, and jobs that need you. A button takes you straight to the right place. Not now hides a job until next week. It never decides anything for you, and time does not pass while you read."},
	"events": {"group": "The season", "title": "Special events", "on": ["home", "mail", "calendar", "event", "prep", "money"], "words": "special events?|optional event|see the event|entry fee",
		"text": "Optional races in quiet weeks, a couple each season. Each changes one rule, costs a fee and pays its own prizes. They score no points, and skipping one costs you nothing."},
	"notebook": {"group": "The season", "title": "Notes on rivals", "on": ["standings"], "words": "your notes|tap a rival|how they race|know about you|races? against them",
		"text": "Each team has habits, such as stopping early or gambling on rain. Your notes fill in as you race them. They study you too: always stop at the same point and they will plan around it, so vary your stops."},
	"points": {"group": "The season", "title": "Points", "words": "points?|standings",
		"text": "The higher a car finishes, the more points it earns. A car that doesn't finish gets none. Both of your cars score for the team."},
	"rules": {"group": "The season", "title": "Rule changes", "words": "rules?|new rule|this season:",
		"text": "Every new season changes one rule about the cars, and teams that were strongest in that area lose the most. It is announced during the season before, so you can build for it."},
	"decided": {"group": "The season", "title": "What decided it", "on": ["debrief"], "words": "what decided it",
		"text": "The moments that mattered most. +2 means two places won, and a red number means places lost. Look for the ones you could have changed."},
	"what_if": {"group": "The season", "title": "If you had chosen differently", "on": ["debrief"], "words": "probably|would have|would|might have|likely",
		"text": "The same race run again with a different pit stop. Rivals might have acted differently, so it says what would probably have happened, not what certainly would."},
	"take_over": {"group": "The season", "title": "Taking over", "on": ["what_if"], "words": "take over from|you took over",
		"text": "Everything before that lap stays as it was. From there the calls are yours to make again. Moments start a lap early, so you have time to do something different."},
	"same_luck": {"group": "The season", "title": "The same weather and luck", "on": ["what_if"], "words": "same luck|better|worse|no change|this time|out either way",
		"text": "It rains when it did before, and make the same calls and you get the same race. So whatever comes out differently started with a call you changed."},
	"lines": {"group": "The season", "title": "The lines", "on": ["debrief", "home", "what_if"], "words": "1st",
		"text": "Your place over time. Higher is better. A sudden drop in a race is often a pit stop, and the line climbs back as the others stop too."},
	"tips": {"group": "The season", "title": "Tips for new players", "on": ["settings"], "words": "tips for new players",
		"text": "Short cards that explain your first week and first race while you make the real choices. Turn them off and on here. Turning them on starts them again from the beginning."},
	"slow": {"group": "The season", "title": "Slow down for decisions", "on": ["settings"], "words": "slow down for decisions",
		"text": "When your driver asks something, or you open Strategy or Setup, the race almost stops so you have time to think. Turn it off for a tougher game."},
}

static var _patterns := {}


## The topics for everything written inside a control, in the order it appears.
static func find(root: Node, screen_id: String) -> Array[String]:
	var found: Array[String] = []
	for words in _written(root):
		for id in explains(words, screen_id):
			if id not in found:
				found.append(id)
	return found


## The topics that explain these words on this screen.
static func explains(words: String, screen_id: String) -> Array[String]:
	var found: Array[String] = []
	if screen_id == "replay":
		screen_id = "race"  # The same screen, so the same words mean the same things.
	for id: String in TOPICS:
		var topic: Dictionary = TOPICS[id]
		if topic.has("on") and screen_id not in topic.on:
			continue
		if not _patterns.has(id):
			# (?<!\w) rather than \b, so a pattern may begin with a sign such as $ or +.
			_patterns[id] = RegEx.create_from_string("(?i)(?<!\\w)(?:%s)(?!\\w)" % topic.words)
		if _patterns[id].search(words) != null:
			found.append(id)
	return found


static func in_group(group: String) -> Array[String]:
	var found: Array[String] = []
	for id: String in TOPICS:
		if TOPICS[id].group == group:
			found.append(id)
	return found


static func _written(node: Node) -> Array[String]:
	var found: Array[String] = []
	if node is CanvasItem and not node.is_visible_in_tree():
		return found
	if node is Label and node.text != "":
		found.append(node.text)
	elif node is LineChart:
		# A chart draws its own words.
		found.append_array([node.top_label, node.bottom_label])
		for mark: Dictionary in node.marks:
			found.append(str(mark.text))
	for child in node.get_children():
		found.append_array(_written(child))
	return found
