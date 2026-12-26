class_name InkCanvas
extends Control

var strokes: Array = []  # fiecare: {"c": culoare html, "w": grosime, "p": [[x, y, presiune], ...]}
var current: Dictionary = {}
var drawing := false
var erasing := false     # radiera de pe butonul din interfață
var color := Color("f3e4b8")
var base_width := 5.0

func _ready() -> void:
	clip_contents = true
	set_active(false)

# când e oprit, stratul doar arată desenul și lasă click-urile să treacă la text
func set_active(on: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE

func finish_stroke() -> void:
	if drawing and current.has("p") and current["p"].size() > 0:
		strokes.append(current)
	current = {}
	drawing = false
	queue_redraw()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			drawing = true
			if erasing:
				current = {}
				erase_at(event.position)
			else:
				current = {"c": color.to_html(), "w": base_width, "p": []}
				current["p"].append([event.position.x, event.position.y, 0.5])
		else:
			finish_stroke()
		queue_redraw()
	elif event is InputEventMouseMotion and drawing:
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			finish_stroke()  # creionul s-a ridicat fără eveniment de release
			return
		if event.pen_inverted or erasing:  # capătul de radieră al creionului
			current = {}
			erase_at(event.position)
		elif current.has("p"):
			var pr: float = event.pressure if event.pressure > 0.0 else 1.0
			current["p"].append([event.position.x, event.position.y, pr])
		queue_redraw()

func erase_at(pos: Vector2) -> void:
	strokes = strokes.filter(func(s):
		for p in s["p"]:
			if Vector2(p[0], p[1]).distance_to(pos) < 14.0:
				return false
		return true)

func _draw() -> void:
	for s in strokes:
		draw_stroke(s)
	if not current.is_empty():
		draw_stroke(current)

func draw_stroke(s: Dictionary) -> void:
	var col := Color.html(s["c"])
	var pts: Array = s["p"]
	for i in pts.size():
		var a: Array = pts[i]
		var w: float = s["w"] * lerpf(0.3, 1.6, a[2])
		draw_circle(Vector2(a[0], a[1]), w * 0.5, col)  # capete rotunde
		if i > 0:
			var b: Array = pts[i - 1]
			draw_line(Vector2(b[0], b[1]), Vector2(a[0], a[1]), col, w, true)
