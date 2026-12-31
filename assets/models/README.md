# 3D models

Everything here is made by the scripts in `tools/blender`, so change the script and rebuild, never the `.glb`:

    tools/blender/build.sh                     # everything
    tools/blender/build.sh track cinder_quay   # one track, from data/tracks/cinder_quay.json

**Rebuild a track's model whenever its data file changes shape.** A test fails if the two drift apart.

## Using them
- `CarModel` (`car_model.gd`): one car. Colors, tire, wheel spin, steering, braking glow, and wheels off for pit stops.
- `TrackModel` (`track_model.gd`): a whole track with pits and scenery. Team colors per garage, wetness, pit box positions, and loose pit pieces such as crew.

Units are meters, y is up and the front is -Z. A track model uses the same coordinates as its data file.

## Adding a track
1. Write `tools/blender/tracks/<id>.py`. Every name in it is optional:
   - `VERGE` (color beside the road), `WATER` (True adds water where there is no land), `GROUND` (two colors to blend; default is the first two of the data's `palette`)
   - With water: `SHORE` (`"bank"` for a plain edge, the default, or `"quay"` for a lit harbor wall) and `BOATS`, how many barges, default 0
   - `FILLER = ((piece, weight), ...)`, scattered over the land, and `FILLER_COUNT`, default 46
   - `PIECES = {"oak": (make_function, radius_m)}`: scenery only this track uses. Each function returns a `MeshBuilder`.
   - `LIT = ("hut", ...)`: which of your pieces light the ground around them. Default none.
   - `LANDMARKS = {"Name in the track data": "piece"}`
   - `ground_height(builder, x, z, clear, h)` returns the new height; `clear` is meters past the barrier
   - `ground_colour(builder, x, z, colour)` returns the color of one ground cell, as red, green and blue from 0 to 1
   - `is_land(builder, x, z, dist, inside)` returns True for land; only asked when `WATER` is True. Landmarks always get land under them.
   - `extras(builder)`: runs before the filler is scattered, for anything placed by hand, with `builder.put(piece, x, z, facing)`, which stands it on the ground
2. Run `tools/blender/build.sh track <id>`. It writes `tracks/<id>.glb`, and `scenery/<id>.glb` for `PIECES`.
3. Copy `tracks/cinder_quay.glb.import` for each new file, change the names in it and delete its `uid`, `path` and `dest_files` lines. Then run `tools/import.sh`. The track tests cover every track that has a model.
4. Add its daytime ground and kerb colors to `LOOKS` in `view/daylight.gd`, for the view from above.
5. Copy `tests/screens/models_track.tscn` with your `track_id`, to photograph it.

`tools/blender/tracks/parts.py` has helpers for these files: trees, boulders, cottages, field walls, and scattering pieces beside the road. Keep the whole track under the limits in `tests/models`.

Pieces that several tracks share go in `build_scenery.py`. Domes, roofs and lit rings for your own pieces are in `rl_shapes.py`. Houses, trees, rocks and hills are in `rl_places.py`, with `line_road` and `scatter` to place pieces along the barriers or on level ground. A piece stands on the ground at the origin with its front toward +Y in Blender.

## Keeping it fast
- One material and one draw call per car. A shader tints it and turns the wheels.
- No real-time lights or shadows: shading and floodlight pools are baked into vertex colors, and one flat patch under each car draws its shadow, headlights and glow.
- Four car versions swap by distance (`materials/car_detail.gd`). Repeated scenery is drawn together.
- `tests/models` holds the triangle and draw call limits.

## Vertex data
The view from above draws these models with its own day materials, chosen by piece name (`ground_`, `edge_`) and material in `view/daylight.gd`.

Color RGB is the surface color in sRGB and alpha is glow. `UV.x` is the paint slot: 0 primary, 1 secondary, 2 ribbon, 3 fixed, 4 tire band. `UV2.x` is the wheel number. The road differs; see `materials/road.gdshader`.
