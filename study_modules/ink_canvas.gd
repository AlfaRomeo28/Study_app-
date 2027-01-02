class_name InkCanvas
extends Control

# la schimbarea notiței (strokes = ...) pagina revine sus
var strokes: Array = []:
	set(v):
		strokes = v
		scroll_y = 0.0
		recompute_max()
		_update_bar()

var current: Dictionary = {}
var drawing := false
var erasing := false     # radiera de pe butonul din interfață
var panning := false     # derulare cu click dreapta / mijloc apăsat
var color := Color("f3e4b8")
var base_width := 5.0

var scroll_y := 0.0      # cât a fost derulată pagina (în pixeli)
var max_y := 0.0         # cel mai de jos punct desenat
var bar: VScrollBar

func _ready() -> void:
	clip_contents = true
	bar = VScrollBar.new()
	bar.custom_minimum_size.x = 14
	add_child(bar)
	bar.set_anchors_and_offsets_preset(Control.PRESET_RIGHT_WIDE)
	bar.value_changed.connect(func(v: float):
		scroll_y = v
		queue_redraw())
	set_active(false)
	_update_bar()

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		_update_bar()

# când e oprit, stratul doar arată desenul și lasă click-urile să treacă la text
# (bara de derulare funcționează mereu)
func set_active(on: bool) -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP if on else Control.MOUSE_FILTER_IGNORE

# ---------- derulare ----------

func recompute_max() -> void:
	max_y = 0.0
	for s in strokes:
		for p in s["p"]:
			max_y = maxf(max_y, p[1])

func _update_bar() -> void:
	if bar == null:
		return
	# mereu ai loc liber sub ce ai scris, ca să poți continua în jos
	bar.max_value = maxf(size.y * 1.5, max_y + size.y * 0.5)
	bar.page = size.y
	scroll_y = clampf(scroll_y, 0.0, maxf(0.0, bar.max_value - bar.page))
	bar.set_value_no_signal(scroll_y)
	queue_redraw()

func scroll_by(d: float) -> void:
	scroll_y = clampf(scroll_y + d, 0.0, maxf(0.0, bar.max_value - bar.page))
	bar.set_value_no_signal(scroll_y)
	queue_redraw()

# ---------- desen ----------

func finish_stroke() -> void:
	if drawing and current.has("p") and current["p"].size() > 0:
		strokes.append(current)
	current = {}
	drawing = false
	_update_bar()

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_DOWN:
				if event.pressed:
					scroll_by(80.0)
			MOUSE_BUTTON_WHEEL_UP:
				if event.pressed:
					scroll_by(-80.0)
			MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_RIGHT:
				panning = event.pressed  # butonul lateral al creionului face de obicei click dreapta
			MOUSE_BUTTON_LEFT:
				var pos: Vector2 = event.position + Vector2(0.0, scroll_y)
				if event.pressed:
					drawing = true
					if erasing:
						current = {}
						erase_at(pos)
					else:
						current = {"c": color.to_html(), "w": base_width, "p": []}
						current["p"].append([pos.x, pos.y, 0.5])
						max_y = maxf(max_y, pos.y)
				else:
					finish_stroke()
		queue_redraw()
	elif event is InputEventPanGesture:  # două degete pe touchpad / ecran
		scroll_by(event.delta.y * 30.0)
	elif event is InputEventMouseMotion:
		if panning:
			scroll_by(-event.relative.y)
			return
		if not drawing:
			return
		if not (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			finish_stroke()  # creionul s-a ridicat fără eveniment de release
			return
		var pos: Vector2 = event.position + Vector2(0.0, scroll_y)
		if event.pen_inverted or erasing:  # capătul de radieră al creionului
			current = {}
			erase_at(pos)
		elif current.has("p"):
			var pr: float = event.pressure if event.pressure > 0.0 else 1.0
			current["p"].append([pos.x, pos.y, pr])
			max_y = maxf(max_y, pos.y)
			_update_bar()
			# aproape de marginea de jos: pagina coboară singură
			if event.position.y > size.y - 28.0:
				scroll_by(12.0)
		queue_redraw()

func erase_at(pos: Vector2) -> void:
	strokes.assign(strokes.filter(func(s):
		for p in s["p"]:
			if Vector2(p[0], p[1]).distance_to(pos) < 14.0:
				return false
		return true))
	recompute_max()
	_update_bar()

func _draw() -> void:
	for s in strokes:
		draw_stroke(s)
	if not current.is_empty():
		draw_stroke(current)

func draw_stroke(s: Dictionary) -> void:
	var col := Color.html(s["c"])
	var pts: Array = s["p"]
	var off := Vector2(0.0, scroll_y)
	for i in pts.size():
		var a: Array = pts[i]
		var w: float = s["w"] * lerpf(0.3, 1.6, a[2])
		var pa := Vector2(a[0], a[1]) - off
		draw_circle(pa, w * 0.5, col)  # capete rotunde
		if i > 0:
			var b: Array = pts[i - 1]
			draw_line(Vector2(b[0], b[1]) - off, pa, col, w, true)
