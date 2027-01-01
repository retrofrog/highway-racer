# Highway Racer (working title)

Race through traffic at up to 380 km/h, from the driver's seat, on fourteen highways made to race on.
Made with Godot 4.8 and Blender 5.3.

**[Download for Windows](https://github.com/retrofrog/highway-racer/releases/latest)**

| | |
|---|---|
| ![Sakura Valley from the driver's seat](docs/screenshots/sakura_seat.jpg) | ![Red Canyon](docs/screenshots/canyon.jpg) |
| ![Racing against the traffic](docs/screenshots/wrong_way.jpg) | ![Alpine Run](docs/screenshots/alpine.jpg) |
| ![Lavender Fields in the angkot](docs/screenshots/lavender.jpg) | ![Volcano Isle](docs/screenshots/volcano.jpg) |
| ![Midnight Run](docs/screenshots/night.jpg) | ![Through the dirt](docs/screenshots/dirt.jpg) |

- **Time attack:** drive every map against the ghost of your own fastest run with the same car. Every car has its own ghost, so it is always a fair race. The ghost does exactly what you did, shows up as a see-through blue car, and the difference in seconds is always on screen. Beat it and it is replaced. Bronze, silver and gold are times that suit each road.
- **Combos:** near misses within five seconds of each other multiply, up to x5: more nitro. A hard crash ends the combo.
- **Ghosts of friends:** K on the map screen writes your ghost to a small file with your name. Send it to a friend, who puts it in the folder `ghosts` next to the game and chooses it with G.
- **Time and weather:** T on the map screen changes any map to morning, sunrise, midday, late afternoon, sunset, night, rain or a stormy night.
- **Replay:** after a finish, watch the drive again from beside the road, with the traffic that was there. C changes the camera.
- **Two players:** split screen, left and right, for two gamepads or keyboard and one gamepad. Both drive in the same traffic. Nothing counts for your own progress. One race, best of 3 or best of 5, and optional extra nitro for whoever is far behind.
- **Fourteen highways,** from easy to hard: Sakura Valley, Golden Plains, Lavender Fields, Salt Flats, Red Canyon, Tropic Bay, Frozen Pass, Pine Forest, Jungle Ruins, Autumn Hills, Midnight Run, Fjord Coast, Volcano Isle and Alpine Run. About 10 to 12 km each, around three minutes, and all open from the start.
- **Roads with character:** long climbs and drops of up to 15%, crests that lift you out of the seat, sweeping bends, S-curves, hard corners, viaducts and tunnels. You see the road two kilometres ahead.
- **No walls:** beside the road is open dirt, 14 m wide. It slows you down and throws up dust, and behind it the land rises and turns you back without a crash. Only bridges have a rail.
- **The wrong side:** cross the dirt in the middle and race against the traffic. It is dangerous, so it fills your nitro.
- **Hard but fair:** traffic is dense, but on your side the lanes are never all blocked. You always see at least 150 m ahead over a crest, tunnels are straight enough to look through, and a sign warns three seconds before a bend; red means brake.
- **Landmarks:** a giant torii, a stone arch, a castle, an old windmill, hot-air balloons, a lost temple, a gate of lava and more.
- **Seven interiors:** every car has its own dashboard, steering wheel, gear knob and bits and pieces, from a fringed angkot dash to a roll cage, and three mirrors that really show the traffic behind you.
- **Seven equal cars:** all free from the start, with no money and no upgrades. Each is good at something and pays for it elsewhere: top speed, acceleration, corners, brakes, nitro or strength. The same test driver gets almost the same time out of every one of them, so the driver decides.
- **Threading the gap:** our lanes are wide, a light touch of the mirrors does not count, drivers signal early, never cut in right in front of you, and move aside a little when you squeeze past.
- **Endless:** three lives on any map.
- **24 achievements,** from your first finish to threading the needle fifty times. Progress is on the Achievements page of the main menu.

You steer the car itself: with the wheel straight it goes straight on, whatever the road does. The emergency lane is free to use, but lorries break down there.
**Traffic behaves like traffic.** Every driver has an own speed and temper: they follow, brake, signal, overtake and move over. The lanes are never all blocked: there is always a way through somewhere, but you have to find it, so look ahead, brake, wait for a gap, or use the horn: most drivers then make room. Busy stretches take turns with quiet ones. Lorries drive in convoys, and now and then somebody comes racing past at 200. There are sixteen kinds of vehicles, from hatchbacks and taxis to dump trucks and tankers. Most bends can be held flat out with the right line; hard corners need real braking.
A hard crash does not end a drive: the two cars share their momentum, so a truck stops you more than a car. You lose speed and engine power for a moment, snake a little, and drive on. In endless mode you have three lives.

- **Play:** double-click `Play.cmd`
- **Edit:** run `Play.cmd -e`, or import this folder in Godot

| Action | Keyboard | Gamepad |
|---|---|---|
| Accelerate | W / Up | Right trigger |
| Brake | S / Down / Space | Left trigger |
| Steer | A D / Left Right | Left stick / D-pad |
| Nitro | Shift | X / right bumper |
| Horn: drivers ahead make room | H / F | B / left bumper |
| Look around | Hold right mouse button | Right stick |
| Next camera: driver's seat, bumper, close, chase, far | C | Back |
| Mute | M | |
| Sound settings | O | Y |
| Menus | Arrows, Enter, mouse, Esc to go back | D-pad or left stick, A, B |
| Try again after an endless run | R or Enter | A |
| Full screen or window | F11 or Alt+Enter | |
| Pause | Esc / P | Start |

A gamepad works everywhere: menus, garage, settings and driving. Triggers and stick are analog, hits, gravel, braking and nitro can be felt (strength under Settings), and the hints on screen change to the buttons of the gamepad. Unplugging it pauses the game.

## Screen
Under Settings: full screen or window, resolution from 720p to 4K, and graphics quality. "Info on screen" shows only what you need (clean) or everything. In full screen the picture always fills the monitor and the resolution is how finely the 3D world is drawn, so 1440p on a 1080p monitor looks smoother and 720p runs faster.

## Music
The songs are original phonk, written and played by `blender/music.py`. To drive to your own music, put mp3, ogg or wav files in the folder `my_music`: the game then plays those in random order, and N (or pressing the right stick) skips to the next one. Free phonk that may be used in games can be found on Pixabay, for example. Keep to the licence of every song.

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
    blender -b --factory-startup -P blender/textures.py
    blender -b --factory-startup -P blender/sounds.py
    blender -b --factory-startup -P blender/music.py -- menu sakura savanna lavender salt canyon tropic snow pines jungle autumn night fjord volcano alpine

Each run also saves editable copies in `blender/files/`, and overwrites them, so save hand edits under another name.

## Tests
    godot_console --headless --path . --script res://tests/run_tests.gd -- basics career traffic
    ... -- drive-fjord-suv     (any map and car, whole route)

    godot_console --headless --path . --script res://tests/balance.gd -- sakura,alpine 1,2     (are all cars equally quick?)

    godot_console --headless --path . --script res://tests/run_split_tests.gd -- rules race-snow race-fjord-apart

## Credits
All roads, models, music and sounds are original and generated by the scripts in `blender/`; nothing is sampled.
