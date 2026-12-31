"""Sketches of every track. build_tracks.py turns these into data/tracks/*.json.

Map space is metres seen from above: x is east, y is north. Corners are listed
in driving order, and the start line sits on the straight that leads to corner 1.
"""


import math


def c(x, y, r, name, h=0.0, **more):
    """One corner: where the straights would meet, curve radius, name, height."""
    return {"at": (x, y), "r": r, "name": name, "h": h, **more}


def pit(side, before, after, limit, first=75, gap=18):
    """Pit lane beside the start straight, joining and leaving at distances from the line."""
    return {"side": side, "before_line_m": before, "after_line_m": after, "offset_m": 24,
            "speed_limit_kph": limit, "box_first_m": first, "box_gap_m": gap}


def weather(cold, hot, rain, changeable, light, heavy, error=1.0):
    return {"air_temp_c": [cold, hot], "rain_chance": rain, "changeability": changeable,
            "rain_intensity": [light, heavy], "forecast_error": error}


def track(id, name, place, series_ids, race_laps, blurb, title, problem, corners, *, overtaking, pit,
          line, demands, safety_car, surface, weather, setting, palette, marks,
          rotate=0, scale=1.0, width=14.0):
    """A full sketch from short arguments. Anything left out of demands or surface is normal (1.0).

    scale shrinks the whole drawing to the lap length the race needs. Corner radii shrink a little
    less than the rest, and never below 20 m, so slow corners still look like corners.
    """
    power = demands.pop("power", 0.5)
    normal = dict.fromkeys(("tire_wear", "tire_warmup", "fuel_use", "cooling", "reliability", "dirty_air"), 1.0)
    turn = math.radians(rotate)
    for v in corners:
        x, y = v["at"][0] * scale, v["at"][1] * scale
        v["r"] = max(20, v["r"] * scale * 1.15)
        v["h"] *= scale
        v["at"] = (x * math.cos(turn) - y * math.sin(turn), x * math.sin(turn) + y * math.cos(turn))
    return {
        "id": id, "name": name, "place": place, "blurb": blurb,
        "strategy": {"title": title, "problem": problem},
        "series_ids": series_ids, "race_laps": race_laps, "width_m": width,
        "line_to_first_corner_m": line, "corners": corners,
        "overtaking": [(number, before * scale, after, how) for number, before, after, how in overtaking],
        "pit": pit,
        "demands": {**normal, **demands, "power": power, "grip": round(1 - power, 3)},
        "safety_car_chance": safety_car,
        "surface": {"grip": 1.0, "evolution": 1.0, "wet_grip": 1.0, "drying_rate": 1.0, **surface},
        "weather": weather,
        "scenery": {"setting": setting, "palette": palette,
                    "landmarks": [{"name": n, "lap_share": at, "side": side, "offset_m": off}
                                  for n, at, side, off in marks]},
    }


