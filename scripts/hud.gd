class_name Hud
extends CanvasLayer
## What you see while driving. Big speed bottom right, one thin line of facts top left, the route top right.
## Everything else only appears when it matters.

var _streaks: ColorRect
var _dial: Dial
var _bend: BendSign
var _route_bar: RouteBar
var _map: RouteMap
var _place: PanelContainer
var _name: PanelContainer
var _time: PanelContainer
var _goal: PanelContainer
var _chase: PanelContainer
var _popup: PanelContainer
var _blink: ColorRect
var _popup_tween: Tween
var _crash: Label
var _board: Board
var _names: Names
var _retry: PanelContainer
var _combo: Combo
var _facts: HBoxContainer
var _hint: PanelContainer
var _hint_tween: Tween
var _shape := ""                 # The layout that is on screen now.
var _popup_size := 1.0

static var full := false         # Setting: everything on screen, or only what you need.


func _ready() -> void:
	_streaks = ColorRect.new()
	_streaks.set_anchors_preset(Control.PRESET_FULL_RECT)
	_streaks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var streak_material := ShaderMaterial.new()
	streak_material.shader = load("res://shaders/speed_lines.gdshader")
	_streaks.material = streak_material
	add_child(_streaks)

	var facts := HBoxContainer.new()
	facts.add_theme_constant_override("separation", 5)
	UI.place(facts, Control.PRESET_TOP_LEFT, Rect2(30, 22, 700, 44))
	add_child(facts)
	_facts = facts
	_name = UI.chip("", 19, Color(UI.INK, 0.88))
	_time = UI.chip("", 30, Color(UI.INK, 0.88), UI.PAPER, true)
	_goal = UI.chip("", 26, UI.SIGN, UI.INK, true)
	_chase = UI.chip("", 17, Color(UI.INK, 0.88))
	_time.custom_minimum_size.x = 132
	for tag: PanelContainer in [_goal, _time, _name, _chase]:
		facts.add_child(tag)
	_route_bar = RouteBar.new()
	UI.place(_route_bar, Control.PRESET_TOP_LEFT, Rect2(26, 74, 460, 40))
	add_child(_route_bar)

	_map = RouteMap.new()
	_map.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.place(_map, Control.PRESET_TOP_RIGHT, Rect2(-240, 14, 220, 124))
	add_child(_map)
	_place = UI.chip("", 17, Color(UI.INK, 0.88))
	UI.place(_place, Control.PRESET_TOP_RIGHT, Rect2(-30, 142, 0, 30))
	_place.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	add_child(_place)

	_names = Names.new()
	_names.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_names)
	move_child(_names, 1)
	_board = Board.new()
	UI.place(_board, Control.PRESET_TOP_LEFT, Rect2(26, 128, 236, 170))
	add_child(_board)
	_dial = Dial.new()
	UI.place(_dial, Control.PRESET_BOTTOM_RIGHT, Rect2(-392, -196, 372, 176))
	add_child(_dial)

	_combo = Combo.new()
	UI.place(_combo, Control.PRESET_BOTTOM_RIGHT, Rect2(-372, -262, 340, 58))
	add_child(_combo)
	_bend = BendSign.new()
	UI.place(_bend, Control.PRESET_CENTER_TOP, Rect2(-100, 160, 200, 56))
	add_child(_bend)
	_popup = UI.chip("", 32, Color(UI.INK, 0.88), UI.PAPER, true)
	UI.place(_popup, Control.PRESET_CENTER_TOP, Rect2(0, 100, 0, 48))
	_popup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_popup.modulate.a = 0.0
	add_child(_popup)

	_hint = UI.chip("", 25, Color(UI.INK, 0.86))
	UI.place(_hint, Control.PRESET_CENTER_BOTTOM, Rect2(0, -196, 0, 42))
	_hint.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hint.modulate.a = 0.0
	add_child(_hint)
	_crash = UI.text("CRASH", 170, UI.PAPER, true)
	_crash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crash.add_theme_color_override("font_shadow_color", Color(UI.INK, 0.9))
	_crash.add_theme_constant_override("shadow_offset_x", 7)
	_crash.add_theme_constant_override("shadow_offset_y", 7)
	UI.place(_crash, Control.PRESET_CENTER_TOP, Rect2(-420, 150, 840, 200))
	add_child(_crash)
	_retry = UI.key_chip("%s    TRY AGAIN", "R  /  ENTER", 21, UI.SIGN, UI.INK)
	UI.place(_retry, Control.PRESET_CENTER_TOP, Rect2(0, 356, 0, 38))
	_retry.grow_horizontal = Control.GROW_DIRECTION_BOTH
	add_child(_retry)
	show_crash(false)


