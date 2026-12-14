extends Control

const SAVE_PATH := "user://todo_board.json"
const TEXT_COLOR := Color("3b1a12")
const FOCUS_SCENE := "res://Focus.tscn"  # verifică numele exact al scenei tale
const FADE_TIME := 0.8
const MOVE_DELAY := 0.4  # cât timp se vede tăiat înainte să se mute
const NEXT_COLUMN := {"todo": "progress", "progress": "done"}

@onready var columns := {
	"todo": $To_do,
	"progress": $In_the_proc,
	"done": $Done,
}
@onready var save_button = $Save
@onready var exit_button = $Exit
@onready var confirm_panel = $areyousure
@onready var yes_button = $areyousure/Yes
@onready var no_button = $areyousure/No
@onready var fade_rect: ColorRect = $ColorRect
@onready var pally: AnimatedSprite2D = $Pally

var data := {"todo": [], "progress": [], "done": []}
var inputs := {}
var lists := {}
var from_exit := false  # true dacă mesajul a fost deschis de butonul EXIT

func _ready() -> void:
	pally.play("default")
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	confirm_panel.hide()

	for key in columns:
		_build_column(key)

	save_button.pressed.connect(_on_save_pressed)
	exit_button.pressed.connect(_on_exit_pressed)
	yes_button.pressed.connect(_on_yes)
	no_button.pressed.connect(_on_no)

	load_data()
	for key in columns:
		refresh(key)

func _on_save_pressed() -> void:
	from_exit = false
	confirm_panel.show()

func _on_exit_pressed() -> void:
	from_exit = true
	confirm_panel.show()

func _on_yes() -> void:
	save_data()
	confirm_panel.hide()
	if from_exit:
		_fade_and_leave()  # Exit: salvează și iese
	# Save: salvează și rămâi în scenă, poți edita în continuare

func _on_no() -> void:
	confirm_panel.hide()
	if from_exit:
		_fade_and_leave()  # Exit: iese fără salvare
	# Save: nu salvează, dar rămâi în scenă

func _fade_and_leave() -> void:
	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP  # blochează click-urile în timpul fade-ului
	var tween := create_tween()
	tween.tween_property(fade_rect, "color:a", 1.0, FADE_TIME)
	await tween.finished
	get_tree().change_scene_to_file(FOCUS_SCENE)

func _build_column(key: String) -> void:
	var col: Control = columns[key]

	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	col.add_child(box)

	var input := LineEdit.new()
	input.add_theme_font_size_override("font_size", 22)
	input.placeholder_text = "Scrie și apasă Enter..."
	input.text_submitted.connect(_add_task.bind(key))
	box.add_child(input)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)

	inputs[key] = input
	lists[key] = list

func _add_task(text: String, key: String) -> void:
	text = text.strip_edges()
	if text.is_empty():
		return
	data[key].append({"text": text, "done": key == "done"})
	inputs[key].clear()
	refresh(key)

func refresh(key: String) -> void:
	var list: VBoxContainer = lists[key]
	for child in list.get_children():
		child.queue_free()

	for i in data[key].size():
		var task = data[key][i]
		var row := HBoxContainer.new()

		var check := CheckBox.new()
		check.button_pressed = task["done"]
		check.disabled = task["done"]  # nu mai poate fi apăsat a doua oară
		check.toggled.connect(_on_toggled.bind(key, task))

		var label := RichTextLabel.new()
		label.bbcode_enabled = true
		label.fit_content = true
		label.scroll_active = false
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		label.add_theme_color_override("default_color", TEXT_COLOR)
		label.add_theme_font_size_override("normal_font_size", 22)
		label.text = ("[s]%s[/s]" % task["text"]) if task["done"] else task["text"]

		var del := Button.new()
		del.text = "x"
		del.add_theme_font_size_override("font_size", 22)
		del.pressed.connect(_on_deleted.bind(key, i))

		row.add_child(check)
		row.add_child(label)
		row.add_child(del)
		list.add_child(row)

func _on_toggled(pressed: bool, key: String, task: Dictionary) -> void:
	if not pressed or not NEXT_COLUMN.has(key):
		return

	task["done"] = true
	refresh(key)  # îl arată tăiat
	await get_tree().create_timer(MOVE_DELAY).timeout

	var index: int = data[key].find(task)
	if index == -1:  # a fost șters între timp
		return
	data[key].remove_at(index)

	var next: String = NEXT_COLUMN[key]
	task["done"] = next == "done"
	data[next].append(task)
	refresh(key)
	refresh(next)

func _on_deleted(key: String, index: int) -> void:
	data[key].remove_at(index)
	refresh(key)

func save_data() -> void:
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))

func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var parsed = JSON.parse_string(file.get_as_text())
	if parsed is Dictionary:
		for key in data:
			if parsed.has(key):
				data[key] = parsed[key]

	for key in data:
		for task in data[key]:
			task["done"] = key == "done"