TRACKS = [
    track(
        "cinder_quay", "Cinder Quay", "Port Arrel", ["foundry_cup", "meridian_series"], 12,
        "A night lap of a retired steel harbour, under the cranes and past the old furnace halls.",
        "One stop or two?",
        "One stop and two stops take almost the same time here. Choose the one that keeps your cars out of "
        "traffic, and be ready to switch when a rival commits first.",
        [c(490, 0, 34, "Gantry", 0), c(420, -220, 85, "Slipway", 1), c(690, -330, 26, "Crane Hook", 3),
         c(600, -640, 110, "Dry Dock", 1), c(270, -590, 22, "Weighbridge", 2), c(210, -290, 75, "Coke Yard", 7),
         c(-100, -240, 60, "Furnace", 10), c(-190, -600, 120, "Slag Bank", 5), c(-520, -560, 65, "Rail Spur", 2),
         c(-690, -230, 190, "Breakwater", 1), c(-590, 0, 40, "Harbour Light", 0)],
        overtaking=[(1, 320, 30, 0.7), (5, 230, 15, 0.45), (11, 300, 20, 0.5)],
        pit=pit("right", 215, 125, 80), rotate=0, line=175, scale=0.55,
        demands=dict(), safety_car=0.25, surface=dict(),
        weather=weather(12, 21, 0.25, 0.4, 0.2, 0.6),
        setting="industrial harbour at night", palette=["#0E1420", "#26364A", "#FF7A2F", "#FFC46B", "#5FB8C9"],
        marks=[("Row of dock cranes", 0.2, "left", 70), ("Old blast furnace", 0.49, "left", 60),
               ("Harbour lighthouse", 0.76, "left", 80)]),
    track(
        "harrow_stone", "Harrow Stone", "Vell Moor", ["foundry_cup", "meridian_series"], 13,
        "A bowl of coarse stone on a windy moor. The surface was never relaid, and it eats tires.",
        "Tires that never last",
        "The rough surface wears out every tire early. Extra stops cost less than limping on, so decide "
        "how many to make, and stop a lap before the drop rather than a lap after.",
        [c(520, 0, 75, "Moor Gate", 0), c(650, 270, 95, "Long Harrow", 8), c(420, 470, 45, "Cairn", 14),
         c(220, 230, 65, "The Sink", 6), c(10, 460, 80, "Wether", 13), c(-270, 330, 60, "Peat Cut", 10),
         c(-440, 560, 45, "Beacon", 16), c(-680, 430, 55, "Sheepfold", 10), c(-590, 0, 60, "Drystone", 0)],
        overtaking=[(1, 300, 20, 0.55), (3, 160, 20, 0.35), (8, 160, 20, 0.35)],
        pit=pit("left", 215, 125, 80), rotate=25, line=175, scale=0.58,
        demands=dict(tire_wear=1.65, tire_warmup=0.8, power=0.4),
        safety_car=0.2, surface=dict(grip=1.04, evolution=0.7, wet_grip=1.05, drying_rate=1.2),
        weather=weather(8, 16, 0.25, 0.4, 0.2, 0.5),
        setting="windswept moor with stone walls", palette=["#141A1C", "#3F4A43", "#8C8F7A", "#C9B98A", "#7FA0B5"],
        marks=[("Hilltop cairn", 0.33, "right", 70), ("Ruined sheepfold", 0.75, "right", 80)]),
    track(
        "lantern_row", "Lantern Row", "Sable Heights", ["meridian_series", "world_title"], 11,
        "Tight city blocks strung with paper lanterns. The walls are close and nobody lets you by.",
        "Nowhere to pass",
        "Overtaking is close to impossible, so places are won in qualifying and in the pit lane. Stop when "
        "it drops you into clear road, even if your tires have more to give.",
        [c(0, 330, 18, "Paper Lantern", 0), c(180, 330, 15, "Tea House", 0), c(180, 170, 15, "Umbrella", 1),
         c(410, 170, 20, "Silk Street", 3), c(410, 430, 16, "Clock Tower", 5), c(650, 430, 18, "Rooftop", 6),
         c(650, 40, 24, "Long Alley", 3), c(450, 40, 15, "Drum Bridge", 2), c(450, -170, 15, "Night Market", 1),
         c(260, -170, 15, "Noodle Bar", 1), c(260, -350, 18, "Tram Stop", 0), c(0, -350, 18, "Last Lantern", 0)],
        overtaking=[(1, 200, 10, 0.2), (7, 260, 10, 0.12)],
        pit=pit("right", 215, 125, 60), rotate=-12, line=175, scale=0.64, width=10.5,
        demands=dict(tire_wear=0.95, tire_warmup=1.15, cooling=1.15, dirty_air=1.35, power=0.35),
        safety_car=0.5, surface=dict(grip=0.94, evolution=1.5, wet_grip=0.9, drying_rate=0.9),
        weather=weather(19, 27, 0.2, 0.3, 0.2, 0.6),
        setting="dense old city strung with lanterns", palette=["#150F1E", "#3A2340", "#E8452F", "#FFB347", "#F7E3B5"],
        marks=[("Clock tower", 0.36, "left", 55), ("Night market canopy", 0.7, "left", 60)]),
    track(
        "longfall", "Longfall", "Tarn Verity", ["meridian_series", "world_title"], 11,
        "Two enormous straights beside a dam wall, joined by the hardest braking of the year.",
        "Fuel against speed",
        "Flat out most of the lap, so fuel runs low before tires do. Push early and you must save later, "
        "but a car tucked in behind another burns less.",
        [c(900, 0, 28, "Spillway", 0), c(870, -130, 42, "Turbine", 0), c(1260, -340, 60, "Dam Head", 4),
         c(1130, -590, 190, "Penstock", 8), c(-300, -800, 45, "Long Drop", 2), c(-430, -540, 38, "Sluice", 2),
         c(-790, -600, 55, "Causeway", 2), c(-1040, -290, 90, "Weir", 0), c(-980, 0, 48, "Pylon", 0)],
        overtaking=[(1, 500, 30, 0.8), (5, 500, 20, 0.75), (9, 180, 10, 0.3)],
        pit=pit("right", 215, 125, 80), rotate=15, line=175, scale=0.47, width=14,
        demands=dict(tire_wear=0.8, fuel_use=1.4, reliability=1.15, dirty_air=0.7, power=0.8),
        safety_car=0.25, surface=dict(grip=0.98),
        weather=weather(12, 22, 0.2, 0.4, 0.2, 0.6),
        setting="reservoir and giant dam", palette=["#0C1622", "#2B4257", "#7DA7BF", "#D8E4EA", "#F2A23A"],
        marks=[("Dam wall", 0.42, "left", 120), ("Turbine hall", 0.26, "left", 80)]),
    track(
        "mirewater", "Mirewater", "Low Sallow", ["foundry_cup", "meridian_series"], 13,
        "A causeway road looping a shallow lake, where showers drift in and leave again within minutes.",
        "Showers that come and go",
        "Rain is likely but rarely stays. Stop for wet tires and the road may be dry two laps later; stay out "
        "and you may lose far more. How sure is your engineer?",
        [c(430, 0, 65, "Reed Bend", 0), c(580, -270, 130, "Heron", 1), c(430, -530, 55, "Boathouse", 2),
         c(150, -430, 95, "Sallow", 4), c(-10, -680, 85, "Low Bridge", 1), c(-370, -700, 65, "Eel Trap", 1),
         c(-420, -380, 120, "Bulrush", 3), c(-710, -260, 55, "Ferry Steps", 1), c(-620, 0, 75, "Causeway End", 0)],
        overtaking=[(1, 260, 20, 0.5), (3, 160, 15, 0.35), (8, 160, 20, 0.4)],
        pit=pit("right", 215, 125, 80), rotate=-30, line=175, scale=0.62,
        demands=dict(tire_wear=0.95, power=0.45),
        safety_car=0.3, surface=dict(wet_grip=0.95, drying_rate=1.5),
        weather=weather(10, 17, 0.65, 0.95, 0.3, 0.8, error=1.3),
        setting="misty lake and reed beds", palette=["#101B1D", "#2F4A46", "#7C9A7E", "#C8D3BE", "#E9A04C"],
        marks=[("Old boathouse", 0.28, "left", 70), ("Reed-cutter's windmill", 0.62, "left", 80)]),
    track(
        "ember_flats", "Ember Flats", "Qasira Basin", ["meridian_series", "world_title"], 12,
        "A wide ribbon across a salt desert that stays hot long after sunset.",
        "Too hot to follow",
        "Sitting close behind another car cooks your engine and your tires. Push and pass quickly, or drop "
        "back, cool down and pass in the pits.",
        [c(-610, 0, 65, "Salt Gate", 0), c(-650, -270, 50, "Dune Foot", 2), c(-330, -350, 45, "Kiln", 3),
         c(-410, -640, 65, "Dry Well", 1), c(0, -800, 260, "The Pan", 0), c(440, -670, 85, "Mirage", 2),
         c(340, -380, 75, "Scorch", 4), c(680, -260, 65, "Caravan", 2), c(630, 0, 60, "Last Shade", 0)],
        overtaking=[(1, 380, 25, 0.6), (4, 170, 20, 0.35), (6, 220, 20, 0.35)],
        pit=pit("left", 215, 125, 80), rotate=8, line=175, scale=0.61, width=15,
        demands=dict(tire_wear=1.15, tire_warmup=0.7, cooling=1.7, reliability=1.25, dirty_air=1.5),
        safety_car=0.15, surface=dict(evolution=1.3, wet_grip=0.8, drying_rate=2.0),
        weather=weather(31, 41, 0.02, 0.1, 0.1, 0.3, error=0.6),
        setting="salt desert under stars", palette=["#1A1220", "#5B2E3A", "#E0683C", "#F6C28B", "#FFF1D6"],
        marks=[("Salt works", 0.45, "right", 90), ("Signal mast", 0.82, "right", 70)]),
    track(
        "hollin_cut", "Hollin Cut", "Greave Gorge", ["foundry_cup", "world_title"], 12,
        "A thin loop down one wall of a gorge and back up the other, with a pit lane that goes on forever.",
        "The expensive pit stop",
        "The pit lane is long and slow, so every stop hurts. Nursing one set of tires to the end is tempting, "
        "and a safety car makes a stop suddenly cheap.",
        [c(900, 0, 38, "Gorge Head", 0), c(870, -190, 34, "Undercliff", 2), c(440, -130, 170, "Hollin Bend", 8),
         c(120, -300, 180, "Waterfall", 13), c(-260, -190, 150, "Rope Bridge", 11), c(-560, -360, 70, "Miner's Step", 6),
         c(-830, -300, 45, "Tail Race", 2), c(-850, 0, 45, "Tunnel Mouth", 0)],
        overtaking=[(1, 480, 25, 0.65), (7, 150, 15, 0.3)],
        pit=pit("right", 370, 230, 60, first=230), rotate=40, line=330, scale=0.56, width=12.5,
        demands=dict(tire_wear=0.9, power=0.55),
        safety_car=0.35, surface=dict(evolution=1.1, drying_rate=0.8),
        weather=weather(9, 17, 0.3, 0.5, 0.2, 0.7),
        setting="deep river gorge", palette=["#0F1816", "#2C4238", "#6E8B6A", "#B9C4A0", "#F0B45A"],
        marks=[("Rope bridge", 0.71, "left", 60), ("Waterfall", 0.6, "left", 70)]),
    track(
        "thimble_ring", "Thimble Ring", "Bobbin Hill", ["foundry_cup"], 14,
        "The shortest lap of the year, wrapped around an old mill village. Traffic is everywhere.",
        "Lapped cars everywhere",
        "Laps are short, stops are quick and slow cars are always in the way. Extra stops are cheap, but the "
        "gap you rejoin in closes within seconds.",
        [c(330, 0, 30, "Bobbin", 0), c(350, -210, 42, "Shuttle", 2), c(140, -180, 30, "Loom", 4),
         c(100, -370, 48, "Mill Race", 1), c(-200, -360, 32, "Needle", 2), c(-180, -180, 36, "Spindle", 4),
         c(-390, -190, 32, "Dye Works", 2), c(-400, 0, 30, "Thimble", 0)],
        overtaking=[(1, 260, 15, 0.55), (4, 90, 10, 0.25)],
        pit=pit("right", 215, 125, 80), line=175, scale=0.82, width=13,
        demands=dict(tire_wear=1.15, tire_warmup=0.8, fuel_use=0.9, power=0.45),
        safety_car=0.3, surface=dict(),
        weather=weather(11, 19, 0.25, 0.4, 0.2, 0.5),
        setting="mill village on a hill", palette=["#17141C", "#4A3B45", "#B5654A", "#E9C48A", "#8FB7A8"],
        marks=[("Mill chimney", 0.6, "left", 60), ("Water wheel", 0.42, "left", 60)]),
    track(
        "narrowgate", "Narrowgate", "Castle Orrin", ["meridian_series", "world_title"], 11,
        "Cobbled lanes inside a walled hill town. Someone always finds a wall.",
        "Waiting for the safety car",
        "Crashes are likely and the safety car makes a stop nearly free. Stop early and you may miss it; wait "
        "too long on worn tires and you may be the one who brings it out.",
        [c(430, 0, 22, "Drawbridge", 0), c(450, 190, 17, "Smith's Lane", 3), c(270, 210, 18, "Well Yard", 5),
         c(300, 460, 24, "North Gate", 9), c(30, 490, 26, "Bell Steps", 12), c(0, 260, 16, "Chapel", 10),
         c(-210, 230, 17, "Cloister", 11), c(-230, 490, 20, "Keep", 14), c(-460, 470, 28, "Ramparts", 11),
         c(-480, 220, 100, "Moat Walk", 5), c(-410, 0, 24, "Portcullis", 0)],
        overtaking=[(1, 260, 10, 0.35), (4, 140, 10, 0.2)],
        pit=pit("left", 215, 125, 60), rotate=-20, line=175, scale=0.65, width=10.5,
        demands=dict(tire_wear=0.95, reliability=1.1, dirty_air=1.15, power=0.4),
        safety_car=0.75, surface=dict(grip=0.95, evolution=1.3, wet_grip=0.85, drying_rate=0.9),
        weather=weather(13, 21, 0.25, 0.4, 0.2, 0.6),
        setting="walled hill town of pale stone", palette=["#16161F", "#45465A", "#A89F8C", "#E3D5B0", "#C8403C"],
        marks=[("Castle keep", 0.67, "right", 60), ("Bell tower", 0.47, "right", 55)]),
    track(
        "saffron_wells", "Saffron Wells", "Dustmere", ["foundry_cup", "world_title"], 11,
        "A little-used road through spice fields. It starts the weekend covered in dust and ends it fast.",
        "A road that keeps getting faster",
        "The dusty surface gains grip with every lap raced on it. Qualify late, and save your quickest tires "
        "for the end of the race, when the road can use them.",
        [c(560, 0, 55, "Well Head", 0), c(490, -310, 160, "Saffron", 2), c(840, -500, 32, "Threshing Floor", 4),
         c(500, -800, 130, "Granary", 3), c(60, -680, 60, "Ox Cart", 1), c(90, -340, 38, "Dovecote", 3),
         c(-270, -300, 55, "Dust Bowl", 2), c(-340, -660, 65, "Mule Track", 0), c(-680, -590, 75, "Winnow", 1),
         c(-650, 0, 65, "Cistern", 0)],
        overtaking=[(1, 340, 20, 0.6), (3, 220, 15, 0.45), (6, 180, 15, 0.35)],
        pit=pit("right", 215, 125, 80), rotate=55, line=175, scale=0.54,
        demands=dict(tire_wear=1.05, tire_warmup=1.1, power=0.5),
        safety_car=0.25, surface=dict(grip=0.9, evolution=2.2, wet_grip=0.85, drying_rate=1.3),
        weather=weather(22, 32, 0.08, 0.2, 0.1, 0.4, error=0.8),
        setting="spice fields and mud-brick towers", palette=["#1B1410", "#5A3A22", "#D98E2B", "#F5CF6E", "#7A4E7E"],
        marks=[("Dovecote tower", 0.52, "right", 60), ("Granary domes", 0.32, "left", 90)]),
    track(
        "highglass_pass", "Highglass Pass", "Mount Isen", ["meridian_series", "world_title"], 12,
        "Switchbacks climb to a frozen lake and plunge back down. The air is thin and the road is cold.",
        "Cold tires",
        "New tires take laps to warm up, so stopping early to jump a rival fails here. Stay out on warm tires "
        "while they struggle, then stop later.",
        [c(470, 0, 48, "Snow Gate", 6), c(560, -440, 65, "Avalanche Shed", 14), c(170, -520, 32, "First Step", 24),
         c(110, -180, 26, "Second Step", 37), c(-60, -540, 32, "Third Step", 50), c(-180, -180, 26, "Icefall", 58),
         c(-460, -540, 55, "Glass Lake", 38), c(-560, 0, 52, "Lodge", 6)],
        overtaking=[(1, 280, 20, 0.5), (8, 200, 20, 0.45), (2, 180, 20, 0.3)],
        pit=pit("right", 215, 125, 80), rotate=-8, line=175, scale=0.6, width=12.5,
        demands=dict(tire_wear=0.85, tire_warmup=2.0, fuel_use=1.1, cooling=0.8, power=0.6),
        safety_car=0.3, surface=dict(grip=0.95, evolution=1.2, wet_grip=0.9, drying_rate=0.7),
        weather=weather(-3, 6, 0.2, 0.6, 0.1, 0.5, error=1.2),
        setting="snowy mountain pass", palette=["#0B1524", "#2C4A6B", "#9CC3DC", "#EEF6FA", "#FF9A56"],
        marks=[("Mountain lodge", 0.86, "left", 80), ("Frozen lake", 0.74, "left", 100)]),
    track(
        "fernhollow", "Fernhollow", "Oldwick Forest", ["foundry_cup", "meridian_series", "world_title"], 12,
        "Flowing curves under giant trees. When it rains here, the road stays wet for a long time.",
        "Choosing the moment to go dry",
        "Rain is slow to clear under the trees. The race turns on the exact lap you swap wet tires for dry "
        "ones: too early and you slide, too late and everyone else is gone.",
        [c(460, 0, 60, "Fern Gate", 0), c(590, 280, 80, "Badger", 5), c(340, 350, 90, "Mossbank", 8),
         c(230, 590, 70, "Owl Hollow", 12), c(-50, 610, 80, "Fallen Oak", 14), c(-120, 360, 70, "Toadstool", 9),
         c(-370, 320, 85, "Bracken", 7), c(-460, 570, 70, "Woodcutter", 11), c(-740, 520, 70, "Deer Leap", 7),
         c(-660, 0, 70, "Clearing", 0)],
        overtaking=[(1, 300, 20, 0.5), (10, 240, 20, 0.4)],
        pit=pit("left", 215, 125, 80), rotate=100, line=175, scale=0.6, width=12.5,
        demands=dict(tire_wear=0.95, tire_warmup=1.15, dirty_air=1.15, power=0.4),
        safety_car=0.35, surface=dict(evolution=1.1, wet_grip=0.95, drying_rate=0.4),
        weather=weather(9, 16, 0.5, 0.45, 0.4, 0.9),
        setting="ancient forest", palette=["#0B1510", "#1F3B2A", "#4F7A4A", "#A9C77A", "#FFD27A"],
        marks=[("Fallen giant oak", 0.45, "right", 60), ("Woodcutter's hut", 0.68, "right", 60)]),
    track(
        "stannick_quarry", "Stannick Quarry", "Stannick", ["foundry_cup", "world_title"], 11,
        "Bumps, dust and a plunge to the bottom of an open pit. Only tough cars finish.",
        "Will the car last?",
        "The bumps shake cars apart. Back off and you lose places but reach the flag; push and you gamble on "
        "parts holding together. A car with poor reliability is a real risk here.",
        [c(400, 0, 32, "Tipping Point", 0), c(440, -200, 38, "Haul Road", -5), c(670, -290, 30, "Blast Wall", -11),
         c(600, -580, 55, "Drill Bench", -20), c(310, -510, 42, "Crusher", -26), c(190, -710, 48, "Sump", -31),
         c(-140, -670, 32, "Pit Floor", -29), c(-100, -350, 34, "Conveyor", -18), c(-420, -300, 60, "Spoil Heap", -8),
         c(-440, 0, 38, "Weigh House", 0)],
        overtaking=[(1, 280, 15, 0.5), (4, 180, 15, 0.4), (7, 180, 15, 0.35)],
        pit=pit("right", 215, 125, 80), rotate=-50, line=175, scale=0.64, width=13,
        demands=dict(tire_wear=1.15, cooling=1.2, reliability=1.9),
        safety_car=0.4, surface=dict(grip=0.96, evolution=1.5, drying_rate=0.9),
        weather=weather(12, 22, 0.2, 0.3, 0.2, 0.6),
        setting="floodlit open quarry", palette=["#14130F", "#4B4336", "#A08A62", "#E6CFA0", "#FFB02E"],
        marks=[("Rock crusher", 0.47, "left", 60), ("Giant excavator", 0.33, "left", 80)]),
    track(
        "kestrel_downs", "Kestrel Downs", "Albrey", ["meridian_series", "world_title"], 12,
        "Sweeping bends over open chalk hills, taken at speeds that make drivers hold their breath.",
        "Bravery costs tires",
        "The long fast bends punish tires whenever a driver pushes. Choose your moments: a few hard laps "
        "around a pit stop are worth it, and a whole race of them is not.",
        [c(660, 0, 115, "Windsock", 0), c(760, -370, 180, "Skylark", 8), c(1090, -540, 110, "Chalk Face", 14),
         c(930, -900, 185, "Kestrel", 10), c(460, -830, 210, "Barrow", 16), c(150, -1060, 160, "Hollow Way", 6),
         c(-280, -990, 160, "Dew Pond", 4), c(-320, -580, 180, "Long Barrow", 12), c(-700, -440, 135, "Hedgerow", 6),
         c(-680, 0, 115, "Grandstand", 0)],
        overtaking=[(1, 340, 40, 0.4), (3, 200, 30, 0.3), (9, 180, 30, 0.3)],
        pit=pit("right", 215, 125, 80), rotate=18, line=175, scale=0.54, width=14.5,
        demands=dict(tire_wear=1.35, fuel_use=1.1, dirty_air=1.25, power=0.4),
        safety_car=0.2, surface=dict(grip=1.05, evolution=0.9, drying_rate=1.2),
        weather=weather(12, 22, 0.3, 0.6, 0.2, 0.6),
        setting="open chalk hills", palette=["#0F1A1F", "#3B5D4A", "#9DB878", "#F0EAD2", "#5FA8D8"],
        marks=[("Chalk hill figure", 0.3, "left", 110), ("Row of windmills", 0.62, "left", 100)]),
    track(
        "swiftwater_mile", "Swiftwater Mile", "Cobalt Bay", ["world_title"], 11,
        "Two huge seafront straights where nobody leads for long.",
        "Leading is a mistake",
        "The car behind gets a tow and passes easily, so track position is worth little. Let others lead, "
        "spare your tires, and make sure you are quickest over the last three laps.",
        [c(900, 0, 95, "Pier Head", 0, bank=7.0), c(930, -400, 95, "Boardwalk", 0, bank=7.0), c(-100, -420, 42, "Lido", 2),
         c(-170, -640, 48, "Arcade", 3), c(-480, -680, 55, "Bandstand", 3), c(-540, -420, 48, "Ice Cream Parlour", 2),
         c(-920, -400, 85, "Seawall", 0, bank=5.0), c(-920, 0, 85, "Sandbar", 0, bank=5.0)],
        overtaking=[(1, 600, 60, 0.95), (3, 500, 20, 0.9), (7, 200, 30, 0.5)],
        pit=pit("right", 215, 125, 80), rotate=-15, line=175, scale=0.56, width=16,
        demands=dict(tire_wear=1.05, fuel_use=1.15, reliability=1.1, dirty_air=0.4, power=0.75),
        safety_car=0.35, surface=dict(),
        weather=weather(17, 26, 0.2, 0.6, 0.2, 0.7),
        setting="neon seafront", palette=["#0A1030", "#1F3C88", "#21D4FD", "#FF4F9A", "#FFE66D"],
        marks=[("Big wheel", 0.25, "left", 90), ("Pier", 0.98, "left", 90)]),
    track(
        "aurel_crown", "Aurel Crown", "Aurel", ["world_title"], 9,
        "The final. A long lap over five hills around the capital, starting at dusk and ending in the dark.",
        "Few laps, big consequences",
        "The lap is so long that a stop one lap late costs a fortune, and rain can hit before you get back "
        "to the pits. The road cools as night falls, so tires that suit the start may not suit the end.",
        [c(920, 0, 65, "Royal Mile", 0), c(1100, 780, 36, "East Jewel", 26), c(680, 390, 80, "Velvet", 12),
         c(440, 900, 40, "Sceptre", 34), c(180, 430, 85, "Orb", 16), c(-60, 1000, 40, "High Jewel", 44),
         c(-290, 450, 85, "Ermine", 18), c(-560, 900, 40, "Regent", 34), c(-800, 420, 70, "Coronet", 14),
         c(-1150, 720, 38, "West Jewel", 20), c(-980, 0, 65, "Palace Gate", 0)],
        overtaking=[(1, 480, 25, 0.6), (2, 320, 20, 0.5), (11, 320, 20, 0.45)],
        pit=pit("left", 215, 125, 80), rotate=0, line=175, scale=0.44, width=14,
        demands=dict(tire_wear=1.1, tire_warmup=1.2, fuel_use=1.05, reliability=1.1, power=0.5),
        safety_car=0.35, surface=dict(evolution=1.2, drying_rate=0.9),
        weather=weather(11, 23, 0.35, 0.6, 0.2, 0.8, error=1.1),
        setting="hillside capital at dusk", palette=["#140F24", "#4B2E63", "#C9A227", "#F6E3A1", "#E2574C"],
        marks=[("Palace dome", 0.55, "right", 90), ("Triumphal arch", 0.95, "right", 80)]),
]
