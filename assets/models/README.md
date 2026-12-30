# 3D models

Everything here is made by the scripts in `tools/blender`, so change the script and rebuild, never the `.glb`:

    tools/blender/build.sh                     # everything
    tools/blender/build.sh track cinder_quay   # one track, from data/tracks/cinder_quay.json

**Rebuild a track's model whenever its data file changes shape.** A test fails if the two drift apart.

## Using them
- `CarModel` (`car_model.gd`): one car. Colors, tire, wheel spin, steering, braking glow, and wheels off for pit stops.
- `TrackModel` (`track_model.gd`): a whole track with pits and scenery. Team colors per garage, wetness, pit box positions, and loose pit pieces such as crew.

Units are meters, y is up and the front is -Z. A track model uses the same coordinates as its data file.

## Keeping it fast
- One material and one draw call per car. A shader tints it and turns the wheels.
- No real-time lights or shadows: shading and floodlight pools are baked into vertex colors, and one flat patch under each car draws its shadow, headlights and glow.
- Four car versions swap by distance (`materials/car_detail.gd`). Repeated scenery is drawn together.
- `tests/models` holds the triangle and draw call limits.

## Vertex data
Color RGB is the surface color in sRGB and alpha is glow. `UV.x` is the paint slot: 0 primary, 1 secondary, 2 ribbon, 3 fixed, 4 tire band. `UV2.x` is the wheel number. The road differs; see `materials/road.gdshader`.
