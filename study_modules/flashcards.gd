extends Control

@export var style_manage_cards: StyleBoxTexture
@export var style_study_mode: StyleBoxTexture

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
	%ToggleModeButton.text = ""
	
	if is_manage_mode:
		apply_toggle_style(style_study_mode)
		refresh_manage_list()
	else:
		apply_toggle_style(style_manage_cards)
		load_study_session()

func apply_toggle_style(base_style: StyleBoxTexture) -> void:
	if not base_style:
		return
	var hover_style := base_style.duplicate() as StyleBoxTexture
	hover_style.modulate_color = Color("#FFF2B2")
	var pressed_style := base_style.duplicate() as StyleBoxTexture
	pressed_style.modulate_color = Color("#BFB5A8")
	
	%ToggleModeButton.add_theme_stylebox_override("normal", base_style)
	%ToggleModeButton.add_theme_stylebox_override("hover", hover_style)
	%ToggleModeButton.add_theme_stylebox_override("pressed", pressed_style)
	%ToggleModeButton.add_theme_stylebox_override("hover_pressed", pressed_style)

func load_study_session() -> void:
	due_cards = DataManager.get_due_flashcards()
	show_next_card()

func show_next_card() -> void:
	is_flipped = false
	%AnswerButtons.visible = false
	set_card_border(false)
	
	if due_cards.is_empty():
		current_card = {}
		%ProgressLabel.text = "0 carduri de recapitulat"
		%CardLabel.text = "Ai terminat toate cardurile pentru azi!\nIntră în Manage Cards ca să adaugi altele noi."
		%FlipButton.visible = false
		return
	
	current_card = due_cards[0]
	%ProgressLabel.text = "Carduri rămase: " + str(due_cards.size()) + " | Cutia " + str(int(current_card.get("box", 1)))
	%CardLabel.text = current_card["question"]
	%FlipButton.visible = true

func _on_flip_pressed() -> void:
	if current_card.is_empty():
		return
	is_flipped = true
	%FlipButton.visible = false
	%AnswerButtons.visible = true
	flip_card_visual(current_card["answer"])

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
		var box_num: int = int(card.get("box", 1))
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
		print("-> Nu este selectat niciun card!")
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

# Schimbă rama: albastru (întrebare) / auriu (răspuns). Necesită % pe CardPanel.
func set_card_border(is_answer: bool) -> void:
	var style := %CardPanel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	if style:
		style.border_color = Color("#E6B84C") if is_answer else Color("#5C9EAD")
		%CardPanel.add_theme_stylebox_override("panel", style)

# Efect vizual de întoarcere a cardului pe axa X
func flip_card_visual(new_text: String) -> void:
	%CardPanel.pivot_offset = %CardPanel.size / 2.0
	var tween := create_tween()
	tween.tween_property(%CardPanel, "scale:x", 0.0, 0.12).set_trans(Tween.TRANS_SINE)
	tween.tween_callback(func():
		%CardLabel.text = new_text
		set_card_border(true)
	)
	tween.tween_property(%CardPanel, "scale:x", 1.0, 0.12).set_trans(Tween.TRANS_SINE)
