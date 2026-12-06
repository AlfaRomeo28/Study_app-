extends Control

var is_manage_mode: bool = false
var due_cards: Array = []
var current_card: Dictionary = {}
var is_flipped: bool = false

func _ready() -> void:
	%BackButton.pressed.connect(_on_back_pressed)
	%ToggleModeButton.pressed.connect(_on_toggle_mode_pressed)
	%FlipButton.pressed.connect(_on_flip_pressed)
	%AgainButton.pressed.connect(_on_again_pressed)
	%GoodButton.pressed.connect(_on_good_pressed)
	%AddCardButton.pressed.connect(_on_add_card_pressed)
	%DeleteCardButton.pressed.connect(_on_delete_card_pressed)
	
	%QuestionInput.placeholder_text = "Întrebarea (fața cardului)..."
	%AnswerInput.placeholder_text = "Răspunsul (spatele cardului)..."
	
	update_mode_ui()

func update_mode_ui() -> void:
	%StudyBox.visible = not is_manage_mode
	%ManageBox.visible = is_manage_mode
	
	if is_manage_mode:
		%ToggleModeButton.text = "Study Mode"
		refresh_manage_list()
	else:
		%ToggleModeButton.text = "Manage Cards"
		load_study_session()

func load_study_session() -> void:
	due_cards = DataManager.get_due_flashcards()
	show_next_card()

func show_next_card() -> void:
	is_flipped = false
	%AnswerButtons.visible = false
	
	if due_cards.is_empty():
		current_card = {}
		%ProgressLabel.text = "0 carduri de recapitulat"
		%CardLabel.text = "Ai terminat toate cardurile pentru azi!\nIntră în Manage Cards ca să adaugi altele noi."
		%FlipButton.visible = false
		return
	
	current_card = due_cards[0]
	%ProgressLabel.text = "Carduri rămase: " + str(due_cards.size()) + " | Cutia " + str(current_card.get("box", 1))
	%CardLabel.text = current_card["question"]
	%FlipButton.visible = true

func _on_flip_pressed() -> void:
	if current_card.is_empty():
		return
	is_flipped = true
	%CardLabel.text = current_card["answer"]
	%FlipButton.visible = false
	%AnswerButtons.visible = true

func _on_again_pressed() -> void:
	if current_card.is_empty():
		return
	DataManager.review_flashcard(current_card["id"], false)
	due_cards.pop_front()
	due_cards.append(current_card)
	show_next_card()

func _on_good_pressed() -> void:
	if current_card.is_empty():
		return
	DataManager.review_flashcard(current_card["id"], true)
	due_cards.pop_front()
	show_next_card()

func refresh_manage_list() -> void:
	%CardsList.clear()
	for card in DataManager.data["flashcards"]:
		var box_num: int = card.get("box", 1)
		%CardsList.add_item(card["question"] + "  [Cutia " + str(box_num) + "]")

func _on_add_card_pressed() -> void:
	var q: String = %QuestionInput.text.strip_edges()
	var a: String = %AnswerInput.text.strip_edges()
	if q == "" or a == "":
		return
	
	DataManager.add_flashcard(q, a)
	%QuestionInput.text = ""
	%AnswerInput.text = ""
	%QuestionInput.grab_focus()
	refresh_manage_list()

func _on_delete_card_pressed() -> void:
	var selected: PackedInt32Array = %CardsList.get_selected_items()
	if selected.is_empty():
		return
	var index: int = selected[0]
	var card_id: String = DataManager.data["flashcards"][index]["id"]
	DataManager.delete_flashcard(card_id)
	refresh_manage_list()

func _on_toggle_mode_pressed() -> void:
	is_manage_mode = not is_manage_mode
	update_mode_ui()

func _on_back_pressed() -> void:
	get_tree().change_scene_to_file("res://meniu_moduri.tscn")
