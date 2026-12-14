extends Node

const SAVE_PATH := "user://study_data.json"
const REVIEW_INTERVALS := [0, 1, 3, 7, 14, 30]

var data: Dictionary = {
	"notes": [],
	"flashcards": []
}

func _ready() -> void:
	load_data()

func save_data() -> void:
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("Nu am putut deschide fișierul pentru salvare: " + SAVE_PATH)
		return
	
	var json_string = JSON.stringify(data, "\t")
	file.store_string(json_string)
	file.close()

func load_data() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		save_data()
		return
	
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		push_error("Nu am putut citi fișierul: " + SAVE_PATH)
		return
	
	var content = file.get_as_text()
	file.close()
	
	var parsed = JSON.parse_string(content)
	if typeof(parsed) == TYPE_DICTIONARY:
		if parsed.has("notes"):
			data["notes"] = parsed["notes"]
			for note in data["notes"]:
				note["updated_at"] = int(note.get("updated_at", 0))
		if parsed.has("flashcards"):
			data["flashcards"] = parsed["flashcards"]
			# JSON încarcă numerele ca float; le reconvertim la int
			for card in data["flashcards"]:
				card["box"] = int(card.get("box", 1))
				card["next_review_at"] = int(card.get("next_review_at", 0))
	else:
		push_error("Fișierul JSON este corupt.")

func add_note(title: String, content: String) -> Dictionary:
	var new_note := {
		"id": str(Time.get_unix_time_from_system()) + "_" + str(randi() % 10000),
		"title": title,
		"content": content,
		"updated_at": int(Time.get_unix_time_from_system())
	}
	data["notes"].append(new_note)
	save_data()
	return new_note

func update_note(note_id: String, new_title: String, new_content: String) -> void:
	for note in data["notes"]:
		if note["id"] == note_id:
			note["title"] = new_title
			note["content"] = new_content
			note["updated_at"] = int(Time.get_unix_time_from_system())
			save_data()
			return

func delete_note(note_id: String) -> void:
	for i in range(data["notes"].size()):
		if data["notes"][i]["id"] == note_id:
			data["notes"].remove_at(i)
			save_data()
			return

func add_flashcard(question: String, answer: String) -> Dictionary:
	var new_card := {
		"id": str(Time.get_unix_time_from_system()) + "_" + str(randi() % 10000),
		"question": question,
		"answer": answer,
		"box": 1,
		"next_review_at": int(Time.get_unix_time_from_system())
	}
	data["flashcards"].append(new_card)
	save_data()
	return new_card

func update_flashcard(card_id: String, new_question: String, new_answer: String) -> void:
	for card in data["flashcards"]:
		if card["id"] == card_id:
			card["question"] = new_question
			card["answer"] = new_answer
			save_data()
			return

func delete_flashcard(card_id: String) -> void:
	for i in range(data["flashcards"].size()):
		if data["flashcards"][i]["id"] == card_id:
			data["flashcards"].remove_at(i)
			save_data()
			return

func review_flashcard(card_id: String, knew_it: bool) -> void:
	var now: int = int(Time.get_unix_time_from_system())
	for card in data["flashcards"]:
		if card["id"] == card_id:
			if knew_it:
				var current_box: int = int(card.get("box", 1))
				var days: int = REVIEW_INTERVALS[clampi(current_box, 1, REVIEW_INTERVALS.size() - 1)]
				card["box"] = mini(current_box + 1, REVIEW_INTERVALS.size() - 1)
				card["next_review_at"] = now + days * 86400
			else:
				card["box"] = 1
				card["next_review_at"] = now
			save_data()
			return

func get_due_flashcards() -> Array:
	var now: int = int(Time.get_unix_time_from_system())
	var due: Array = []
	for card in data["flashcards"]:
		if int(card.get("next_review_at", 0)) <= now:
			due.append(card)
	return due
