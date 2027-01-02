class_name SplitScreen
extends Node
## Two players on one screen, side by side, against each other on the same road, in the same traffic.
##
## Each half is a complete Game with its own camera, because the world is built round the car of the player.
## The first one runs the traffic for both. The second one shows the same vehicles (Traffic._mirror) and gives
## back what its player did to them. Each player is a Racer in the view of the other; they drive through each other.
##
## Nothing counts for your own times here.

enum Phase { PICK, RACE, PAUSED, RESULT }

const NAMES := ["PLAYER 1", "PLAYER 2"]
const PAINTS := [Color(0.90, 0.90, 0.88), Color(1.0, 0.34, 0.02)]
const TINTS := [Color(0.965, 0.95, 0.91), Color(1.0, 0.45, 0.10)]
const HUD_WIDTH := 800.0          # Each half is laid out as if it were this wide.
const LENS := 1.12                # The halves are higher than wide, so they look up, down and aside a little further.
const MAP_WAIT := 0.35            # A map is loaded when you stop going through the list.
const RESULT_WAIT := 2.4
const CATCH_UP_FROM := 120.0      # Metres behind before the help starts...
const CATCH_UP_FULL := 600.0      # ...and where it is strongest.
const CATCH_UP_NITRO := 0.06      # Share of a tank per second.

var phase := Phase.PICK
var games: Array[Game] = []
var seats: Array = [null, null]   # Seat of each player, or null while nobody has joined.
var ready_: Array[bool] = [false, false]
var cars: Array[String] = ["sport", "sport"]
var map_id := ""
var skies := {}                   # Time of day and weather chosen here, per map.
var best_of := 3
var _lost := -1                  # Whose gamepad went away during a race.
var catch_up := true             # Whoever is far behind gets more nitro.
var wins: Array[int] = [0, 0]
var _won := false                 # This round has been counted.
var manual := false              # Tests set this and call simulate() themselves.
var _views: Array[SubViewport] = []
var _pictures: Array[TextureRect] = []
var _layer: CanvasLayer
var _pick: Control
var _menu := GameMenu.new()
var _map_wait := 0.0
var _was: Array[Game.State] = []
var _pushed := {}                 # Sticks that are held over, by device.


func _ready() -> void:
	Controls.register()
	Controls.load_settings()
	Display.load_settings()
	Display.apply(get_window())
	Input.joy_connection_changed.connect(_on_pad)
	_layer = CanvasLayer.new()
	_layer.layer = 1
	add_child(_layer)
	for i in 2:
		_add_view(i)
	var line := ColorRect.new()
	line.color = UI.INK
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(line)
	line.anchor_bottom = 1.0
	line.anchor_left = 0.5
	line.anchor_right = 0.5
	line.offset_left = -2.0
	line.offset_right = 2.0
	add_child(_menu)
	_menu.layer = 3
	_menu.setup(null)
	get_window().size_changed.connect(_fit)
	_fit()
	open_pick()


func _add_view(i: int) -> void:
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size_2d_override_stretch = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.audio_listener_enable_3d = false
	var game: Game = load("res://scenes/main.tscn").instantiate()
	game.split = self
	game.number = i
	game.paint = PAINTS[i]
	game.seat = Seat.new(Seat.KEYBOARD)
	view.add_child(game)
	_views.append(view)
	games.append(game)
	add_child(view)
	game.camera.lens = LENS
	var picture := TextureRect.new()
	picture.texture = view.get_texture()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_SCALE
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(picture)
	_half(picture, i)
	_pictures.append(picture)


func _half(what: Control, i: int) -> void:
	what.anchor_bottom = 1.0
	what.anchor_left = 0.5 * i
	what.anchor_right = 0.5 * (i + 1)


## Two halves of the real window, drawn as finely as the resolution in the settings says.
func _fit() -> void:
	var window := get_window()
	var room := Vector2i(window.size.x / 2, window.size.y)
	if room.x < 16 or room.y < 16:
		return                                                    # Minimised.
	for i in 2:
		var view := _views[i]
		view.size = room
		view.size_2d_override = Vector2i(int(HUD_WIDTH), roundi(HUD_WIDTH * room.y / room.x))
		view.scaling_3d_mode = window.scaling_3d_mode
		view.scaling_3d_scale = window.scaling_3d_scale
		Display.apply_quality(view, games[i].get_node("Environment").environment, games[i].get_node("Sun"))


