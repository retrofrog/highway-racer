# Working on Highway Racer

Made with Godot 4.8 and Blender 5.3. To edit: run `Play.cmd -e`, or import this folder in Godot.

## Making the .exe
    godot_console --headless --path . --export-release Windows

Needs the Godot 4.8 export templates (Editor > Manage Export Templates). The game appears in `build/Highway Racer/`.

## Changing the game
- `scripts/ui.gd`: colours, typeface and shapes shared by every screen
- `scripts/hud.gd`, `game_menu.gd`, `career_menu.gd`, `sound_menu.gd`: the screens. Map pictures come from `tests/make_map_pictures.gd`
- `scripts/cars.gd`: cars and their numbers. Run `tests/balance.gd` after changing one
- The edge of the world: beside the road lie 14 m of dirt (`Route.DIRT`) and then 30 m of rough land (`Route.ROUGH`) that slows a car to about 45 km/h (`bog` in `scripts/player_car.gd`). Nothing invisible stops you there: trees, rocks and houses are solid (`SOLID` in `scripts/highway.gd`), and where the land ends or the sea begins the game puts the car back on the asphalt (`_meet_land` in `scripts/game.gd`). Fences, bridge rails and tunnel walls stand exactly where they are drawn and stop a car from both sides (`room_at` in `scripts/route.gd`): the ground is open right up to them, driving into the end of one is a crash, and the feet of a gate over the road are solid (`_find_feet` in `scripts/highway.gd`)
- How the car feels, in `scripts/player_car.gd`: sideways force builds up like a mass on a spring (`TYRE_LAG`, `SETTLE`, `MASS_FEEL`), braking and power take grip from turning (`BRAKE_TURN`, `POWER_TURN`), the tail steps out under load (`SLIP`), the body rolls, pitches and heaves more in a heavy car (`ROLL`), and a hard landing costs speed (`LANDING_COST`). Full lock is all the tyres have, never more. `steer_for` is the driver used by tests and measurements, so keep it in step
- Hills: `hills` per map in `data/maps.json` is the steepest slope, and `blender/make_track.py` keeps crests round enough to see over and to keep the wheels on the road. The land between both roads is `Route.mid_height` and the same formula in `shaders/field.gdshader`: its mounds throw a fast car into the air (`_fly` in `scripts/player_car.gd`)
- Traffic density is `spacing()` and `_wave()` in `scripts/traffic.gd`. `TOP_END` in `scripts/player_car.gd` decides how quickly a car covers the last fifth to its top speed. After changing either one, measure the maps again with a bold driver in light traffic and set `gold` in `data/maps.json` to 97% of the average time
- `data/maps.json`: everything about a map: its track, colours, woods, traffic, lorries, and gold time
- `scripts/career.gd`: your times, medals and choices
- `scripts/achievements.gd`: what there is to earn, and how much of it
- `scripts/hints.gd`: the tips in the first drives; `scripts/middle.gd`: the bushes between both roads
- `scripts/wind.gd`: the air rushing past in the driver's seat
- `scripts/scenery.gd`: time of day and weather per map. A sky in `THEMES` may have `"weather": [kind, strength]`, `"banks"` (fog that comes and goes) and `"lightning"`
- `scripts/weather.gd` and `shaders/weather.gdshader`: what falls through the air (`KINDS`: rain, snow, ash, sand, petals, leaves). One cloud of specks stays in a box round the car and wraps, so the air is equally full at any speed. Nothing is drawn inside the car or inside a tunnel. Weather must never change grip or speed: best times and ghosts are shared by all skies
- `scripts/windscreen.gd` and `shaders/windscreen.gdshader`: the glass in front of the driver. Drops and flakes land, run up the glass with the wind, and one large wiper drawn in the shader clears the whole glass (its arm slides out towards the corners; `Windscreen.reach()` mirrors the shader). The water is a height field whose slope bends the view; water is only there if it came after the blade last passed. The door windows use the same shader without a wiper
- `blender/cockpit.py` and `scripts/cockpit.gd`: the interior and the driver you look down on. Hands, arms, torso, thighs, shins, shoes and pedals are parts of their own: the hands hold the rim and turn with it (`WHEEL_LOCK`), arms and legs are solved from the hands and feet (`_reach`, `_stand`), the thumbs lie across the rim towards the spokes, and the left hand and foot go to the gear lever and the clutch just before a change (`_change_gear`). The gloves never pass through anything. Each glove has shapes of its own (blend shapes `Open1` to `Open5` for the fingers, `ThumbOut`, `ThumbOver` and `ThumbDown` for the thumb, made in `blender/cockpit.py`) and `_shape_hand` blends between them: for nitro and the horn the hand rolls a little round the rim and the thumb stretches to the button at the end of the spoke (`NITRO`, `HORN`); for a gear the fingers open, the hand moves off the rim, comes straight down on the knob and closes as far as that car's knob lets it. `blender/cockpit.py` measures all of this on the meshes for every car and writes `data/cockpit.json` (how far the fingers close on each knob and rim, how far each button goes in under the thumb), so run it again after changing a wheel, a knob or a glove. The test group `hands` in `tests/run_tests.gd` counts the edges of the gloves that go through the wheel, the buttons or the lever in the game itself: it must stay at zero. `blender/driver.py` and `scripts/driver_figure.gd`: the driver seen from outside, who follows the same wheel angle
- `scripts/replay.gd`: the replay and its cameras; `scripts/ghost.gd`: recording, sharing and playing back your fastest drive; `scripts/race.gd` and `racer.gd`: the ghost or the other player on the road
- `scripts/split_screen.gd`: two players; `scripts/seat.gd`: the controls of one of them
- `scripts/player_car.gd`: engine, brakes, tyre and steering model
- `scripts/traffic.gd`: how much traffic (`spacing`), who is on the road (`KINDS`), how fast each lane goes (`_likes`) and how drivers behave (`TEMPER`); `traffic` in `data/maps.json` makes one map busier
- `scripts/oncoming_traffic.gd`: the other direction
- `scripts/route.gd`: everything about the road: bends, lanes, widths and heights; `scripts/highway.gd` and `shaders/road.gdshaderinc` draw it
- `blender/music.py`: the songs, written as notes and chords; `scripts/music.gd`: when the second layer comes in
- `scripts/game_audio.gd`: sound mix. The engine is four loops per car, two of them blended at a time and pitched to the revs. Wind, road and weather are stereo loops that are silent and paused until needed: rain falling and rain on the car, snow, sand, a wet road. Tunnels switch on an echo on the engine and effects buses. The wiper, exhaust pops, spray from passing cars and thunder (close or far) are single clips.
- `scripts/motion_blur.gd`: `EXPOSURE` sets how strong the blur is
- `scripts/game.gd`: flow of a run, crashes, checkpoints, results

