class_name UI
extends RefCounted
## The look of every screen: two main colours, one road-sign typeface, slanted shapes, and the black and white
## painted kerb found along Indonesian roads.

const INK := Color(0.045, 0.055, 0.075)
const PAPER := Color(0.965, 0.95, 0.91)
const SIGN := Color(1.0, 0.77, 0.0)            # Road-sign yellow: whatever is selected or matters now.
const RED := Color(1.0, 0.24, 0.18)
const NITRO := Color(0.20, 0.82, 1.0)
const GREEN := Color(0.27, 0.88, 0.53)
const DIM := Color(0.965, 0.95, 0.91, 0.62)
const MEDALS := [Color(0.965, 0.95, 0.91), Color(0.90, 0.56, 0.33), Color(0.80, 0.86, 0.94), Color(1.0, 0.77, 0.0)]
const SLANT := 0.20

static var _fonts := {}


## `display` is the heavy slanted face for titles and numbers; the other one is for reading.
static func font(display: bool) -> Font:
	if not _fonts.has(display):
		var face := SystemFont.new()
		# Bahnschrift is the German road-sign typeface that comes with Windows.
		face.font_names = PackedStringArray(["Bahnschrift", "DIN Condensed", "Arial Narrow", "Arial"])
		face.font_weight = 700 if display else 600
		face.font_stretch = 75 if display else 87
		face.multichannel_signed_distance_field = false
		var look := FontVariation.new()
		look.base_font = face
		look.variation_opentype = {"wght": 700 if display else 600, "wdth": 75 if display else 87}
		if display:
			look.variation_transform = Transform2D(Vector2(1.0, SLANT), Vector2(0, 1), Vector2.ZERO)
			look.spacing_glyph = 1
		_fonts[display] = look
	return _fonts[display]


static func text(content: String, font_size: int, color := PAPER, display := false) -> Label:
	var label := Label.new()
	label.text = content
	label.add_theme_font_override("font", font(display))
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func box(color: Color, slanted := true, margin := Vector2(16, 7)) -> StyleBoxFlat:
	var look := StyleBoxFlat.new()
	look.bg_color = color
	look.anti_aliasing_size = 0.7
	if slanted:
		look.skew = Vector2(SLANT, 0)
	look.content_margin_left = margin.x
	look.content_margin_right = margin.x
	look.content_margin_top = margin.y
	look.content_margin_bottom = margin.y
	return look


## A small slanted tag with text.
static func chip(content: String, font_size: int, back := INK, color := PAPER, display := false) -> PanelContainer:
	var tag := PanelContainer.new()
	tag.add_theme_stylebox_override("panel", box(back, true, Vector2(14, 4)))
	tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := text(content, font_size, color, display)
	label.name = "Text"
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tag.add_child(label)
	return tag


## A chip that names a key, and the gamepad button instead when a gamepad is used. `sentence` holds one %s.
static func key_chip(sentence: String, key: String, font_size: int, back: Color, color: Color) -> PanelContainer:
	var tag := chip(sentence % Controls.key_name(key), font_size, back, color)
	tag.set_meta("key", key)
	tag.set_meta("sentence", sentence)
	tag.add_to_group("key_hints")
	return tag


static func refresh_keys(tree: SceneTree) -> void:
	for tag: PanelContainer in tree.get_nodes_in_group("key_hints"):
		set_chip(tag, tag.get_meta("sentence") % Controls.key_name(tag.get_meta("key")))


static func set_chip(tag: PanelContainer, content: String) -> void:
	(tag.get_child(0) as Label).text = content


## Puts a control at a fixed distance from a corner or edge of the screen.
static func place(what: Control, corner: Control.LayoutPreset, area: Rect2) -> void:
	what.set_anchors_preset(corner)
	what.offset_left = area.position.x
	what.offset_top = area.position.y
	what.offset_right = area.end.x
	what.offset_bottom = area.end.y


## A dark plate that keeps text readable over a busy street.
static func plate(area: Rect2, corner: Control.LayoutPreset, strength := 0.80) -> Panel:
	var back := Panel.new()
	back.add_theme_stylebox_override("panel", box(Color(INK, strength), false))
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(back, corner, area)
	return back


## Dark on the left, fading evenly to nothing.
static func side_shade(wide: float, strength: float) -> TextureRect:
	var fade := Gradient.new()
	fade.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
	fade.offsets = PackedFloat32Array([0.0, 0.35, 0.7, 1.0])
	fade.colors = PackedColorArray([Color(INK, strength), Color(INK, strength * 0.82), Color(INK, strength * 0.25), Color(INK, 0.0)])
	var image := GradientTexture2D.new()
	image.gradient = fade
	image.width = 512
	image.height = 4
	var side := TextureRect.new()
	side.texture = image
	side.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	side.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(side, Control.PRESET_LEFT_WIDE, Rect2(0, 0, wide, 0))
	return side


