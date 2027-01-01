# Highway Racer (working title)

Race real Indonesian routes, widened for racing, at up to 480 km/h, from the driver's seat, past the real buildings along them.
Made with Godot 4.8 and Blender 5.3.

- **Time attack:** drive every map against the ghost of your own fastest run with the same car. Every car has its own ghost, so it is always a fair race. The ghost does exactly what you did, shows up as a see-through blue car, and the difference in seconds is always on screen. Beat it and it is replaced. Bronze, silver and gold are times that suit each road.
- **Combos:** near misses within five seconds of each other multiply, up to x5: more nitro and more money. A hard crash ends the combo.
- **Ghosts of friends:** K on the map screen writes your ghost to a small file with your name. Send it to a friend, who puts it in the folder `ghosts` next to the game and chooses it with G.
- **Time and weather:** T on the map screen changes any map to morning, sunrise, midday, late afternoon, sunset, night, rain or a stormy night.
- **Replay:** after a finish, watch the drive again from beside the road, with the traffic that was there. C changes the camera.
- **Two players:** split screen, left and right, for two gamepads or keyboard and one gamepad. Both drive in the same traffic. All cars and maps are free there, without upgrades, and nothing counts for your own progress. One race, best of 3 or best of 5, and optional extra nitro for whoever is far behind.
- **Real roads:** every route follows OpenStreetMap, within about 2 m on average: every bend, one-way streets, shared roads, medians, bridges and side streets, on the real height of the land. Only the width is made for racing: at least three wide lanes each way, and up to five where the real road has them. Buildings stand on their real footprints and landmarks at their real places.
- **Oncoming traffic:** where the map has no median there is none here either. Overtaking on a shared road means using the other side, so look far ahead.
- **Hills:** only those that are there, including flyovers. Climbing costs speed, a crest makes the car light and a dip presses it down.
- **Streets with character:** penjor and shrines in Bali, Malioboro lamps and becak in Yogyakarta, lanterns in Semarang, ondel-ondel in Jakarta, tea and fruit stalls in Puncak, and more.
- **Landmarks:** one on every map, at its real size and place: Tugu Pahlawan, the ferris wheel of Batu, Lawang Sewu, Garuda Wisnu Kencana, the Prambanan temples, the Suramadu bridge, the Christ Blessing statue of Manado, Monas and the Atta'awun mosque.
- **Maps:** nine (Surabaya, Malang, Semarang, Bali, Yogyakarta, Suramadu, Manado, Jakarta and Puncak) of 10 to 15 km, about four to six minutes each. Finish one to open the next.
- **Garage:** seven cars that drive differently, and upgrades for engine, tyres, nitro and brakes.
- **Endless:** three lives on any open map; pays per kilometre.

You steer the car itself: with the wheel straight it goes straight on, whatever the road does. The strip of earth beside country roads can be driven, but it is slippery and slower.
**Traffic behaves like traffic.** Every driver has an own speed and temper: they follow, brake, signal, overtake and move over. Minibuses pull over, vehicles stand at the roadside. There is nearly always a way through somewhere, but nobody holds it open for you, so look ahead, brake, wait for a gap, or use the horn: most drivers then make room. Some crawl along at 30 km/h, and now and then somebody comes racing past at 200. There are seventeen kinds of vehicles, from hatchbacks and taxis to dump trucks and tankers. Long bends can be held at high speed, but street corners and hairpins need real braking.
A hard crash does not end a drive: the two cars share their momentum, so a truck stops you more than a car and a head-on crash stops you most. You lose speed and engine power for a moment, snake a little, and drive on. In endless mode you have three lives.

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
Add an entry to `data/maps.json` with a start and end coordinate and a theme, then:

    blender -b --factory-startup -P blender/fetch_map.py -- <id>     (needs internet, a few minutes)
    blender -b --factory-startup -P blender/fetch_lanes.py -- <id>   (needs internet)
    blender -b --factory-startup -P blender/fetch_height.py -- <id>  (needs internet)
    blender -b --factory-startup -P blender/city.py -- <id>

It also needs a gold time in seconds (`gold`), a song (a function in `blender/music.py` and its name in `SONGS` in `scripts/music.gd`), things along the street and trees (`street` and `trees` in `data/maps.json`, models in `blender/local.py`), a landmark in `blender/landmarks.py` and a picture (`tests/make_map_pictures.gd`).

Real: the shape and length of the route, one-way streets and medians, heights, flyovers, building footprints, number of floors where the map knows it, streets, rivers, place names and where landmarks stand.
Not real: every road has at least three lanes of 3.6 m each way (`LANES` and `LANE` in `blender/route.py`), so buildings closer than that are moved back; a street corner has a radius of at least 13 m to the left and 21 m to the right; there are no traffic lights and no crossing traffic; the landmarks of Puncak, Malang and Manado stand a little further from the road, because their models are wider than the space there; most building heights, all colours and roofs are guessed; what stands along the pavement is typical for the city, not surveyed.

## Rebuilding the art
    blender -b --factory-startup -P blender/far_cars.py          (after cars.py: the light versions for far away)
    blender -b --factory-startup -P blender/cars.py -- gt hyper hachi sedan suv sport van truck bus pickup angkot motorbike hatch mpv dcab taxi boxvan dumptruck tanker
    blender -b --factory-startup -P blender/cockpit.py
    blender -b --factory-startup -P blender/landmarks.py
    blender -b --factory-startup -P blender/props.py
    blender -b --factory-startup -P blender/local.py
    blender -b --factory-startup -P blender/textures.py
    blender -b --factory-startup -P blender/town_textures.py
    blender -b --factory-startup -P blender/sounds.py
    blender -b --factory-startup -P blender/music.py -- menu surabaya malang semarang bali yogyakarta suramadu manado jakarta puncak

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