## Adding a map
Add an entry to `data/maps.json`: `track` (length, sharpest bend, how much it bends, hills, seed, viaducts), `biome` (colours of land and mountains, the shape of the land, what grows there) and a landmark from `blender/biomes.py`. Then:

    blender -b --factory-startup -P blender/make_track.py

It tells how far you can see over every crest. Times of day and skies are `THEMES` in `scripts/scenery.gd`. A map also needs a song (a function in `blender/music.py` and its name in `SONGS` in `scripts/music.gd`) and a picture (`tests/make_map_pictures.gd`).

## Rebuilding the art
    blender -b --factory-startup -P blender/biomes.py
    blender -b --factory-startup -P blender/far_cars.py          (after cars.py: the light versions for far away)
    blender -b --factory-startup -P blender/cars.py -- gt hyper hachi sedan suv sport van truck bus pickup angkot motorbike hatch mpv dcab taxi boxvan dumptruck tanker
    blender -b --factory-startup -P blender/cockpit.py
    blender -b --factory-startup -P blender/driver.py
    blender -b --factory-startup -P blender/props.py
    blender -b --factory-startup -P blender/walls.py             (the wall or fence of each map, and where they stand: `_find_dirt` in scripts/route.gd)
    blender -b --factory-startup -P blender/textures.py
    blender -b --factory-startup -P blender/sounds.py
    blender -b --factory-startup -P blender/music.py -- menu sakura savanna lavender salt canyon tropic snow pines jungle autumn night fjord volcano alpine

Each run also saves editable copies in `blender/files/`, and overwrites them, so save hand edits under another name.

The everyday cars come from one generator in `blender/cars.py`: `CARS` holds the body of each kind (cross sections along the car, and `ends` for the shape of nose and tail), `LOOK` holds its lamps, grille, doors and wheels, and `Shell.wrap` lays a panel round a corner of the body. Wheels and rims are in `blender/wheels.py`. Keep mirrors and other parts within 0.2 m of the collision box in `CarModel.SPECS`: the test "model fits its collision box" checks it. Run `far_cars.py` after every change to a car.

## Tests
    godot_console --headless --path . --script res://tests/run_tests.gd -- basics hands career traffic
    ... -- drive-fjord-suv     (any map and car, whole route)

    godot_console --headless --path . --script res://tests/balance.gd -- sakura,alpine 1,2     (are all cars equally quick?)

    godot_console --headless --path . --script res://tests/run_split_tests.gd -- rules race-snow race-fjord-apart
