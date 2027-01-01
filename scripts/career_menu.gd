class_name CareerMenu
extends CanvasLayer
## The maps for time attack, and the garage. The place or the car itself fills the screen; choices sit along the bottom.
## Mouse, keyboard and gamepad all work; Esc goes back.

signal closed
signal start_map(id: String)
signal show_map(id: String)            # Preview behind the menu.
signal show_car(id: String)

const WEATHER := {"sore": "LATE AFTERNOON", "pagi": "MISTY MORNING", "fajar": "SUNRISE", "siang": "MIDDAY SUN", "senja": "SUNSET", "malam": "NIGHT", "kabut": "RAIN AND FOG", "badai": "STORMY NIGHT",
	"sakura": "SPRING EVENING", "canyon": "DESERT SUN", "pines": "FOREST LIGHT", "fjord": "SEA AIR", "savanna": "GOLDEN HOUR", "alpine": "CLEAR SKY", "snow": "WINTER DAY", "neon": "NEON NIGHT"}

const TILE_GAP := 9

var is_open := false
var career: Career
var _page: Control
var _card: Control                     # The part that changes with what you look at.
var _money: PanelContainer
var _view := ""
var rival: Ghost                       # A friend's ghost to race against, or null for your own.
var _friends: Array[Ghost] = []
var _back_to: Control                  # What was chosen before that.
var _naming: LineEdit                  # Open while you type your name for a ghost to send.
var _looking := ""                     # Car or map being looked at.


func setup(the_career: Career) -> void:
	career = the_career
	layer = 1
	visible = false


func open_maps() -> void:
	_view = "maps"
	_looking = career.map
	if not career.seen_highways:
		career.seen_highways = true
		career.save()
		_looking = Maps.of_set("highway")[0].id
	_show()
	if _looking != career.map:
		show_map.emit(_looking)


func open_garage() -> void:
	_view = "garage"
	_looking = career.car
	_show()


## Gives the keys and the gamepad something to move from, after a click beside the buttons.
func focus_first() -> void:
	for button: Button in _page.find_children("*", "Button", true, false):
		if not button.disabled:
			button.grab_focus()
			return


