class_name GameMenu
extends CanvasLayer
## Main menu, pause, crash and finish screens. Mouse, keyboard and gamepad all work.

const HINTS := [["ENTER", "Choose"], ["ARROWS", "Move"]]
const DRIVE_HINTS := [["W S", "Gas, brake"], ["A D", "Steer"], ["SHIFT", "Nitro"], ["H", "Horn"], ["C", "View"], ["RMB", "Look"], ["ESC", "Pause"]]
const CREDIT := "Map data © OpenStreetMap contributors, heights Open-Meteo"      # Required by the OpenStreetMap licence.

var _page: Control
var _first: Button


func setup(_route: Route) -> void:
	visible = false


## The front page. `chips` are [text, back colour, text colour] for the top right corner.
func open_main(items: Array, chips: Array, car: String, place: String) -> void:
	_new_page(0.0)
	_page.add_child(UI.side_shade(900.0, 0.90))
	var logo := HBoxContainer.new()
	logo.add_theme_constant_override("separation", 14)
	logo.add_child(UI.text("HIGHWAY", 82, UI.PAPER, true))
	logo.add_child(UI.text("RACER", 82, UI.SIGN, true))
	UI.place(logo, Control.PRESET_TOP_LEFT, Rect2(56, 44, 560, 96))
	_page.add_child(logo)
	var kerb := UI.Kerb.new(Vector2(470, 10))
	kerb.position = Vector2(60, 146)
	_page.add_child(kerb)
	_list(items, 206, 38)
	_corner(chips)
	_page.add_child(UI.plate(Rect2(0, -150, 0, 104), Control.PRESET_BOTTOM_WIDE, 0.45))
	var name := UI.text(car, 58, UI.PAPER, true)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.place(name, Control.PRESET_BOTTOM_RIGHT, Rect2(-700, -136, 660, 66))
	_page.add_child(name)
	var where := UI.text(place, 21, UI.PAPER)
	where.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	UI.place(where, Control.PRESET_BOTTOM_RIGHT, Rect2(-700, -76, 652, 26))
	_page.add_child(where)
	_page.add_child(UI.footer(DRIVE_HINTS, CREDIT))
	for part: Control in [logo, kerb]:
		UI.enter(part)


## Everything else. `rows` are [label, value, colour]; a row with one entry is a line of text.
func open(title: String, subtitle: String, rows: Array, items: Array, title_color := UI.PAPER, hints := HINTS) -> void:
	_new_page(0.42)
	_page.add_child(UI.side_shade(980.0, 0.94))
	var heading := UI.text(title, 88, title_color, true)
	UI.place(heading, Control.PRESET_TOP_LEFT, Rect2(56, 40, 900, 104))
	_page.add_child(heading)
	var kerb := UI.Kerb.new(Vector2(470, 10))
	kerb.position = Vector2(60, 148)
	_page.add_child(kerb)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 5)
	UI.place(body, Control.PRESET_TOP_LEFT, Rect2(62, 172, 470, 10))
	_page.add_child(body)
	if subtitle != "":
		body.add_child(UI.text(subtitle, 22, UI.DIM))
	var late := 0.10
	for entry: Array in rows:
		var row := HBoxContainer.new()
		row.custom_minimum_size.x = 470
		var label := UI.text(entry[0], 23, UI.PAPER if entry.size() > 1 else UI.SIGN)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		if entry.size() > 1:
			row.add_child(UI.text(entry[1], 27, entry[2] if entry.size() > 2 else UI.PAPER, true))
		body.add_child(row)
		row.modulate.a = 0.0
		row.create_tween().tween_property(row, "modulate:a", 1.0, 0.18).set_delay(late)
		late += 0.09
	var used := 172.0 + (30.0 if subtitle != "" else 0.0) + rows.size() * 40.0
	# A long list of results leaves no room below it for the buttons.
	if rows.size() > 5:
		_list(items, 172.0, 34, 600.0)
	else:
		_list(items, maxf(used + 24.0, 300.0), 34)
	_page.add_child(UI.footer(hints))
	UI.enter(heading)
	UI.enter(kerb, Vector2(-80, 0), 0.05)


## The result of the race beside the rest: who came where.
func show_standings(order: Array[Dictionary]) -> void:
	var back := UI.plate(Rect2(-500, 150, 440, 62 + order.size() * 44), Control.PRESET_TOP_RIGHT, 0.86)
	_page.add_child(back)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	UI.place(column, Control.PRESET_FULL_RECT, Rect2(22, 14, -44, -28))
	back.add_child(column)
	column.add_child(UI.text("STANDINGS", 24, UI.DIM, true))
	for i in order.size():
		var entry := order[i]
		var row := HBoxContainer.new()
		var color: Color = UI.SIGN if entry.player else UI.PAPER
		var number := UI.text(Race.ORDINALS[i], 27, UI.MEDALS[3 - i] if i < 3 else UI.DIM, true)
		number.custom_minimum_size.x = 70
		row.add_child(number)
		var name_ := UI.text(entry.who, 27, color, true)
		name_.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_)
		row.add_child(UI.text(Scores.clock(entry.time) if entry.time > 0.0 else "still driving", 22, color if entry.time > 0.0 else UI.DIM))
		column.add_child(row)
	UI.enter(back, Vector2(40, 0), 0.25)


## Only a small sign and what the keys do, over the replay.
func open_replay(title: String) -> void:
	_new_page(0.0)
	var sign_ := UI.chip(title, 30, UI.RED, UI.PAPER, true)
	sign_.position = Vector2(40, 30)
	_page.add_child(sign_)
	_page.add_child(UI.footer([["C", "Next camera"], ["ESC", "Stop"]]))


func close() -> void:
	visible = false


func focus_first() -> void:
	if visible and is_instance_valid(_first):
		_first.grab_focus()


func _new_page(dark: float) -> void:
	if _page:
		remove_child(_page)
		_page.queue_free()
	visible = true
	_page = Control.new()
	_page.set_anchors_preset(Control.PRESET_FULL_RECT)
	_page.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_page)
	var shade := ColorRect.new()
	shade.color = Color(UI.INK, dark)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_page.add_child(shade)


func _list(items: Array, top: float, font_size: int, left := 46.0) -> void:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	UI.place(column, Control.PRESET_TOP_LEFT, Rect2(left, top, 500, 10))
	_page.add_child(column)
	_first = null
	for i in items.size():
		var button := UI.nav(items[i][0], items[i][1], font_size)
		column.add_child(button)
		button.modulate.a = 0.0
		button.create_tween().tween_property(button, "modulate:a", 1.0, 0.16).set_delay(0.05 * i)
		if _first == null:
			_first = button
	focus_first()


func _corner(chips: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	row.alignment = BoxContainer.ALIGNMENT_END
	UI.place(row, Control.PRESET_TOP_RIGHT, Rect2(-640, 40, 604, 44))
	_page.add_child(row)
	for entry: Array in chips:
		row.add_child(UI.chip(entry[0], 23, entry[1], entry[2], true))