## Big words in a list. The chosen one turns into a yellow sign.
static func nav(label: String, action: Callable, font_size := 34) -> Button:
	var button := Button.new()
	button.text = label.to_upper()
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	button.add_theme_font_override("font", font(true))
	button.add_theme_font_size_override("font_size", font_size)
	var clear := box(Color(0, 0, 0, 0), true, Vector2(18, 3))
	for look: String in ["normal", "hover", "disabled"]:
		button.add_theme_stylebox_override(look, clear)
	for look: String in ["focus", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(look, box(SIGN, true, Vector2(18, 3)))
	_colours(button)
	_bring_to_life(button, action)
	return button


## A solid button, for sliders, tiles and dialogs.
static func style(button: Button, back := Color(0.12, 0.14, 0.18, 0.94)) -> void:
	button.add_theme_font_override("font", font(false))
	for look: String in ["normal", "hover"]:
		button.add_theme_stylebox_override(look, box(back))
	button.add_theme_stylebox_override("disabled", box(Color(back, 0.45)))
	for look: String in ["focus", "pressed", "hover_pressed"]:
		button.add_theme_stylebox_override(look, box(SIGN))
	_colours(button)


static func _colours(button: Button) -> void:
	button.add_theme_color_override("font_color", PAPER)
	button.add_theme_color_override("font_hover_color", PAPER)
	button.add_theme_color_override("font_disabled_color", Color(PAPER, 0.30))
	for state: String in ["font_focus_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(state, INK)
	# The yellow sign is drawn behind the words, not over them.
	button.add_theme_constant_override("draw_focus_behind", 1)


static func _bring_to_life(button: Button, action: Callable) -> void:
	button.pressed.connect(action)
	button.pressed.connect(sound.bind("select", -16.0))
	button.mouse_entered.connect(func() -> void: if not button.disabled and not Controls.pad_used: button.grab_focus())
	button.focus_entered.connect(func() -> void:
		sound("click", -20.0)
		_grow(button, 1.07))
	button.focus_exited.connect(func() -> void: _grow(button, 1.0))


static func _grow(what: Control, to: float) -> void:
	if not what.is_inside_tree():
		return
	what.pivot_offset = Vector2(0, what.size.y / 2.0)
	what.create_tween().tween_property(what, "scale", Vector2.ONE * to, 0.10).set_ease(Tween.EASE_OUT)


static func sound(clip: String, volume_db: float) -> void:
	if GameAudio.current:
		GameAudio.current.play(clip, volume_db)


## Slides and fades something in.
static func enter(what: CanvasItem, from := Vector2(-36, 0), delay := 0.0) -> void:
	if not what.is_inside_tree():
		return
	var home: Vector2 = what.position
	what.position = home + from
	what.modulate.a = 0.0
	var move := what.create_tween().set_parallel()
	move.tween_property(what, "position", home, 0.28).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	move.tween_property(what, "modulate:a", 1.0, 0.20).set_delay(delay)


## The dark bar along the bottom with what the keys do: [["Enter", "Start"], ...].
static func footer(hints: Array, note := "") -> Control:
	var bar := ColorRect.new()
	bar.color = Color(INK, 0.92)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(bar, Control.PRESET_BOTTOM_WIDE, Rect2(0, -46, 0, 46))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	place(row, Control.PRESET_FULL_RECT, Rect2(56, 0, -76, 0))
	bar.add_child(row)
	for hint: Array in hints:
		var key := key_chip("%s", hint[0], 15, PAPER, INK)
		key.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(key)
		row.add_child(text(hint[1] + "    ", 17, DIM))
	if note != "":
		var gap := Control.new()
		gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(gap)
		row.add_child(text(note, 13, DIM))
	return bar


## Black and white kerb stones, the signature of these screens.
class Kerb extends Control:
	var stone := 26.0

	func _init(room := Vector2(300, 9)) -> void:
		custom_minimum_size = room
		size = room
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var lean := size.y * UI.SLANT * 2.0
		var x := 0.0
		var white := true
		while x < size.x:
			var end := minf(x + stone, size.x)
			draw_colored_polygon(PackedVector2Array([Vector2(x + lean, 0), Vector2(end + lean, 0), Vector2(end, size.y), Vector2(x, size.y)]),
				UI.PAPER if white else UI.INK)
			white = not white
			x = end


## A row of slanted segments that fills up: nitro, statistics, upgrade levels.
class Segments extends Control:
	var count := 10
	var value := 0.0
	var better := 0.0            # Shown in green beyond the value.
	var color := UI.PAPER
	var gap := 3.0

	func _init(room: Vector2, segments: int, fill: Color) -> void:
		custom_minimum_size = room
		size = room
		count = segments
		color = fill
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func show_value(now: float, then := 0.0) -> void:
		value = now
		better = then
		queue_redraw()

	func _draw() -> void:
		var lean := size.y * UI.SLANT
		var wide := (size.x - lean - gap * (count - 1)) / count
		for i in count:
			var x := i * (wide + gap)
			_piece(x, wide, lean, Color(UI.PAPER, 0.16))
			var full := clampf(better * count - i, 0.0, 1.0)
			if full > 0.0:
				_piece(x, wide * full, lean, UI.GREEN)
			full = clampf(value * count - i, 0.0, 1.0)
			if full > 0.0:
				_piece(x, wide * full, lean, color)

	func _piece(x: float, wide: float, lean: float, paint: Color) -> void:
		draw_colored_polygon(PackedVector2Array([Vector2(x + lean, 0), Vector2(x + lean + wide, 0), Vector2(x + wide, size.y), Vector2(x, size.y)]), paint)