func close() -> void:
	if not is_open:
		return
	is_open = false
	visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if _naming:
		if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.is_action_pressed("pause")):
			_stop_naming()
			get_viewport().set_input_as_handled()
		elif event is InputEventJoypadButton and event.is_action_pressed("ui_accept"):
			_share(_naming.text)
			get_viewport().set_input_as_handled()
		return
	if _view == "maps" and not event.is_echo():
		if event.is_action_pressed("pick_set"):
			_other_set()
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("pick_sky"):
			_next_sky()
		elif event.is_action_pressed("pick_rival"):
			_next_rival()
		elif event.is_action_pressed("pick_extra"):
			_ask_name()
	if (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")):
		close()
		get_viewport().set_input_as_handled()


func _show() -> void:
	is_open = true
	visible = true
	if _view == "maps":
		_draw_maps()
	else:
		_draw_garage()


func _start_page(title: String, hints: Array) -> void:
	if _page:
		remove_child(_page)
		_page.queue_free()
	_card = null
	_page = Control.new()
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	for edge: Array in [[Control.PRESET_TOP_WIDE, Rect2(0, 0, 0, 170), true], [Control.PRESET_BOTTOM_WIDE, Rect2(0, -400, 0, 400), false]]:
		_page.add_child(_fade(edge[0], edge[1], edge[2]))
	var heading := UI.text(title, 50, UI.PAPER, true)
	UI.place(heading, Control.PRESET_TOP_LEFT, Rect2(56, 22, 500, 60))
	_page.add_child(heading)
	var kerb := UI.Kerb.new(Vector2(250, 8))
	kerb.position = Vector2(59, 84)
	_page.add_child(kerb)
	_money = UI.chip(Cars.money(career.money), 27, UI.SIGN, UI.INK, true)
	UI.place(_money, Control.PRESET_TOP_RIGHT, Rect2(-40, 30, 0, 42))
	_money.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_page.add_child(_money)
	_page.add_child(UI.footer(hints))


func _fade(corner: Control.LayoutPreset, area: Rect2, from_top: bool) -> TextureRect:
	var fade := Gradient.new()
	fade.set_color(0, Color(UI.INK, 0.92 if from_top else 0.0))
	fade.set_color(1, Color(UI.INK, 0.0 if from_top else 0.96))
	var image := GradientTexture2D.new()
	image.gradient = fade
	image.fill_from = Vector2(0, 0)
	image.fill_to = Vector2(0, 1)
	image.width = 4
	image.height = 128
	var shade := TextureRect.new()
	shade.texture = image
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(shade, corner, area)
	return shade


func _new_card() -> Control:
	if _card:
		_page.remove_child(_card)
		_card.queue_free()
	_card = Control.new()
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(_card)
	_page.move_child(_card, 2)
	return _card


# ---------------------------------------------------------------- maps

func _draw_maps() -> void:
	_start_page("TIME ATTACK", [["ENTER", "Start"], ["< >", "Choose a road"], ["TAB", "Highways or toll roads"], ["BACK", "Back"]])
	_draw_sets()
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", TILE_GAP)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.place(row, Control.PRESET_BOTTOM_WIDE, Rect2(30, -262, -60, 196))
	_page.add_child(row)
	var chosen: Button = null
	var number := 0
	for info: Dictionary in Maps.of_set(Maps.find(_looking).set):
		number += 1
		var tile := _map_tile(info, number)
		row.add_child(tile)
		if info.id == _looking:
			chosen = tile
	_draw_map_card()
	chosen.grab_focus()


## Two kinds of maps: highways made for racing, and real toll roads.
func _draw_sets() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	UI.place(row, Control.PRESET_TOP_LEFT, Rect2(330, 34, 700, 42))
	_page.add_child(row)
	var now: String = Maps.find(_looking).set
	for kind: Array in [["highway", "HIGHWAYS"], ["toll", "TOLL ROADS"]]:
		var chip := UI.chip(kind[1], 24, UI.SIGN if kind[0] == now else UI.INK, UI.INK if kind[0] == now else UI.PAPER, true)
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chip.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and kind[0] != now:
				_other_set.call_deferred())
		row.add_child(chip)


func _other_set() -> void:
	UI.sound("select", -14.0)
	var list := Maps.of_set("toll" if Maps.find(_looking).set == "highway" else "highway")
	_looking = list[0].id
	_draw_maps()
	show_map.emit(_looking)


func _map_tile(info: Dictionary, number: int) -> Button:
	var open := career.is_open(info.id)
	var medal := career.medal(info.id)
	var tile := Button.new()
	tile.custom_minimum_size = Vector2(minf(190.0, (1220.0 + TILE_GAP) / Maps.of_set(info.set).size() - TILE_GAP), 196)       # All of them fit side by side.
	tile.disabled = not open
	tile.clip_contents = false
	for look: String in ["normal", "hover", "disabled", "pressed", "hover_pressed"]:
		tile.add_theme_stylebox_override(look, _frame(Color(UI.PAPER, 0.20), 1))
	tile.add_theme_stylebox_override("focus", _frame(UI.SIGN, 5))
	var picture := TextureRect.new()
	picture.texture = load("res://ui/maps/%s.jpg" % info.id)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	picture.modulate = Color.WHITE if open else Color(0.26, 0.28, 0.33)
	picture.show_behind_parent = true
	tile.add_child(picture)
	var strip := ColorRect.new()
	strip.color = Color(UI.INK, 0.90)
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	strip.show_behind_parent = true
	UI.place(strip, Control.PRESET_BOTTOM_WIDE, Rect2(0, -58, 0, 58))
	tile.add_child(strip)
	var name := UI.text(info.name, 20, UI.PAPER if open else Color(UI.PAPER, 0.45), true)
	name.position = Vector2(9, 6)
	strip.add_child(name)
	var note: String = "LOCKED" if not open else Maps.MEDALS[medal] if medal > 0 else "FINISHED" if career.finished.has(info.id) else "NEW"
	var line := UI.text(note, 16, Color(UI.PAPER, 0.45) if not open else UI.MEDALS[medal] if medal > 0 else UI.DIM if career.finished.has(info.id) else UI.GREEN)
	line.position = Vector2(9, 33)
	strip.add_child(line)
	var badge := UI.chip(str(number), 21, UI.INK if open else Color(UI.INK, 0.7), UI.PAPER, true)
	badge.position = Vector2(8, 8)
	tile.add_child(badge)
	tile.pressed.connect(func() -> void:
		UI.sound("select", -14.0)
		start_map.emit(info.id))
	tile.mouse_entered.connect(func() -> void: if not tile.disabled and not Controls.pad_used: tile.grab_focus())
	tile.focus_entered.connect(func() -> void:
		UI.sound("click", -20.0)
		_lift(tile, 1.09)
		_look_at_map(info.id))
	tile.focus_exited.connect(_lift.bind(tile, 1.0))
	return tile


