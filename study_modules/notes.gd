extends Control

var current_note_id: String = ""

func _ready() -> void:
	%BackButton.pressed.connect(_on_back_pressed)
	%NewNoteButton.pressed.connect(_on_new_note_pressed)
	%SaveButton.pressed.connect(_on_save_pressed)
	%DeleteButton.pressed.connect(_on_delete_pressed)
	%NotesList.item_selected.connect(_on_note_selected)
	
	refresh_list()

func refresh_list() -> void:
	%NotesList.clear()
	for note in DataManager.data["notes"]:
		var display_title: String = note["title"]
		if display_title.strip_edges() == "":
			display_title = "Fără titlu"
		%NotesList.add_item(display_title)

func _on_note_selected(index: int) -> void:
	var note: Dictionary = DataManager.data["notes"][index]
	current_note_id = note["id"]
	%TitleInput.text = note["title"]
	%ContentInput.text = note["content"]

func _on_new_note_pressed() -> void:
	current_note_id = ""
	%TitleInput.text = ""
	%ContentInput.text = ""
	%NotesList.deselect_all()
	%TitleInput.grab_focus()

func _on_save_pressed() -> void:
	var title: String = %TitleInput.text.strip_edges()
	var content: String = %ContentInput.text
	
	if title == "" and content.strip_edges() == "":
		return
	
	if current_note_id == "":
		var created: Dictionary = DataManager.add_note(title, content)
		current_note_id = created["id"]
	else:
		DataManager.update_note(current_note_id, title, content)
	
	refresh_list()

func _on_delete_pressed() -> void:
	if current_note_id == "":
		return
	
	DataManager.delete_note(current_note_id)
	_on_new_note_pressed()
	refresh_list()

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://meniu_moduri.tscn")
