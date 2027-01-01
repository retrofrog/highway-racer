# Highway Racer (working title)

Race through traffic at up to 480 km/h, from the driver's seat: on highways designed to flow, and on the real toll roads of Indonesia.
Made with Godot 4.8 and Blender 5.3.

- **Time attack:** drive every map against the ghost of your own fastest run with the same car. Every car has its own ghost, so it is always a fair race. The ghost does exactly what you did, shows up as a see-through blue car, and the difference in seconds is always on screen. Beat it and it is replaced. Bronze, silver and gold are times that suit each road.
- **Combos:** near misses within five seconds of each other multiply, up to x5: more nitro and more money. A hard crash ends the combo.
- **Ghosts of friends:** K on the map screen writes your ghost to a small file with your name. Send it to a friend, who puts it in the folder `ghosts` next to the game and chooses it with G.
- **Time and weather:** T on the map screen changes any map to morning, sunrise, midday, late afternoon, sunset, night, rain or a stormy night.
- **Replay:** after a finish, watch the drive again from beside the road, with the traffic that was there. C changes the camera.
- **Two players:** split screen, left and right, for two gamepads or keyboard and one gamepad. Both drive in the same traffic. All cars and maps are free there, without upgrades, and nothing counts for your own progress. One race, best of 3 or best of 5, and optional extra nitro for whoever is far behind.
- **Highways:** eight worlds made to race on, with four wide lanes, long bends that open and close gradually, rolling hills and a view far ahead: Sakura Valley, Red Canyon, Pine Forest, Fjord Coast, Golden Plains, Alpine Run, Frozen Pass and Neon Bay. 12 to 15 km each, about three to four minutes, and all open from the start. Tab on the map screen switches between highways and toll roads.
- **Real toll roads:** every route follows OpenStreetMap, within about half a metre on average: every bend, interchange, viaduct, overpass and toll gate, on the real height of the land. There are at least three wide lanes each way and an emergency lane you can drive on. Mountains stand on the horizon in their real direction and at their real size.
- **Hills:** only those that are there. Climbing costs speed, a crest makes the car light and a dip presses it down.
- **Landmarks:** one on every map, at its real place: the Al-Akbar mosque beside the toll road of Surabaya, the Dirgantara statue at Pancoran, the Phinisi tower of Makassar, the Al-Jabbar mosque of Bandung, the Bali Mandara sea bridge, and the mountains Arjuno, Ungaran, Merapi and Klabat.
- **Maps:** nine toll roads: Surabaya (Sidoarjo to Perak), Malang, Semarang, Bali (Bali Mandara), Yogyakarta (from Klaten), Makassar (with the elevated A. P. Pettarani), Manado, Jakarta (the inner ring from Cawang to Pluit) and Bandung (Padaleunyi). Most are 13 to 19 km, about five to seven minutes; the bridge of Bali is a sprint of 7 km. Finish one to open the next.
- **Garage:** seven cars that drive differently, and upgrades for engine, tyres, nitro and brakes.
- **Endless:** three lives on any open map; pays per kilometre.

You steer the car itself: with the wheel straight it goes straight on, whatever the road does. The emergency lane is free to use, but lorries break down there.
**Traffic behaves like traffic.** Every driver has an own speed and temper: they follow, brake, signal, overtake and move over. The lanes are never all blocked: there is always a way through somewhere, but you have to find it, so look ahead, brake, wait for a gap, or use the horn: most drivers then make room. Lorries grind uphill at 60 km/h, and now and then somebody comes racing past at 200. There are sixteen kinds of vehicles, from hatchbacks and taxis to dump trucks and tankers. Long bends can be held at high speed, but the ramps of an interchange need real braking.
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
- `scripts/cars.gd`: cars, their numbers, prices and upgrades
- `data/maps.json`: maps, rewards and where landmarks really stand; `scripts/maps.gd`: the times for the medals and what they pay
- `scripts/career.gd`: starting money and what everything pays
- `scripts/scenery.gd`: time of day and weather per map
- `blender/cockpit.py` and `scripts/cockpit.gd`: the interior, the driver and everything that moves in there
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
Add an entry to `data/maps.json` with two points on a toll road, where to begin and how long, and a theme, then:

    blender -b --factory-startup -P blender/fetch_toll.py -- <id>    (needs internet, a few minutes)
    blender -b --factory-startup -P blender/fetch_height.py -- <id>  (needs internet)
    blender -b --factory-startup -P blender/city.py -- <id>

It also needs a gold time in seconds (`gold`), a song (a function in `blender/music.py` and its name in `SONGS` in `scripts/music.gd`), mountains (`peaks`: name, place, height, radius) or a landmark in `blender/landmarks.py`, and a picture (`tests/make_map_pictures.gd`). `blender/check_city.py` tells whether a building stands on the road.

Real: the shape and length of the route, interchanges, medians, viaducts, overpasses, toll gates, heights, building footprints, number of floors where the map knows it, rivers, names of exits, landmarks and mountains.
Not real: every road has at least three lanes of 3.6 m each way (`LANES` and `LANE` in `blender/route.py`); nobody stops at the toll gates; most building heights, all colours and roofs and the walls against noise are guessed; kilometre signs count from the start of the map.

## Adding a highway
Add an entry with `"set":"highway"` to `data/maps.json`: `track` (length, sharpest bend, how much it bends, hills, seed, viaducts), `biome` (colours of land and mountains, the shape of the land, what grows there) and a landmark from `blender/biomes.py`. Then:

    blender -b --factory-startup -P blender/make_track.py

Times of day and skies are `THEMES` in `scripts/scenery.gd`.

## Rebuilding the art
    blender -b --factory-startup -P blender/biomes.py
    blender -b --factory-startup -P blender/far_cars.py          (after cars.py: the light versions for far away)
    blender -b --factory-startup -P blender/cars.py -- gt hyper hachi sedan suv sport van truck bus pickup angkot motorbike hatch mpv dcab taxi boxvan dumptruck tanker
    blender -b --factory-startup -P blender/cockpit.py
    blender -b --factory-startup -P blender/landmarks.py
    blender -b --factory-startup -P blender/props.py
    blender -b --factory-startup -P blender/local.py
    blender -b --factory-startup -P blender/textures.py
    blender -b --factory-startup -P blender/town_textures.py
    blender -b --factory-startup -P blender/sounds.py
    blender -b --factory-startup -P blender/music.py -- menu surabaya malang semarang bali yogyakarta makassar manado jakarta bandung

Each run also saves editable copies in `blender/files/`, and overwrites them, so save hand edits under another name.

## Tests
    godot_console --headless --path . --script res://tests/run_tests.gd -- basics career traffic
    ... -- drive-bali-suv     (any map and car, whole route)

    godot_console --headless --path . --script res://tests/run_split_tests.gd -- rules race-semarang race-bali-apart

## Credits
All music and sounds are original and generated by the scripts in `blender/`; nothing is sampled.
Heights: Open-Meteo.com (CC BY 4.0), Copernicus DEM GLO-90.
Map data (c) OpenStreetMap contributors, ODbL. Keep the credit in the main menu.
Shop, fuel, food, bank and car brands from the map are replaced by general words; names of public places and landmarks are kept.
