class_name Toast
extends CanvasLayer
## Says which achievement was just earned, one after the other, without hiding the road.

var _waiting: Array[String] = []
var _busy := false


func _init() -> void:
	layer = 20


func show_all(ids: Array[String]) -> void:
	_waiting.append_array(ids)
	ids.clear()
	if not _busy and not _waiting.is_empty():
		_next()


func _next() -> void:
	_busy = true
	var what: Array = Achievements.LIST[_waiting.pop_front()]
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", UI.box(Color(UI.INK, 0.92), true, Vector2(22, 9)))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", -2)
	column.add_child(UI.text("ACHIEVEMENT", 15, UI.SIGN))
	column.add_child(UI.text(what[0], 30, UI.PAPER, true))
	column.add_child(UI.text(what[1], 16, UI.DIM))
	box.add_child(column)
	UI.place(box, Control.PRESET_TOP_RIGHT, Rect2(-380, 92, 350, 10))
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	UI.sound("medal", -12.0)
	box.modulate.a = 0.0
	var moves := create_tween()
	moves.tween_property(box, "modulate:a", 1.0, 0.18)
	moves.tween_interval(2.6)
	moves.tween_property(box, "modulate:a", 0.0, 0.35)
	moves.tween_callback(func() -> void:
		box.queue_free()
		_busy = false
		if not _waiting.is_empty():
			_next())