## For half a screen: messages come below the board instead of beside it.
func make_narrow() -> void:
	UI.place(_popup, Control.PRESET_CENTER_TOP, Rect2(0, 212, 0, 48))
	UI.place(_bend, Control.PRESET_CENTER_TOP, Rect2(-100, 272, 200, 56))


## Lays everything out: clean by default, with more in split screen or when chosen in the settings.
func fit_view(split: bool, seat: bool) -> void:
	_streaks.visible = _streaks.visible and not seat              # Nothing in front of the windscreen.
	var shape := "split" if split else "full" if full else "seat" if seat else "clean"
	if shape == _shape:
		return
	_shape = shape
	var all := split or full
	for part: Control in [_map, _place, _name, _chase]:
		part.modulate.a = 1.0 if all else 0.0
	_route_bar.thin = not all
	if all:
		UI.place(_route_bar, Control.PRESET_TOP_LEFT, Rect2(26, 74, 460, 40))
	else:
		UI.place(_route_bar, Control.PRESET_TOP_WIDE, Rect2(0, 0, 0, 4))
	_facts.scale = Vector2.ONE * (1.0 if all else 0.74)
	_facts.position = Vector2(30, 22) if all else Vector2(22, 16)
	_dial.small = not all
	_dial.numbers = true
	_dial.scale = Vector2.ONE * (1.0 if all else 0.60)
	_dial.pivot_offset = Vector2(372, 176)
	_dial.queue_redraw()
	_combo.scale = Vector2.ONE * (1.0 if all else 0.72)
	_combo.pivot_offset = Vector2(340, 58)
	UI.place(_combo, Control.PRESET_BOTTOM_RIGHT, Rect2(-372, -262, 340, 58) if all else Rect2(-366, -158, 340, 58))
	_popup_size = 1.0 if all else 0.66
	if not split:
		UI.place(_popup, Control.PRESET_CENTER_TOP, Rect2(0, 100 if all else 12, 0, 48))
		UI.place(_bend, Control.PRESET_CENTER_TOP, Rect2(-100, 160 if all else 62, 200, 56))
		_popup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_bend.scale = Vector2.ONE * (1.0 if all else 0.62)
	_bend.pivot_offset = Vector2(100, 0)


func setup(route: Route) -> void:
	_map.route = route
	_route_bar.route = route


func show_racers(racers: Array[Racer]) -> void:
	_route_bar.racers = racers


func route() -> Route:
	return _map.route


## `facts`: what you drive, the time, and what to aim for.
func show_drive(car: PlayerCar, facts: Array, distance: float) -> void:
	_dial.speed = car.speed * 3.6
	_dial.gear = car.gear + 1
	_dial.revs = car.rpm / PlayerCar.MAX_RPM
	_dial.nitro = car.nitro
	_dial.nitro_on = car.nitro_on
	_dial.queue_redraw()
	UI.set_chip(_name, facts[0])
	UI.set_chip(_time, facts[1])
	UI.set_chip(_goal, facts[2])
	UI.set_chip(_chase, facts[3])
	_chase.visible = facts[3] != ""
	_map.show_progress(maxf(distance, 0.1))
	_route_bar.at = distance
	_route_bar.queue_redraw()
	var place: String = _map.route.checkpoints[_map.route.checkpoint_before(fposmod(distance, _map.route.length))].name
	UI.set_chip(_place, place)
	var rush := maxf(car.boost, clampf((car.speed - 46.0) / 50.0, 0.0, 1.0) * 0.60)
	_streaks.visible = rush > 0.01
	_streaks.material.set_shader_parameter("strength", rush)