# ---------------------------------------------------------------- choosing

func open_pick() -> void:
	phase = Phase.PICK
	_menu.close()
	ready_ = [false, false]
	if map_id == "":
		map_id = games[0].career.map
	for i in 2:
		var game := games[i]
		game.race.clear()
		game.traffic.partner = null
		game.traffic.source = null
		game.traffic.clear()
		game.state = Game.State.READY
		game.load_map(map_id)
		_show_car(i)
	games[0].audio.music.play_song("menu")
	_draw_pick()


func _show_car(i: int) -> void:
	games[i].use_car(cars[i])
	games[i].player.reset()
	games[i].player.position.x = 0.0


func join(i: int, device: int) -> void:
	seats[i] = Seat.new(device)
	games[i].seat = seats[i]
	games[i].camera.seat = seats[i]


func sky_of(id: String) -> String:
	return skies.get(id, Maps.find(id).theme)


## Rounds won, your own first.
func score_for(i: int) -> String:
	return "%d - %d" % [wins[i], wins[1 - i]]


func _seat_of(event: InputEvent) -> int:
	for i in 2:
		if seats[i] and seats[i].owns(event):
			return i
	return -1


func _pick_input(event: InputEvent) -> void:
	var i := _seat_of(event)
	var yes := event.is_action_pressed("ui_accept") or event.is_action_pressed("pause") and event is InputEventJoypadButton
	var no := event.is_action_pressed("ui_cancel")
	var go := ""
	for way: String in ["steer_left", "steer_right", "ui_up", "ui_down"]:
		if _pushes(event, way):
			go = way
	if i < 0:
		if no:
			leave()
		elif yes:
			var free := 0 if seats[0] == null else 1 if seats[1] == null else -1
			if free >= 0:
				join(free, event.device if event is InputEventJoypadButton else Seat.KEYBOARD)
				UI.sound("select", -12.0)
	elif no:
		UI.sound("click", -14.0)
		if ready_[i]:
			ready_[i] = false
		else:
			seats[i] = null
	elif ready_[i]:
		return
	elif yes:
		ready_[i] = true
		UI.sound("select", -10.0)
		if ready_[0] and ready_[1]:
			new_match()
			return
	elif event.is_action_pressed("pick_sky"):
		skies[map_id] = Scenery.next_theme(sky_of(map_id))
		_map_wait = MAP_WAIT
		UI.sound("click", -16.0)
	elif event.is_action_pressed("pick_rival"):
		best_of = {1: 3, 3: 5, 5: 1}[best_of]
		UI.sound("click", -16.0)
	elif event.is_action_pressed("pick_extra"):
		catch_up = not catch_up
		UI.sound("click", -16.0)
	elif go in ["steer_left", "steer_right"]:
		cars[i] = Cars.ORDER[posmod(Cars.ORDER.find(cars[i]) + (1 if go == "steer_right" else -1), Cars.ORDER.size())]
		_show_car(i)
		UI.sound("click", -16.0)
	elif go != "":
		var ids := Maps.all().map(func(info: Dictionary) -> String: return info.id)
		map_id = ids[posmod(ids.find(map_id) + (1 if go == "ui_down" else -1), ids.size())]
		_map_wait = MAP_WAIT
		UI.sound("click", -16.0)
	else:
		return
	_draw_pick()


## Like is_action_pressed, but a stick counts once each time it is pushed over.
func _pushes(event: InputEvent, action: StringName) -> bool:
	if not event is InputEventJoypadMotion:
		return event.is_action_pressed(action)
	if not event.is_action(action):
		return false
	var key := [event.device, event.axis]
	if absf(event.axis_value) < 0.35:
		_pushed.erase(key)
	elif absf(event.axis_value) > 0.6 and not _pushed.has(key) and event.is_action_pressed(action):
		_pushed[key] = true
		return true
	return false