func _lift(tile: Control, to: float) -> void:
	if not tile.is_inside_tree():
		return
	tile.pivot_offset = Vector2(tile.size.x / 2.0, tile.size.y)
	tile.z_index = 1 if to > 1.0 else 0
	tile.create_tween().tween_property(tile, "scale", Vector2.ONE * to, 0.12).set_ease(Tween.EASE_OUT)


func _frame(color: Color, width: int) -> StyleBoxFlat:
	var look := StyleBoxFlat.new()
	look.draw_center = false
	look.border_color = color
	look.set_border_width_all(width)
	return look


func _look_at_map(id: String) -> void:
	if id == _looking:
		return
	_looking = id
	_draw_map_card()
	show_map.emit(id)


func _next_sky() -> void:
	career.choose_sky(_looking, Scenery.next_theme(career.sky_of(_looking)))
	UI.sound("click", -16.0)
	_draw_map_card()
	show_map.emit(_looking)


## Your own ghost, then those of friends.
func _next_rival() -> void:
	if _friends.is_empty():
		_tell("PUT GHOST FILES FROM FRIENDS IN THE FOLDER \"GHOSTS\" NEXT TO THE GAME")
		DirAccess.make_dir_recursive_absolute(Ghost.shared_folder())
		return
	var i := _friends.find(rival) + 1
	rival = _friends[i] if i < _friends.size() else null
	UI.sound("click", -16.0)
	_draw_map_card()


func _ask_name() -> void:
	if Ghost.load_for(_looking, Maps.length_of(_looking), career.car) == null:
		_tell("FINISH THIS MAP WITH THIS CAR FIRST, THEN YOU CAN SEND YOUR GHOST")
		return
	_naming = LineEdit.new()
	_naming.text = career.player_name
	_naming.placeholder_text = "YOUR NAME, THEN ENTER"
	_naming.max_length = 12
	_naming.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_naming.add_theme_font_override("font", UI.font(true))
	_naming.add_theme_font_size_override("font_size", 34)
	_naming.add_theme_stylebox_override("normal", UI.box(UI.INK))
	_naming.add_theme_stylebox_override("focus", UI.box(Color(UI.SIGN, 0.35)))
	UI.place(_naming, Control.PRESET_CENTER, Rect2(-240, -120, 480, 64))
	_naming.z_index = 5
	_page.add_child(_naming)
	_back_to = get_viewport().gui_get_focus_owner()
	_naming.grab_focus.call_deferred()
	_naming.text_submitted.connect(_share)


func _stop_naming() -> void:
	_naming.queue_free()
	_naming = null
	if is_instance_valid(_back_to):
		_back_to.grab_focus()


## Writes the file and shows it in the Explorer, so it can be dragged into a chat.
func _share(name_: String) -> void:
	_stop_naming()
	career.player_name = Ghost._clean(name_)
	career.save()
	var ghost := Ghost.load_for(_looking, Maps.length_of(_looking), career.car)
	var path := ghost.share(career.player_name) if ghost else ""
	if path == "":
		_tell("COULD NOT WRITE THE FILE")
		return
	UI.sound("select", -12.0)
	_tell("SEND THIS FILE TO A FRIEND:  " + path.get_file())
	if DisplayServer.get_name() != "headless" and Ghost.own_folder == "":
		OS.shell_show_in_file_manager(ProjectSettings.globalize_path(path))


