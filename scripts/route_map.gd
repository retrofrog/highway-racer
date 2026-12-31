class_name RouteMap
extends Control
## The route seen from above, north up, with the player's position.

var route: Route
var progress := 0.0
var show_names := false


func show_progress(distance: float) -> void:
	progress = distance
	queue_redraw()


func _draw() -> void:
	if route == null:
		return
	var box := Rect2(route.shape[0], Vector2.ZERO)
	for point in route.shape:
		box = box.expand(point)
	var margin := 34.0 if show_names else 12.0
	var room := size - Vector2.ONE * margin * 2.0
	var zoom := minf(room.x / box.size.x, room.y / box.size.y)
	var offset := size / 2.0 - box.get_center() * zoom
	var line := PackedVector2Array()
	for point in route.shape:
		line.append(point * zoom + offset)
	var wide := 5.0 if show_names else 3.0
	draw_polyline(line, Color(0, 0, 0, 0.55), wide + 4.0, true)
	draw_polyline(line, Color(0.92, 0.94, 1.0, 0.9), wide, true)
	var done := PackedVector2Array()
	var reached := fposmod(progress, route.length)
	for i in mini(int(reached / Route.CHUNK) + 1, line.size()):
		done.append(line[i])
	done.append(route.map_point(progress) * zoom + offset)
	if done.size() > 1 and progress > 0.0:
		draw_polyline(done, UI.SIGN, wide, true)
	for i in route.checkpoints.size():
		var at := route.map_point(route.checkpoints[i].at) * zoom + offset
		var last := i == route.checkpoints.size() - 1
		draw_circle(at, wide + 1.5, Color(0, 0, 0, 0.6))
		draw_circle(at, wide, UI.RED if last else UI.PAPER)
		if show_names:
			var text: String = route.checkpoints[i].name
			var width := UI.font(false).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
			# The road runs from top right to bottom left, so names go above-left or below-right of it.
			var place := at + (Vector2(12, 22) if i % 2 else Vector2(-width - 10, -12))
			place.x = clampf(place.x, 0.0, size.x - width)
			draw_string_outline(UI.font(false), place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, 6, Color(0, 0, 0, 0.7))
			draw_string(UI.font(false), place, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 15)
	if progress > 0.0:
		draw_circle(done[-1], 7.0, Color(0, 0, 0, 0.7))
		draw_circle(done[-1], 5.0, UI.SIGN)