func _draw_pick() -> void:
	if _pick:
		_pick.queue_free()
	_pick = Control.new()
	_pick.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(_pick)
	for i in 2:
		var half := Control.new()
		half.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_half(half, i)
		_pick.add_child(half)
		_draw_player(half, i)
	_draw_map()


func _draw_player(half: Control, i: int) -> void:
	half.add_child(UI.plate(Rect2(36, 36, -72, 338), Control.PRESET_TOP_WIDE, 0.84))
	var seat: Seat = seats[i]
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	UI.place(column, Control.PRESET_TOP_LEFT, Rect2(58, 52, 500, 10))
	half.add_child(column)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 6)
	top.add_child(UI.chip(NAMES[i], 26, TINTS[i], UI.INK, true))
	if seat:
		top.add_child(UI.chip(seat.label(), 18, Color(UI.INK, 0.88)))
	column.add_child(top)
	if seat == null:
		column.add_child(UI.text("PRESS TO JOIN", 52, UI.PAPER, true))
		for hint: Array in [["ENTER", "on the keyboard", Seat.KEYBOARD], ["A", "on a gamepad", 0]]:
			if seats.any(func(other: Seat) -> bool: return other != null and not other.has_pad() and hint[2] == Seat.KEYBOARD):
				continue
			column.add_child(_hint(hint[0], hint[1]))
		if Input.get_connected_joypads().is_empty():
			column.add_child(UI.text("No gamepad connected yet. Player 1 and 2 cannot share the keyboard.", 16, UI.SIGN))
		return
	var spec: Dictionary = Cars.LIST[cars[i]]
	column.add_child(UI.text(spec.name if ready_[i] else "<  %s  >" % spec.name, 50, UI.PAPER, true))
	var bars := Cars.bars(cars[i])
	for stat: String in bars:
		var row := HBoxContainer.new()
		var label := UI.text(stat.to_upper(), 16, UI.DIM)
		label.custom_minimum_size.x = 130
		row.add_child(label)
		var bar := UI.Segments.new(Vector2(230, 11), 16, UI.PAPER)
		bar.show_value(clampf(bars[stat], 0.04, 1.0))
		row.add_child(bar)
		column.add_child(row)
	if ready_[i]:
		column.add_child(UI.chip("READY", 30, UI.GREEN, UI.INK, true))
		column.get_child(-1).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		return
	var hints := HBoxContainer.new()
	hints.add_theme_constant_override("separation", 10)
	hints.add_child(_hint(seat.key_name("ENTER"), "Ready"))
	hints.add_child(_hint("< >", "Car"))
	hints.add_child(_hint("UP DOWN", "Map"))
	hints.add_child(_hint(seat.key_name("BACK"), "Leave"))
	column.add_child(hints)


func _hint(key: String, meaning: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var chip := UI.chip(key, 16, UI.PAPER, UI.INK)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chip)
	row.add_child(UI.text(meaning, 19, UI.PAPER))
	return row


## The map belongs to both, so it stands on the line between them.
func _draw_map() -> void:
	var info := Maps.find(map_id)
	var back := UI.plate(Rect2(-215, -272, 430, 250), Control.PRESET_CENTER_BOTTOM, 0.94)
	_pick.add_child(back)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 2)
	UI.place(column, Control.PRESET_FULL_RECT, Rect2(22, 12, -44, -24))
	back.add_child(column)
	column.add_child(UI.text("MAP  %d / %d" % [Maps.all().find(info) + 1, Maps.all().size()], 17, UI.DIM))
	column.add_child(UI.text(info.name, 46, UI.SIGN, true))
	column.add_child(UI.text(info.route, 19, UI.PAPER))
	column.add_child(UI.text("%.1f KM     %s" % [Maps.length_of(info.id) / 1000.0, CareerMenu.WEATHER[sky_of(info.id)]], 17, UI.DIM))
	for line: Array in [["T", "Time and weather"], ["G", "One race" if best_of == 1 else "Best of %d" % best_of], ["K", "Catch-up nitro: %s" % ("on" if catch_up else "off")]]:
		var keys: Array[String] = []
		for seat: Seat in seats:
			if seat and not seat.key_name(line[0]) in keys:
				keys.append(seat.key_name(line[0]))
		column.add_child(_hint(" / ".join(keys) if not keys.is_empty() else line[0], line[1]))