func _tell(what: String) -> void:
	var note := UI.chip(what, 21, UI.SIGN, UI.INK, true)
	UI.place(note, Control.PRESET_CENTER_TOP, Rect2(0, 428, 0, 30))
	note.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_page.add_child(note)
	var fade := note.create_tween()
	fade.tween_interval(3.5)
	fade.tween_property(note, "modulate:a", 0.0, 0.4)
	fade.tween_callback(note.queue_free)


## A chip with its key in front, which can also be clicked.
func _choice(key: String, content: String, back: Color, color: Color, action: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 2)
	for part: PanelContainer in [UI.key_chip("%s", key, 15, UI.PAPER, UI.INK), UI.chip(content, 19, back, color)]:
		part.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		part.mouse_filter = Control.MOUSE_FILTER_STOP
		part.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		part.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				action.call())
		row.add_child(part)
	return row


func _draw_map_card() -> void:
	var info := Maps.find(_looking)
	var card := _new_card()
	card.add_child(UI.side_shade(860.0, 0.80))
	card.add_child(UI.plate(Rect2(-570, 98, 540, 322), Control.PRESET_TOP_RIGHT, 0.62))
	var name := UI.text(info.name, 92, UI.PAPER, true)
	UI.place(name, Control.PRESET_TOP_LEFT, Rect2(56, 118, 800, 104))
	card.add_child(name)
	var route := UI.text(info.route, 25, UI.PAPER)
	UI.place(route, Control.PRESET_TOP_LEFT, Rect2(62, 222, 700, 32))
	card.add_child(route)
	var tags := HBoxContainer.new()
	tags.add_theme_constant_override("separation", 5)
	UI.place(tags, Control.PRESET_TOP_LEFT, Rect2(60, 266, 700, 36))
	card.add_child(tags)
	tags.add_child(UI.chip("%.1f KM" % (Maps.length_of(info.id) / 1000.0), 19))
	tags.add_child(UI.chip("CLIMBS %d M" % roundi(Route.new(info.id).climb), 19))
	tags.add_child(UI.chip("TRAFFIC  " + "I".repeat(clampi(roundi((info.traffic - 0.85) * 16.0) + 2, 1, 5)), 19))
	tags.add_child(UI.chip(info.landmark.name, 19, UI.SIGN, UI.INK))
	_friends = Ghost.friends(info.id, Maps.length_of(info.id))
	if rival and rival.map != info.id:
		rival = null
	elif rival:
		var same := _friends.filter(func(one: Ghost) -> bool: return one.who == rival.who and one.time == rival.time)
		rival = same[0] if not same.is_empty() else null
	var ghost := rival if rival else Ghost.load_for(info.id, Maps.length_of(info.id), career.car)
	var picks := HBoxContainer.new()
	picks.add_theme_constant_override("separation", 14)
	UI.place(picks, Control.PRESET_TOP_LEFT, Rect2(60, 308, 700, 36))
	card.add_child(picks)
	picks.add_child(_choice("T", WEATHER[career.sky_of(info.id)], UI.INK, UI.PAPER, _next_sky))
	var rival_name := "NO GHOST WITH %s" % Cars.LIST[career.car].name if ghost == null else "%s  %s" % ["MY %s" % Cars.LIST[ghost.car].name if ghost.who == "" else "%s  %s" % [ghost.who, Cars.LIST[ghost.car].name], Scores.clock(ghost.time)]
	if not _friends.is_empty():
		rival_name += "   %d / %d" % [_friends.find(rival) + 2, _friends.size() + 1]
	picks.add_child(_choice("G", rival_name, UI.INK if ghost == null else Race.FRIEND_PAINT if rival else UI.NITRO, UI.PAPER if ghost == null else UI.INK, _next_rival))
	picks.add_child(_choice("K", "SEND MY GHOST", UI.INK, UI.PAPER, _ask_name))
	var goals := VBoxContainer.new()
	goals.add_theme_constant_override("separation", 3)
	UI.place(goals, Control.PRESET_TOP_LEFT, Rect2(62, 352, 330, 90))
	card.add_child(goals)
	for medal in [3, 2, 1]:
		var row := HBoxContainer.new()
		var label := UI.text("%s  %s" % [Maps.MEDALS[medal], Scores.clock(Maps.medal_time(info.id, medal))], 20, UI.MEDALS[medal])
		label.custom_minimum_size.x = 150
		row.add_child(label)
		row.add_child(UI.text(Cars.money(info.reward * Maps.MEDAL_PAY[medal]), 23, UI.PAPER, true))
		if medal == career.medal(info.id):
			row.add_child(UI.text("    YOUR BEST  %s" % Scores.clock(career.times[info.id]), 19, UI.GREEN))
		goals.add_child(row)
	var map := RouteMap.new()
	map.route = Route.new(info.id)
	map.show_names = true
	map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(map, Control.PRESET_TOP_RIGHT, Rect2(-560, 104, 530, 310))
	card.add_child(map)
	UI.enter(name)
	UI.enter(route, Vector2(-36, 0), 0.04)