## Who is where: on the board at the left in split screen, and above the other car.
func show_standings(order: Array, player_at: float, camera: Camera3D, board := true, names := true) -> void:
	_board.visible = board and not order.is_empty()
	_names.visible = names and not order.is_empty()
	_names.numbered = board
	if order.is_empty():
		return
	_board.order = order
	_board.player_at = player_at
	_board.queue_redraw()
	_names.order = order
	_names.player_at = player_at
	_names.camera = camera
	_names.queue_redraw()


## The chip with the ghost: green in front of it, red behind it.
func show_lead(behind: float) -> void:
	(_goal.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = UI.SIGN if absf(behind) < 0.05 else UI.GREEN if behind < 0.0 else UI.RED


func show_bend(curve: float, too_fast: bool) -> void:
	_bend.visible = curve != 0.0
	_bend.right = curve > 0.0
	_bend.count = 3 if absf(curve) > 1.0 / 165.0 else 2 if absf(curve) > 1.0 / 230.0 else 1
	_bend.too_fast = too_fast
	_bend.queue_redraw()


func show_crash(on: bool, can_retry := true) -> void:
	if on and not _crash.visible:
		_crash.pivot_offset = _crash.size / 2.0
		_crash.scale = Vector2.ONE * 1.5
		create_tween().tween_property(_crash, "scale", Vector2.ONE, 0.16).set_ease(Tween.EASE_OUT)
	_crash.visible = on
	_retry.visible = on and can_retry


## `left`: share of the time to the next near miss that remains.
func show_combo(count: int, level: int, left: float) -> void:
	_combo.visible = count > 1
	if count > _combo.count:
		_combo.pop = 1.0
	_combo.count = count
	_combo.level = level
	_combo.left = left
	if _combo.visible:
		_combo.queue_redraw()


func show_near_miss(gap: float) -> void:
	show_popup("SO CLOSE!" if gap < 0.35 else "NEAR MISS", UI.NITRO, 0.55)


func show_hint(content: String, seconds: float) -> void:
	UI.set_chip(_hint, content)
	_hint.reset_size()
	if _hint_tween:
		_hint_tween.kill()
	_hint_tween = create_tween()
	_hint_tween.tween_property(_hint, "modulate:a", 1.0, 0.2)
	_hint_tween.tween_interval(seconds)
	_hint_tween.tween_property(_hint, "modulate:a", 0.0, 0.4)


## The screen goes black for a blink, when the car is put back on the road.
func blink() -> void:
	if _blink == null:
		_blink = ColorRect.new()
		_blink.color = Color.BLACK
		_blink.set_anchors_preset(Control.PRESET_FULL_RECT)
		_blink.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(_blink)
		move_child(_blink, 0)
	_blink.modulate.a = 1.0
	create_tween().tween_property(_blink, "modulate:a", 0.0, 0.45)


func show_popup(content: String, color: Color, seconds: float) -> void:
	UI.set_chip(_popup, content)
	(_popup.get_child(0) as Label).add_theme_color_override("font_color", color)
	_popup.modulate.a = 1.0 if content != "" else 0.0
	_popup.reset_size()                                            # Or it stays as wide as the longest text so far.
	_popup.pivot_offset = _popup.size / 2.0
	if _popup_tween:
		_popup_tween.kill()
	_popup_tween = create_tween()
	_popup.scale = Vector2.ONE * 1.18 * _popup_size
	_popup_tween.tween_property(_popup, "scale", Vector2.ONE * _popup_size, 0.10)
	_popup_tween.tween_interval(seconds)
	_popup_tween.tween_property(_popup, "modulate:a", 0.0, 0.30)


## Speed, gear, engine revs and nitro.
class Dial extends Control:
	const BARS := 26

	var speed := 0.0
	var gear := 1
	var revs := 0.0
	var nitro := 0.0
	var nitro_on := false
	var small := false
	var numbers := true

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _slab(area: Rect2, paint: Color) -> void:
		var lean := area.size.y * UI.SLANT
		draw_colored_polygon(PackedVector2Array([area.position + Vector2(lean, 0), Vector2(area.end.x, area.position.y) + Vector2(lean, 0),
			area.end, Vector2(area.position.x, area.end.y)]), paint)

	## Only the speed and the nitro, without a plate behind them.
	func _draw_small() -> void:
		var face := UI.font(true)
		if numbers:
			var digits := "%d" % roundi(speed)
			var room := face.get_string_size(digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 104).x
			var spot := Vector2(size.x - 100 - room, 127)
			draw_string_outline(face, spot, digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 104, 14, Color(UI.INK, 0.75))
			draw_string(face, spot, digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 104, UI.PAPER)
			draw_string_outline(UI.font(false), Vector2(size.x - 92, 127), "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, 8, Color(UI.INK, 0.75))
			draw_string(UI.font(false), Vector2(size.x - 92, 127), "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, UI.PAPER)
		_slab(Rect2(8, 146, size.x - 50, 18), Color(UI.INK, 0.55))
		if nitro > 0.01:
			_slab(Rect2(10, 148, (size.x - 54) * nitro, 14), UI.PAPER if nitro_on else UI.RED if nitro < PlayerCar.NITRO_MINIMUM else UI.NITRO)

	func _draw() -> void:
		if small:
			_draw_small()
			return
		_slab(Rect2(0, 38, size.x - 36, size.y - 38), Color(UI.INK, 0.80))
		# Revs climb along the top edge and turn red when it is about to change up.
		var wide := (size.x - 50.0) / BARS
		for i in BARS:
			var share := float(i) / (BARS - 1)
			var tall := 9.0 + 25.0 * share * share
			var lit := revs >= share * 0.98
			var paint := UI.RED if share > 0.84 else UI.PAPER
			_slab(Rect2(26 + i * wide, 34 - tall, wide - 3.0, tall), paint if lit else Color(UI.INK, 0.55))
		var face := UI.font(true)
		var digits := "%d" % roundi(speed)
		var room := face.get_string_size(digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 104).x
		draw_string(face, Vector2(size.x - 100 - room, 127), digits, HORIZONTAL_ALIGNMENT_LEFT, -1, 104, UI.PAPER)
		draw_string(UI.font(false), Vector2(size.x - 92, 127), "KM/H", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, UI.DIM)
		_slab(Rect2(22, 60, 50, 62), UI.SIGN)
		var number := str(gear)
		var half := face.get_string_size(number, HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x / 2.0
		draw_string(face, Vector2(51 - half, 110), number, HORIZONTAL_ALIGNMENT_LEFT, -1, 52, UI.INK)
		# Nitro: ten pieces. White hot while burning, red when too empty to light.
		var paint := UI.PAPER if nitro_on else UI.RED if nitro < PlayerCar.NITRO_MINIMUM else UI.NITRO
		var piece := (size.x - 62.0) / 10.0
		for i in 10:
			var full := clampf(nitro * 10.0 - i, 0.0, 1.0)
			_slab(Rect2(12 + i * piece, 146, piece - 4.0, 15), Color(UI.PAPER, 0.14))
			if full > 0.02:
				_slab(Rect2(12 + i * piece, 146, (piece - 4.0) * full, 15), paint)


## Near misses in a row: what they multiply, how many, and how long you have for the next one.
class Combo extends Control:
	const COLORS := [UI.PAPER, UI.PAPER, UI.NITRO, UI.GREEN, UI.SIGN, UI.RED]
	var count := 0
	var level := 1
	var left := 0.0
	var pop := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		pop = move_toward(pop, 0.0, 0.08)
		var color: Color = COLORS[mini(level, 5)]
		var tall := 46 + int(14.0 * pop)
		draw_string_outline(UI.font(true), Vector2(0, 42), "x%d" % level, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, 10, Color(UI.INK, 0.9))
		draw_string(UI.font(true), Vector2(0, 42), "x%d" % level, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, color)
		var words := "%d NEAR MISSES" % count
		draw_string_outline(UI.font(true), Vector2(86, 34), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, 8, Color(UI.INK, 0.9))
		draw_string(UI.font(true), Vector2(86, 34), words, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, UI.PAPER)
		draw_rect(Rect2(86, 42, 220, 7), Color(UI.INK, 0.7))
		draw_rect(Rect2(86, 42, 220 * left, 7), color)


## Both players in order, with how far the other one is from you.
class Board extends Control:
	const ROW := 27.0

	var order := []
	var player_at := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var face := UI.font(true)
		for i in order.size():
			var entry: Dictionary = order[i]
			var top := i * ROW
			var lean := ROW * UI.SLANT
			var shape := PackedVector2Array([Vector2(lean, top), Vector2(size.x, top), Vector2(size.x - lean, top + ROW - 2), Vector2(0, top + ROW - 2)])
			draw_colored_polygon(shape, UI.SIGN if entry.player else Color(UI.INK, 0.68))
			var ink: Color = UI.INK if entry.player else UI.PAPER
			draw_string(face, Vector2(12, top + 20), str(i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 20, ink)
			draw_rect(Rect2(33, top + 5, 5, ROW - 12), UI.INK if entry.player else entry.color)
			draw_string(face, Vector2(46, top + 20), entry.who, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, ink)
			var metres: float = entry.at - player_at
			var gap: String = "" if entry.player else Scores.clock(entry.time) if entry.time > 0.0 else ("%+d M" % roundi(metres) if absf(metres) < 995.0 else "%+.1f KM" % (metres / 1000.0))
			var wide := UI.font(false).get_string_size(gap, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string(UI.font(false), Vector2(size.x - 14 - wide, top + 19), gap, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)


## A name above the ghost or the other player, when in sight. Labels that would overlap move up.
class Names extends Control:
	var order := []
	var player_at := 0.0
	var numbered := true
	var camera: Camera3D

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var face := UI.font(true)
		var used: Array[Rect2] = []
		var near_first := range(order.size())
		near_first.sort_custom(func(a: int, b: int) -> bool: return absf(order[a].at - player_at) < absf(order[b].at - player_at))
		for i: int in near_first:
			var racer: Racer = order[i].racer
			if racer == null or not is_instance_valid(racer) or not racer.visible or order[i].time > 0.0:
				continue
			var above := racer.model.global_position + Vector3.UP * (racer.model.size.y + 0.35)
			if camera.is_position_behind(above):
				continue
			var spot := camera.unproject_position(above)
			if spot.x < -40.0 or spot.x > size.x + 40.0:
				continue
			var away := absf(order[i].at - player_at)
			var tall := int(lerpf(21.0, 15.0, clampf(away / 300.0, 0.0, 1.0)))
			var text: String = "%d  %s" % [i + 1, order[i].who] if numbered else order[i].who
			var wide := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall).x + 18.0
			var area := Rect2(clampf(spot.x - wide / 2.0, 4.0, size.x - wide - 4.0), spot.y - tall - 12.0, wide, tall + 8.0)
			var moved := true
			while moved:
				moved = false
				for other in used:
					if area.intersects(other):
						area.position.y = other.position.y - area.size.y - 3.0
						moved = true
			used.append(area)
			draw_line(Vector2(spot.x, area.end.y), spot, Color(order[i].color, 0.9), 2.0)
			draw_rect(area, Color(UI.INK, 0.82))
			draw_rect(Rect2(area.position, Vector2(4, area.size.y)), order[i].color)
			draw_string(face, area.position + Vector2(11, tall + 1.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, tall, UI.PAPER)


## A road sign with one to three arrows for the next bend.
class BendSign extends Control:
	var right := true
	var count := 1
	var too_fast := false

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var wide := 26.0 + count * 38.0
		var left := (size.x - wide) / 2.0
		draw_rect(Rect2(left, 0, wide, size.y), UI.RED if too_fast else UI.SIGN)
		draw_rect(Rect2(left + 3, 3, wide - 6, size.y - 6), UI.INK, false, 2.5)
		for i in count:
			var x := left + 19.0 + i * 38.0
			var tip := 20.0
			var points := [Vector2(0, 11), Vector2(12, 11), Vector2(12 + tip, size.y / 2.0), Vector2(12, size.y - 11), Vector2(0, size.y - 11), Vector2(tip, size.y / 2.0)]
			var shape := PackedVector2Array()
			for point: Vector2 in points:
				shape.append(Vector2(x + (point.x if right else 32.0 - point.x) - 3.0, point.y))
			for part in [[0, 1, 2, 5], [5, 2, 3, 4]]:
				draw_colored_polygon(PackedVector2Array([shape[part[0]], shape[part[1]], shape[part[2]], shape[part[3]]]), UI.INK)


## The whole route as a thin line with a mark for every checkpoint.
class RouteBar extends Control:
	var route: Route
	var at := 0.0
	var thin := false            # Only a line along the top of the screen.
	var racers: Array[Racer] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if route == null:
			return
		var share := clampf(fposmod(at, route.length) / route.finish(), 0.0, 1.0)
		if thin:
			draw_rect(Rect2(0, 0, size.x, size.y), Color(UI.INK, 0.35))
			draw_rect(Rect2(0, 0, size.x * share, size.y), UI.SIGN)
			for racer in racers:
				if is_instance_valid(racer):
					draw_rect(Rect2(size.x * clampf(racer.road_position / route.finish(), 0.0, 1.0) - 3.0, 0, 6, size.y), racer.tint)
			return
		# The hills of the route, seen from the side.
		var low := INF
		var high := -INF
		for i in 93:
			var h := route.height_at(route.finish() * i / 92.0)
			low = minf(low, h)
			high = maxf(high, h)
		var back := PackedVector2Array([Vector2(0, size.y)])
		var done := PackedVector2Array([Vector2(0, size.y)])
		for i in 93:
			var top := Vector2(size.x * i / 92.0, size.y - 5.0 - (size.y - 14.0) * (route.height_at(route.finish() * i / 92.0) - low) / maxf(high - low, 8.0))
			back.append(top)
			if i / 92.0 <= share:
				done.append(top)
		back.append(Vector2(size.x, size.y))
		draw_colored_polygon(back, Color(UI.INK, 0.72))
		if done.size() > 2:
			done.append(Vector2(done[-1].x, size.y))
			draw_colored_polygon(done, Color(UI.SIGN, 0.85))
		for point in route.checkpoints:
			var x: float = size.x * point.at / route.finish()
			draw_rect(Rect2(x - 1.0, size.y - 5, 2, 5), UI.PAPER)
		for racer in racers:
			if is_instance_valid(racer):
				_dot(clampf(racer.road_position / route.finish(), 0.0, 1.0), low, high, 4.5, racer.tint)
		_dot(share, low, high, 6.0, UI.PAPER)

	func _dot(share: float, low: float, high: float, wide: float, color: Color) -> void:
		var spot := Vector2(size.x * share, size.y - 5.0 - (size.y - 14.0) * (route.height_at(route.finish() * share) - low) / maxf(high - low, 8.0))
		draw_circle(spot, wide + 1.8, UI.INK)
		draw_circle(spot, wide, color)