# ---------------------------------------------------------------- racing

func new_match() -> void:
	wins = [0, 0]
	start()


func start() -> void:
	phase = Phase.RACE
	_won = false
	_menu.close()
	if _pick:
		_pick.queue_free()
		_pick = null
	var first := games[0].traffic
	first.partner = null
	games[1].traffic.source = null
	for game in games:
		game.load_map(map_id)
		game.race.clear()
		game.distance = 0.0
	# The first view makes the traffic for both, so it starts first.
	first.partner = games[1]
	games[1].traffic.source = first
	games[1].oncoming.source = games[0].oncoming
	for game in games:
		game.new_round(Game.Mode.JOURNEY)
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


## Called by each game at the start of a round.
func fill_race(game: Game) -> void:
	var other := 1 - game.number
	game.race.add_player(games[other], NAMES[other], TINTS[other], game.traffic)


func _process(delta: float) -> void:
	delta = minf(delta, 0.1)
	if phase == Phase.PICK:
		if _map_wait > 0.0:
			_map_wait -= delta
			if _map_wait <= 0.0:
				for game in games:
					game.load_map(map_id)
		for game in games:
			game._cruise(delta)
	elif phase == Phase.RACE and not manual:
		var inputs := []
		for seat: Seat in seats:
			inputs.append([seat.strength("accelerate"), seat.strength("brake"), seat.steering(delta), seat.strength("nitro") > 0.5])
		var steps := ceili(delta * 55.0)
		for i in steps:
			simulate(delta / steps, inputs[0], inputs[1])


func _help(delta: float) -> void:
	for i in 2:
		var behind := games[1 - i].distance - games[i].distance
		if behind > CATCH_UP_FROM and games[i].state == Game.State.DRIVING:
			games[i].player.add_nitro(delta * CATCH_UP_NITRO * clampf(inverse_lerp(CATCH_UP_FROM, CATCH_UP_FULL, behind), 0.0, 1.0))


## One step for both. Each input is [accelerate, brake, steer, nitro].
func simulate(delta: float, one: Array, two: Array) -> void:
	if catch_up:
		_help(delta)
	games[0].simulate(delta, one[0], one[1], one[2], one[3])
	games[1].simulate(delta, two[0], two[1], two[2], two[3])
	games[1].traffic.give_back()
	# The second player has moved on since the first view was made.
	games[0].race.follow(games[0].time, games[0].player, games[0].distance)
	games[0].traffic.show_one(games[0].race.racers[0], games[0].highway)
	if games[0].state == Game.State.DRIVING:
		games[0].place = games[0].race.place_of_player(games[0].distance)
	games[0]._update_hud()
	if games.all(func(game: Game) -> bool: return game.state == Game.State.FINISHED and game._end_time > RESULT_WAIT):
		_show_result()


func _show_result() -> void:
	phase = Phase.RESULT
	_quiet()
	var first := 0 if games[0].place < games[1].place else 1
	if not _won:
		var earned := Achievements.new()
		earned.reach("two", 1)
		games[0]._toast.show_all(earned.fresh)
		wins[first] += 1
		_won = true
	var over := wins[first] > best_of / 2
	var rows := []
	if best_of > 1:
		rows.append(["BEST OF %d" % best_of, "%d - %d" % [wins[0], wins[1]], UI.SIGN])
	for i: int in [first, 1 - first]:
		var game := games[i]
		rows.append([NAMES[i], "%s    %s" % [Race.ORDINALS[game.place - 1], Scores.clock(game.time)], TINTS[i]])
		rows.append(["        %d near misses, best combo %d, %d crashes" % [game.near_misses, game.best_combo, game.crashes], ""])
	_menu.open("%s WINS%s" % [NAMES[first], "" if best_of == 1 else " THE MATCH" if over else " THE ROUND"], games[0].highway.map.route, rows, [["New match" if best_of > 1 else "Race again", new_match] if over else ["Next round", start], ["Change cars or map", open_pick], ["Main menu", leave]], UI.SIGN)
	_menu.show_standings(standings())