# ---------------------------------------------------------------- garage

func _draw_garage(focus := "") -> void:
	_start_page("GARAGE", [["ENTER", "Buy or use"], ["ARROWS", "Look around"], ["BACK", "Back"]])
	var wanted: Button = null
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.place(row, Control.PRESET_BOTTOM_WIDE, Rect2(30, -146, -60, 84))
	_page.add_child(row)
	for id: String in Cars.ORDER:
		var spec: Dictionary = Cars.LIST[id]
		var note := "IN USE" if id == career.car else "OWNED" if career.owns(id) else Cars.money(spec.price)
		var color := UI.SIGN if id == career.car else UI.GREEN if career.owns(id) else UI.PAPER if career.money >= spec.price else UI.DIM
		var tile := _tile(spec.name, note, color, Vector2(164, 84))
		tile.pressed.connect(_pick_car.bind(id))
		tile.focus_entered.connect(_look_at_car.bind(id))
		row.add_child(tile)
		if id == _looking and focus == "":
			wanted = tile
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	UI.place(column, Control.PRESET_TOP_LEFT, Rect2(56, 112, 270, 300))
	_page.add_child(column)
	column.add_child(UI.text("UPGRADES  -  %s" % Cars.LIST[career.car].name, 18, UI.DIM))
	for part: String in Cars.UPGRADES:
		var level := career.level(career.car, part)
		var price := "MAX" if level >= Cars.MOST_LEVELS else Cars.money(Cars.upgrade_price(career.car, level))
		var tile := _tile(Cars.UPGRADE_NAMES[part].to_upper(), price, UI.PAPER if level < Cars.MOST_LEVELS else UI.GREEN, Vector2(270, 66))
		var pips := UI.Segments.new(Vector2(72, 13), Cars.MOST_LEVELS, UI.SIGN)
		pips.show_value(float(level) / Cars.MOST_LEVELS)
		pips.position = Vector2(180, 14)
		tile.add_child(pips)
		tile.focus_entered.connect(func() -> void: pips.color = UI.INK; pips.queue_redraw())
		tile.focus_exited.connect(func() -> void: pips.color = UI.SIGN; pips.queue_redraw())
		tile.pressed.connect(_upgrade.bind(part))
		tile.focus_entered.connect(_look_at_car.bind(career.car, part))
		column.add_child(tile)
		if part == focus:
			wanted = tile
	_draw_car_card(focus)
	wanted.grab_focus()


