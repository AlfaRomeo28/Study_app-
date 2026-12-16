extends Control

@export var style_manage_cards: StyleBoxTexture
@export var style_study_mode: StyleBoxTexture

const MENU_SCENE := "res://meniu_moduri.tscn"
const FADE_TIME := 0.5

var is_manage_mode: bool = false
var due_cards: Array = []
var current_card: Dictionary = {}

var card_tween: Tween          # animatia de intoarcere a cardului
var fade_rect: ColorRect       # overlay negru pentru fade la iesire (creat din cod)
var _leaving := false          # true cat timp ruleaza fade-ul de iesire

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
	
	_create_fade_rect()
	update_mode_ui()

# Taste rapide in Study Mode: Space/Enter = arata raspunsul, 1 = Mai repet, 2 = Am stiut.
# Tastele apasate intr-un LineEdit/TextEdit sunt consumate de acestea si nu ajung aici.
func _unhandled_input(event: InputEvent) -> void:
	if _leaving or is_manage_mode:
		return
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_SPACE, KEY_ENTER, KEY_KP_ENTER:
			_on_flip_pressed()
		KEY_1, KEY_KP_1:
			_on_again_pressed()
		KEY_2, KEY_KP_2:
			_on_good_pressed()
		_:
			return
	get_viewport().set_input_as_handled()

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
	due_cards.shuffle()  # ordine aleatorie, ca sa nu inveti cardurile dupa pozitie
	show_next_card()

func show_next_card() -> void:
	_stop_card_tween()
	%AnswerButtons.visible = false
	set_card_border(false)
	
	if due_cards.is_empty():
		current_card = {}
		%FlipButton.visible = false
		_show_end_message()
		return
	
	current_card = due_cards[0]
	%ProgressLabel.text = "Carduri rămase: " + str(due_cards.size()) + " | Cutia " + str(int(current_card.get("box", 1)))
	%CardLabel.text = current_card["question"]
	%FlipButton.visible = true

# Mesaj diferit daca nu exista carduri deloc fata de cazul in care s-au terminat cele de azi
func _show_end_message() -> void:
	var all_cards: Array = DataManager.data["flashcards"]
	if all_cards.is_empty():
		%ProgressLabel.text = "Niciun card"
		%CardLabel.text = "Nu ai niciun card încă.\nIntră în Manage Cards ca să adaugi primele carduri."
		return
	
	var next_review: int = int(all_cards[0].get("next_review_at", 0))
	for card in all_cards:
		next_review = mini(next_review, int(card.get("next_review_at", 0)))
	
	%ProgressLabel.text = "0 carduri de recapitulat"
	%CardLabel.text = "Ai terminat cardurile de recapitulat!\nUrmătoarea recapitulare: " + _format_relative(next_review) + "."

func _on_flip_pressed() -> void:
	# nu intoarce cardul daca nu exista, daca e deja intors sau daca animatia ruleaza
	if current_card.is_empty() or not %FlipButton.visible:
		return
	%FlipButton.visible = false
	flip_card_visual(current_card["answer"])

func _on_again_pressed() -> void:
	if current_card.is_empty() or not %AnswerButtons.visible:
		return
	DataManager.review_flashcard(current_card["id"], false)
	due_cards.pop_front()
	due_cards.append(current_card)
	show_next_card()

func _on_good_pressed() -> void:
	if current_card.is_empty() or not %AnswerButtons.visible:
		return
	DataManager.review_flashcard(current_card["id"], true)
	due_cards.pop_front()
	show_next_card()

func refresh_manage_list() -> void:
	%CardsList.clear()
	for card in DataManager.data["flashcards"]:
		var box_num: int = int(card.get("box", 1))
		var next_text := _format_relative(int(card.get("next_review_at", 0)))
		# intrebarile pe mai multe randuri apar pe o singura linie in lista
		var preview: String = str(card["question"]).replace("\n", " ")
		var idx: int = %CardsList.add_item(preview + "  [Cutia " + str(box_num) + " · recapitulare: " + next_text + "]")
		# id-ul cardului e legat de rand, nu de pozitia lui in lista
		%CardsList.set_item_metadata(idx, card["id"])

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
	var card_id: String = str(%CardsList.get_item_metadata(selected[0]))
	DataManager.delete_flashcard(card_id)
	refresh_manage_list()

func _on_toggle_mode_pressed() -> void:
	if _leaving:
		return
	is_manage_mode = not is_manage_mode
	update_mode_ui()

func _on_back_pressed() -> void:
	if _leaving:
		return
	_leaving = true
	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP  # blocheaza click-urile in timpul fade-ului
	var tween := create_tween()
	tween.tween_property(fade_rect, "color:a", 1.0, FADE_TIME)
	await tween.finished
	get_tree().change_scene_to_file(MENU_SCENE)

# Overlay negru peste toata scena, adaugat ultimul ca sa fie desenat deasupra
func _create_fade_rect() -> void:
	fade_rect = ColorRect.new()
	fade_rect.name = "FadeRect"
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade_rect)
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# "acum", "peste 25 min", "peste 3 h", "peste 1 zi", "peste 7 zile"
func _format_relative(timestamp: int) -> String:
	var diff: int = timestamp - int(Time.get_unix_time_from_system())
	if diff <= 0:
		return "acum"
	if diff < 3600:
		return "peste %d min" % maxi(1, ceili(diff / 60.0))
	if diff < 86400:
		return "peste %d h" % ceili(diff / 3600.0)
	var days: int = maxi(1, roundi(diff / 86400.0))
	return "peste 1 zi" if days == 1 else "peste %d zile" % days

# Schimbă rama: albastru (întrebare) / auriu (răspuns). Necesită % pe CardPanel.
func set_card_border(is_answer: bool) -> void:
	var style := %CardPanel.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	if style:
		style.border_color = Color("#E6B84C") if is_answer else Color("#5C9EAD")
		%CardPanel.add_theme_stylebox_override("panel", style)

# Opreste animatia in curs si readuce cardul la dimensiunea normala
func _stop_card_tween() -> void:
	if card_tween and card_tween.is_valid():
		card_tween.kill()
	card_tween = null
	%CardPanel.scale.x = 1.0

# Efect vizual de întoarcere a cardului pe axa X.
# Butoanele de raspuns apar abia la finalul animatiei, ca un click rapid
# sa nu poata trece la cardul urmator in mijlocul ei.
func flip_card_visual(new_text: String) -> void:
	_stop_card_tween()
	%CardPanel.pivot_offset = %CardPanel.size / 2.0
	card_tween = create_tween()
	card_tween.tween_property(%CardPanel, "scale:x", 0.0, 0.12).set_trans(Tween.TRANS_SINE)
	card_tween.tween_callback(func():
		%CardLabel.text = new_text
		set_card_border(true)
	)
	card_tween.tween_property(%CardPanel, "scale:x", 1.0, 0.12).set_trans(Tween.TRANS_SINE)
	card_tween.tween_callback(func():
		%AnswerButtons.visible = true
	)
