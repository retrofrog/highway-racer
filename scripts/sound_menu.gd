class_name SoundMenu
extends CanvasLayer
## Volume, vibration, resolution and graphics. Opens from the menus, or with O.
## Works with mouse, keyboard and gamepad. Changes are heard at once and saved on closing.

signal hints_reset
signal closed
signal display_changed

const ROWS := {"Master": "Master volume", "Music": "Music", "Engine": "Engine", "Effects": "Effects, wind and road"}

var is_open := false
var sliders := {}
var _audio: GameAudio
var _panel: PanelContainer
var _mute: Button
var _shake: HSlider
var _pad_line: Label
var _choices := {}                  # Rows with a few options: {button, names, get, set}.
var _numbers := {}
var _next_sample := 0


func setup(audio: GameAudio) -> void:
	_audio = audio
	_build_panel()


## Shows whether a gamepad is seen and heard, so a silent one is easy to tell from a broken game.
func _process(_delta: float) -> void:
	if is_open and _pad_line:
		_pad_line.text = Controls.status()


func open() -> void:
	if is_open:
		return
	is_open = true
	for bus: String in sliders:
		sliders[bus].set_value_no_signal(_audio.volumes[bus] * 100.0)
		_numbers[bus].text = "%d%%" % roundi(_audio.volumes[bus] * 100.0)
	_shake.set_value_no_signal(Controls.vibration * 100.0)
	_numbers["Vibration"].text = "%d%%" % roundi(_shake.value)
	sync_mute()
	_show_choices()
	_audio.preview = true
	_panel.visible = true
	sliders["Master"].grab_focus()


func close() -> void:
	if not is_open:
		return
	is_open = false
	_audio.preview = false
	_audio.save_settings()
	Controls.save_settings()
	_panel.visible = false
	closed.emit()


func _input(event: InputEvent) -> void:
	if is_open and (event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")
			or event.is_action_pressed("sound_menu")):
		close()
		get_viewport().set_input_as_handled()


## Switching tips on again also shows those you have seen.
func _set_hints(i: int) -> void:
	Hints.on = i == 0
	Hints.save(Hints.on, [])
	hints_reset.emit()


func _build_panel() -> void:
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(centre)
	_panel = PanelContainer.new()
	_panel.visible = false
	var style := UI.box(Color(UI.INK, 0.97), false, Vector2(40, 30))
	style.border_color = UI.SIGN
	style.border_width_left = 8
	_panel.add_theme_stylebox_override("panel", style)
	centre.add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 7)
	_panel.add_child(column)
	column.add_child(UI.text("SETTINGS", 50, UI.PAPER, true))
	column.add_child(UI.Kerb.new(Vector2(330, 9)))
	for bus: String in ROWS:
		sliders[bus] = _slider_row(column, bus, ROWS[bus])
		sliders[bus].value_changed.connect(_on_slider.bind(bus))
	_choice_row(column, "Screen", ["FULL SCREEN", "WINDOW"], func() -> int: return 0 if Display.full_screen else 1, func(i: int) -> void: Display.full_screen = i == 0)
	_choice_row(column, "Resolution", range(Display.SIZES.size()).map(Display.size_name), func() -> int: return Display.size, func(i: int) -> void: Display.size = i)
	_choice_row(column, "Graphics", Display.QUALITIES, func() -> int: return Display.quality, func(i: int) -> void: Display.quality = i)
	_choice_row(column, "Info on screen", ["CLEAN", "EVERYTHING"], func() -> int: return int(Hud.full), func(i: int) -> void: Hud.full = i == 1)
	_choice_row(column, "Tips", ["ON", "OFF"], func() -> int: return 0 if Hints.on else 1, _set_hints)
	_shake = _slider_row(column, "Vibration", "Controller vibration")
	_shake.value_changed.connect(_on_vibration)
	_pad_line = _text("", 18, 690)
	_pad_line.modulate = Color(1, 1, 1, 0.72)
	column.add_child(_pad_line)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	_mute = _button("", _audio.toggle_mute)
	_mute.pressed.connect(sync_mute)
	_mute.custom_minimum_size.x = 220
	buttons.add_child(_mute)
	buttons.add_child(_button("Reset", _reset))
	buttons.add_child(_button("Done", close))
	column.add_child(buttons)