## Everybody by name, so there is no "you".
func standings() -> Array[Dictionary]:
	var order := games[0].race.standings(games[0].highway.route.finish(), games[0].time)
	for entry in order:
		if entry.player:
			entry.who = NAMES[0]
		entry.player = entry.player or entry.who == NAMES[1]
	return order


func pause(title := "PAUSED") -> void:
	if phase == Phase.PAUSED and title != "PAUSED":
		_menu.open(title, games[0].highway.map.route, [], [["Continue", resume], ["Start over", start], ["Change cars or map", open_pick], ["Main menu", leave]])
	if phase != Phase.RACE:
		return
	phase = Phase.PAUSED
	_quiet()
	_was = []
	for game in games:
		_was.append(game.state)
		game.state = Game.State.PAUSED
	_menu.open(title, games[0].highway.map.route, [], [["Continue", resume], ["Start over", start], ["Change cars or map", open_pick], ["Main menu", leave]])


func resume() -> void:
	for i in 2:
		games[i].state = _was[i]
	phase = Phase.RACE
	_menu.close()
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN


func leave() -> void:
	_quiet()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _quiet() -> void:
	for seat: Seat in seats:
		if seat:
			seat.quiet()


# ---------------------------------------------------------------- events

func _input(event: InputEvent) -> void:
	if event.is_action_pressed("full_screen") or (event is InputEventKey and event.pressed and not event.echo and event.alt_pressed and event.keycode == KEY_ENTER):
		Display.full_screen = not Display.full_screen
		Display.save_settings()
		Display.apply(get_window())
		_fit()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("mute"):
		games[0].audio.toggle_mute()
		return
	if phase == Phase.PICK:
		_pick_input(event)
		return
	if Controls.notice(event):
		UI.refresh_keys(get_tree())
	if phase == Phase.PAUSED or phase == Phase.RESULT:
		if not Controls.pad_used:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if phase == Phase.PAUSED and (event.is_action_pressed("pause") or event.is_action_pressed("ui_cancel")):
			resume()
			get_viewport().set_input_as_handled()
		elif (event is InputEventJoypadButton or event is InputEventKey) and event.is_pressed() and get_viewport().gui_get_focus_owner() == null:
			_menu.focus_first()
		return
	if event.is_action_pressed("pause"):
		pause()
		get_viewport().set_input_as_handled()
		return
	var i := _seat_of(event)
	if i < 0:
		return
	var game := games[i]
	if event is InputEventMouse:
		game.camera._unhandled_input(event)
	elif event.is_action_pressed("horn") and not event.is_echo():
		game.audio.play("horn", -8.0)
		games[0].traffic.honk(game.distance, game.player)
		game.player.cockpit.honk()
	elif event.is_action_pressed("view"):
		game.hud.show_popup(game.camera.next_view(), UI.PAPER, 0.7)
	elif event.is_action_pressed("next_song"):
		if games[0].audio.music.title != "" and games[0].audio.music.play_next():
			games[0]._show_song()


## A gamepad that loses its battery or cable must not cost anybody the race.
func _on_pad(device: int, connected: bool) -> void:
	if phase == Phase.PICK:
		if not connected:
			for i in 2:
				if seats[i] and seats[i].device == device:
					seats[i] = null
					ready_[i] = false
		_draw_pick()
	elif not connected:
		for i in 2:
			if seats[i].device == device:
				_lost = i
				pause("%s: GAMEPAD LOST" % NAMES[i])
	elif _lost >= 0 and seats[1 - _lost].device != device:
		# It often comes back with another number. Whatever is connected now belongs to whoever lost one.
		seats[_lost].device = device
		pause("%s: GAMEPAD IS BACK" % NAMES[_lost])
		_lost = -1


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and not manual:
		pause()