## A slanted tile with a name and a line under it. Turns yellow when chosen.
func _tile(title: String, note: String, note_color: Color, room: Vector2) -> Button:
	var tile := Button.new()
	tile.custom_minimum_size = room
	for look: String in ["normal", "hover"]:
		tile.add_theme_stylebox_override(look, UI.box(Color(UI.INK, 0.90)))
	for look: String in ["focus", "pressed", "hover_pressed"]:
		tile.add_theme_stylebox_override(look, UI.box(UI.SIGN))
	var name := UI.text(title, 24, UI.PAPER, true)
	name.position = Vector2(20, 7)
	var line := UI.text(note, 18, note_color)
	line.position = Vector2(17, room.y - 33)
	tile.add_child(name)
	tile.add_child(line)
	tile.mouse_entered.connect(func() -> void: if not Controls.pad_used: tile.grab_focus())
	tile.focus_entered.connect(func() -> void:
		UI.sound("click", -20.0)
		name.add_theme_color_override("font_color", UI.INK)
		line.add_theme_color_override("font_color", UI.INK))
	tile.focus_exited.connect(func() -> void:
		name.add_theme_color_override("font_color", UI.PAPER)
		line.add_theme_color_override("font_color", note_color))
	return tile


func _look_at_car(id: String, part := "") -> void:
	if id != _looking:
		_looking = id
		show_car.emit(id)
	_draw_car_card(part)


func _draw_car_card(part := "") -> void:
	var spec: Dictionary = Cars.LIST[_looking]
	var card := _new_card()
	card.add_child(UI.plate(Rect2(-404, 92, 374, 330 if career.owns(_looking) else 366), Control.PRESET_TOP_RIGHT, 0.84))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	UI.place(column, Control.PRESET_TOP_RIGHT, Rect2(-382, 100, 340, 420))
	card.add_child(column)
	column.add_child(UI.text(spec.name, 46, UI.PAPER, true))
	var about := UI.text(spec.about, 18, UI.DIM)
	about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	about.custom_minimum_size.x = 330
	column.add_child(about)
	var facts := HBoxContainer.new()
	facts.add_theme_constant_override("separation", 5)
	facts.add_child(UI.chip("%d KM/H" % roundi(career.stats(_looking).top), 22, UI.INK, UI.PAPER, true))
	facts.add_child(UI.chip("%d HP" % roundi(career.stats(_looking).power / 745.7), 22, UI.INK, UI.PAPER, true))
	column.add_child(facts)
	var now := Cars.bars(career.stats(_looking))
	var better := now
	if part != "" and career.level(_looking, part) < Cars.MOST_LEVELS:
		var levels: Dictionary = career.garage[_looking].duplicate()
		levels[part] = levels.get(part, 0) + 1
		better = Cars.bars(Cars.stats(_looking, levels))
	for stat: String in now:
		var row := HBoxContainer.new()
		var label := UI.text(stat.to_upper(), 17, UI.PAPER)
		label.custom_minimum_size.x = 122
		row.add_child(label)
		var bar := UI.Segments.new(Vector2(212, 13), 16, UI.PAPER)
		bar.show_value(clampf(now[stat], 0.04, 1.0), clampf(better[stat], 0.0, 1.0) if better[stat] > now[stat] else 0.0)
		row.add_child(bar)
		column.add_child(row)
	if not career.owns(_looking):
		var enough: bool = career.money >= spec.price
		column.add_child(UI.chip("ENTER TO BUY" if enough else "%s SHORT" % Cars.money(spec.price - career.money), 21, UI.SIGN if enough else UI.RED, UI.INK if enough else UI.PAPER))


func _pick_car(id: String) -> void:
	if career.owns(id):
		career.choose_car(id)
		UI.sound("select", -14.0)
	elif not career.buy_car(id):
		_refuse()
		return
	else:
		UI.sound("cash", -9.0)
	_looking = id
	_draw_garage()


func _upgrade(part: String) -> void:
	if career.level(career.car, part) >= Cars.MOST_LEVELS:
		return
	if not career.buy_upgrade(career.car, part):
		_refuse()
		return
	UI.sound("cash", -9.0)
	_draw_garage(part)
	show_car.emit(career.car)


## Not enough money: the amount turns red and shakes.
func _refuse() -> void:
	UI.sound("refuse", -12.0)
	_money.add_theme_stylebox_override("panel", UI.box(UI.RED, true, Vector2(14, 4)))
	(_money.get_child(0) as Label).add_theme_color_override("font_color", UI.PAPER)
	var home := _money.position.x
	var shake := _money.create_tween()
	for step: float in [9.0, -8.0, 6.0, -4.0, 0.0]:
		shake.tween_property(_money, "position:x", home + step, 0.045)