## A row with a few options. Left and right step through them, so does a click or Enter.
func _choice_row(column: VBoxContainer, label: String, names: Array, get_: Callable, set_: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.add_child(_text(label, 24, 280))
	var button := Button.new()
	button.custom_minimum_size = Vector2(410, 36)
	button.add_theme_font_size_override("font_size", 21)
	UI.style(button, Color(UI.PAPER, 0.10))
	for look: String in ["normal", "hover", "focus", "pressed", "hover_pressed"]:
		var box := button.get_theme_stylebox(look).duplicate() as StyleBoxFlat
		box.content_margin_top = 3
		box.content_margin_bottom = 3
		button.add_theme_stylebox_override(look, box)
	row.add_child(button)
	column.add_child(row)
	_choices[label] = {"button": button, "names": names, "get": get_, "set": set_}
	button.pressed.connect(step_choice.bind(label, 1))
	button.gui_input.connect(func(event: InputEvent) -> void:
		for way: Array in [["ui_left", -1], ["ui_right", 1]]:
			if event.is_action_pressed(way[0]):
				step_choice(label, way[1])
				button.accept_event())


func step_choice(label: String, way: int) -> void:
	var choice: Dictionary = _choices[label]
	choice.set.call(posmod(choice.get.call() + way, choice.names.size()))
	UI.sound("click", -18.0)
	Display.save_settings()
	_show_choices()
	display_changed.emit()


func _show_choices() -> void:
	for label: String in _choices:
		var choice: Dictionary = _choices[label]
		choice.button.text = "<   %s   >" % choice.names[choice.get.call()]


func _slider_row(column: VBoxContainer, id: String, label: String) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 20)
	row.add_child(_text(label, 24, 280))
	var slider := HSlider.new()
	slider.max_value = 100
	slider.step = 5
	slider.custom_minimum_size = Vector2(320, 30)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(slider)
	_style_slider(slider)
	_numbers[id] = _text("", 24, 70)
	_numbers[id].horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_numbers[id])
	# The row being changed lights up, which helps on keyboard and gamepad.
	slider.focus_entered.connect(row.set_modulate.bind(UI.SIGN))
	slider.focus_exited.connect(row.set_modulate.bind(Color.WHITE))
	column.add_child(row)
	return slider


func _on_vibration(value: float) -> void:
	Controls.vibration = value / 100.0
	_numbers["Vibration"].text = "%d%%" % roundi(value)
	Controls.bump(0.6, 0.6, 0.2)


func sync_mute() -> void:
	_mute.text = "Unmute  (M)" if _audio.muted else "Mute all  (M)"


func _on_slider(value: float, bus: String) -> void:
	_audio.set_volume(bus, value / 100.0)
	_numbers[bus].text = "%d%%" % roundi(value)
	# A short sample of the event sounds, but not one for every step of a drag.
	if bus == "Effects" and Time.get_ticks_msec() > _next_sample:
		_next_sample = Time.get_ticks_msec() + 350
		_audio.play("whoosh", -4.0)


func _reset() -> void:
	for bus: String in sliders:
		sliders[bus].value = GameAudio.DEFAULT_VOLUMES[bus] * 100.0
	_shake.value = 80
	_audio.set_muted(false)
	sync_mute()


func _button(label: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(150, 48)
	button.add_theme_font_size_override("font_size", 24)
	button.pressed.connect(action)
	button.pressed.connect(UI.sound.bind("select", -16.0))
	UI.style(button)
	return button


func _style_slider(slider: HSlider) -> void:
	var track := UI.box(Color(UI.PAPER, 0.18), true, Vector2(0, 5))
	var filled := UI.box(UI.PAPER, true, Vector2(0, 5))
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)


func _text(content: String, font_size: int, width: float) -> Label:
	var label := UI.text(content, font_size)
	label.custom_minimum_size.x = width
	return label
