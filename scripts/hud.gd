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
var _popup_tween: Tween
var _crash: Label
var _retry: PanelContainer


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

	_dial = Dial.new()
	UI.place(_dial, Control.PRESET_BOTTOM_RIGHT, Rect2(-392, -196, 372, 176))
	add_child(_dial)

	_bend = BendSign.new()
	UI.place(_bend, Control.PRESET_CENTER_TOP, Rect2(-100, 160, 200, 56))
	add_child(_bend)
	_popup = UI.chip("", 32, Color(UI.INK, 0.88), UI.PAPER, true)
	UI.place(_popup, Control.PRESET_CENTER_TOP, Rect2(0, 100, 0, 48))
	_popup.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_popup.modulate.a = 0.0
	add_child(_popup)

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


func show_near_miss(gap: float) -> void:
	show_popup("SO CLOSE!" if gap < 0.35 else "NEAR MISS", UI.NITRO, 0.55)


func show_popup(content: String, color: Color, seconds: float) -> void:
	UI.set_chip(_popup, content)
	(_popup.get_child(0) as Label).add_theme_color_override("font_color", color)
	_popup.modulate.a = 1.0 if content != "" else 0.0
	_popup.pivot_offset = _popup.size / 2.0
	if _popup_tween:
		_popup_tween.kill()
	_popup_tween = create_tween()
	_popup.scale = Vector2(1.18, 1.18)
	_popup_tween.tween_property(_popup, "scale", Vector2.ONE, 0.10)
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

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _slab(area: Rect2, paint: Color) -> void:
		var lean := area.size.y * UI.SLANT
		draw_colored_polygon(PackedVector2Array([area.position + Vector2(lean, 0), Vector2(area.end.x, area.position.y) + Vector2(lean, 0),
			area.end, Vector2(area.position.x, area.end.y)]), paint)

	func _draw() -> void:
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
	var racers: Array[Racer] = []

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if route == null:
			return
		var share := clampf(fposmod(at, route.length) / route.finish(), 0.0, 1.0)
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
