"""Sketches of every track. build_tracks.py turns these into data/tracks/*.json.

Map space is metres seen from above: x is east, y is north. Corners are listed
in driving order, and the start line sits on the straight that leads to corner 1.
"""


def c(x, y, r, name, h=0.0, **more):
    """One corner: where the straights would meet, curve radius, name, height."""
    return {"at": (x, y), "r": r, "name": name, "h": h, **more}


TRACKS = [
    {
        "id": "cinder_quay",
        "name": "Cinder Quay",
        "place": "Port Arrel",
        "blurb": "A night lap of a retired steel harbour, under the cranes and past the old furnace halls.",
        "strategy": {
            "title": "One stop or two?",
            "problem": "One stop and two stops take almost the same time here. Choose the one that keeps "
                       "your cars out of traffic, and be ready to switch when a rival commits first.",
        },
        "series_ids": ["foundry_cup", "meridian_series"],
        "race_laps": 16,
        "width_m": 14.0,
        "line_to_first_corner_m": 260,
        "corners": [
            c(490, 0, 34, "Gantry", 0),
            c(420, -220, 85, "Slipway", 1),
            c(690, -330, 26, "Crane Hook", 3),
            c(600, -640, 110, "Dry Dock", 1),
            c(270, -590, 22, "Weighbridge", 2),
            c(210, -290, 75, "Coke Yard", 7),
            c(-100, -240, 60, "Furnace", 10),
            c(-190, -600, 120, "Slag Bank", 5),
            c(-520, -560, 65, "Rail Spur", 2),
            c(-690, -230, 190, "Breakwater", 1),
            c(-590, 0, 40, "Harbour Light", 0),
        ],
        "overtaking": [(1, 320, 30, 0.7), (5, 230, 15, 0.45), (11, 300, 20, 0.5)],
        "pit": {"side": "right", "before_line_m": 360, "after_line_m": 190, "offset_m": 24,
                "speed_limit_kph": 80, "box_first_m": 130, "box_gap_m": 20},
        "demands": {"tire_wear": 1.0, "tire_warmup": 1.0, "fuel_use": 1.0, "cooling": 1.0,
                    "reliability": 1.0, "dirty_air": 1.0, "power": 0.5, "grip": 0.5},
        "safety_car_chance": 0.25,
        "surface": {"grip": 1.0, "evolution": 1.0, "wet_grip": 1.0, "drying_rate": 1.0},
        "weather": {"air_temp_c": [12, 21], "rain_chance": 0.25, "changeability": 0.4,
                    "rain_intensity": [0.2, 0.6], "forecast_error": 1.0},
        "scenery": {
            "setting": "industrial harbour at night",
            "palette": ["#0E1420", "#26364A", "#FF7A2F", "#FFC46B", "#5FB8C9"],
            "landmarks": [
                {"name": "Row of dock cranes", "at_m": 640, "side": "left", "offset_m": 70},
                {"name": "Old blast furnace", "at_m": 1900, "side": "left", "offset_m": 90},
                {"name": "Harbour lighthouse", "at_m": 2950, "side": "left", "offset_m": 80},
            ],
        },
    },
]
