extends Button

var fill := Color("#192834")
var accent := false
var bevel := 0.0
var stripe := false
var outlined := false

func _init() -> void:
	flat = true
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	pressed.connect(func():
		var audio := get_node_or_null("/root/Sound")
		if audio:
			audio.ui()
	)

func _draw() -> void:
	var bg := fill
	var hot := not disabled and (is_hovered() or has_focus())
	if hot:
		bg = fill.lightened(0.13)
	if is_pressed():
		bg = fill.darkened(0.2)
	var edge := Color("#c4fc48") if hot else Color(1, 1, 1, 0.22 if outlined else 0.1)
	var w := size.x
	var h := size.y
	var shape := PackedVector2Array([Vector2(bevel, 0), Vector2(w, 0), Vector2(w - bevel, h), Vector2(0, h)])
	draw_colored_polygon(shape, bg)
	shape.append(shape[0])
	draw_polyline(shape, edge, 1.5, true)
	if stripe or (hot and not accent):
		draw_line(Vector2(bevel + 2, 0), Vector2(2, h), Color("#c4fc48"), 4.0, true)
	if accent:
		for i in range(3):
			var p := Vector2(w - 16 - i * 12, 0)
			draw_line(p, p + Vector2(-bevel - 20, h), Color(0.1, 0.15, 0.06, 0.08), 7.0, true)
