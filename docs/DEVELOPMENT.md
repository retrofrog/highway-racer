# Working on Highway Racer

Made with Godot 4.8 and Blender 5.3. To edit: run `Play.cmd -e`, or import this folder in Godot.

## Making the .exe
    godot_console --headless --path . --export-release Windows

Needs the Godot 4.8 export templates (Editor > Manage Export Templates). The game appears in `build/Highway Racer/`.

## Changing the game
- `scripts/ui.gd`: colours, typeface and shapes shared by every screen
- `scripts/hud.gd`, `game_menu.gd`, `career_menu.gd`, `sound_menu.gd`: the screens. Map pictures come from `tests/make_map_pictures.gd`
- `scripts/cars.gd`: cars and their numbers. Run `tests/balance.gd` after changing one
- `data/maps.json`: everything about a map: its track, colours, woods, traffic, lorries, and gold time
- `scripts/career.gd`: your times, medals and choices
- `scripts/achievements.gd`: what there is to earn, and how much of it
- `scripts/hints.gd`: the tips in the first drives; `scripts/middle.gd`: the bushes between both roads
- `scripts/wind.gd`: the air rushing past in the driver's seat
- `scripts/scenery.gd`: time of day and weather per map
- `blender/cockpit.py` and `scripts/cockpit.gd`: the interior, your hands and arms and everything that moves in there; `blender/driver.py` and `scripts/driver_figure.gd`: the driver seen from outside
- `scripts/replay.gd`: the replay and its cameras; `scripts/ghost.gd`: recording, sharing and playing back your fastest drive; `scripts/race.gd` and `racer.gd`: the ghost or the other player on the road
- `scripts/split_screen.gd`: two players; `scripts/seat.gd`: the controls of one of them
- `scripts/player_car.gd`: engine, brakes, tyre and steering model
- `scripts/traffic.gd`: how much traffic (`spacing`), who is on the road (`KINDS`), how fast each lane goes (`_likes`) and how drivers behave (`TEMPER`); `traffic` in `data/maps.json` makes one map busier
- `scripts/oncoming_traffic.gd`: the other direction
- `scripts/route.gd`: everything about the road: bends, lanes, widths and heights; `scripts/highway.gd` and `shaders/road.gdshaderinc` draw it
- `blender/music.py`: the songs, written as notes and chords; `scripts/music.gd`: when the second layer comes in
- `scripts/game_audio.gd`: sound mix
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

## Tests
    godot_console --headless --path . --script res://tests/run_tests.gd -- basics career traffic
    ... -- drive-fjord-suv     (any map and car, whole route)

    godot_console --headless --path . --script res://tests/balance.gd -- sakura,alpine 1,2     (are all cars equally quick?)

    godot_console --headless --path . --script res://tests/run_split_tests.gd -- rules race-snow race-fjord-apart
