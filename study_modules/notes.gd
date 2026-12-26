extends Control

const CAT_PATH := "user://categories.json"
const INK_PATH := "user://ink.json"
const INK := Color("3b2412")  # culoarea "cernelii" de pe pergament

# culorile din meniul de scris (alese să se vadă pe fundalul închis)
const PALETTE := ["f3e4b8", "e0b04a", "e05a4a", "5aa0e0", "6ccf7a", "b07ae0", "ffffff"]

var current_note_id: String = ""
var current_category: String = "General"
var cat_data: Dictionary = {"categories": ["General"], "of": {}, "drafts": {}}
var ink_data: Dictionary = {}  # id notiță -> desenul ei

var erase_dialog: ConfirmationDialog
var erase_target: String = ""

var book: TextureRect       # cartea deschisă
var page: VBoxContainer     # pagina goală din stânga
var ink: InkCanvas          # stratul pentru scris de mână
var ink_bar: HBoxContainer  # bara cu culori
var ink_btn: BaseButton
var ink_on := false
var eraser_btn: Button
var picker: ColorPickerButton

func _ready() -> void:
	%BackButton.pressed.connect(_on_back_pressed)
	%NewNoteButton.pressed.connect(_on_new_button)
	%SaveButton.pressed.connect(_on_save_pressed)
	%DeleteButton.pressed.connect(_on_delete_pressed)
	$add_c.pressed.connect(open_book.bind("add"))
	$erase_c.pressed.connect(open_book.bind("erase"))
	$acces_c.pressed.connect(open_book.bind("access"))
	%NotesList.item_selected.connect(_on_note_selected)
	load_categories()
	load_ink()
	build_ui()
	refresh_categories()
	refresh_list()
	load_draft()

# ---------- interfață ----------

func build_ui() -> void:
	erase_dialog = ConfirmationDialog.new()
	erase_dialog.title = "Confirmare"
	erase_dialog.confirmed.connect(erase_category)
	add_child(erase_dialog)

	book = $Newcat_erasecat
	book.visible = false
	book.mouse_filter = Control.MOUSE_FILTER_STOP  # nu las click-urile să treacă prin carte

	# Zona paginii din stânga, ca proporție din nodul cărții.
	page = VBoxContainer.new()
	page.anchor_left = 0.178
	page.anchor_right = 0.457
	page.anchor_top = 0.157
	page.anchor_bottom = 0.815
	page.clip_contents = true
	page.add_theme_constant_override("separation", 5)
	book.add_child(page)

	# stratul de desen: mereu vizibil, dar primește click-uri doar în modul "Scrie"
	ink = InkCanvas.new()
	%ContentInput.add_child(ink)
	ink.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ink.color = Color(PALETTE[0])

	build_ink_toolbar()
	ink_bar.visible = false

	# butonul "Scrie": folosește nodul ink_c dacă l-ai creat, altfel îl face singur
	ink_btn = get_node_or_null("ink_c")
	if ink_btn == null:
		var b := page_button("Scrie", toggle_ink)
		b.custom_minimum_size = Vector2(100, 47)
		add_child(b)
		b.position = Vector2(1002, 0)
		ink_btn = b
	else:
		ink_btn.pressed.connect(toggle_ink)

func build_ink_toolbar() -> void:
	ink_bar = HBoxContainer.new()
	ink_bar.add_theme_constant_override("separation", 6)
	ink_bar.mouse_filter = Control.MOUSE_FILTER_STOP  # clic pe bară nu desenează
	ink.add_child(ink_bar)
	ink_bar.position = Vector2(8, 8)

	for hex in PALETTE:
		ink_bar.add_child(make_swatch(hex))

	# culoare personalizată
	picker = ColorPickerButton.new()
	picker.custom_minimum_size = Vector2(44, 28)
	picker.edit_alpha = false
	picker.color = ink.color
	picker.color_changed.connect(func(c: Color):
		ink.color = c
		eraser_btn.button_pressed = false)
	ink_bar.add_child(picker)

	eraser_btn = page_button("Radieră", func(): pass)
	eraser_btn.toggle_mode = true
	eraser_btn.toggled.connect(func(on: bool): ink.erasing = on)
	ink_bar.add_child(eraser_btn)

func make_swatch(hex: String) -> Button:
	var col := Color(hex)
	var b := Button.new()
	b.custom_minimum_size = Vector2(28, 28)
	b.tooltip_text = "#" + hex
	for state in ["normal", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, box(col, Color("f3e4b8"), 2))
	b.add_theme_stylebox_override("hover", box(col.lightened(0.25), Color.WHITE, 2))
	b.pressed.connect(func(): pick_color(col))
	return b

func pick_color(c: Color) -> void:
	ink.color = c
	picker.color = c
	eraser_btn.button_pressed = false  # ieși din modul radieră

func toggle_ink() -> void:
	ink_on = not ink_on
	if not ink_on:
		ink.finish_stroke()
	ink.set_active(ink_on)
	ink_bar.visible = ink_on
	# fără text: butonul se luminează puțin cât timp scrisul e pornit
	ink_btn.modulate = Color(1.35, 1.25, 1.0) if ink_on else Color.WHITE

func open_book(mode: String) -> void:
	book.visible = true
	for c in page.get_children():
		c.queue_free()

	match mode:
		"add":
			page.add_child(page_label("Categorie nouă"))
			var input := LineEdit.new()
			input.placeholder_text = "Numele categoriei..."
			style_input(input)
			input.text_submitted.connect(submit_category)
			page.add_child(input)
			page.add_child(page_button("Adaugă", func(): submit_category(input.text)))
			var spacer := Control.new()
			spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
			page.add_child(spacer)
			input.grab_focus()
		"erase":
			page.add_child(page_label("Alege categoria de șters"))
			var il := page_list(false)
			page.add_child(il)
			page.add_child(page_button("Șterge", func(): ask_erase(il)))
		"access":
			page.add_child(page_label("Textele străvechi"))
			var il := page_list(true)
			il.item_activated.connect(func(_i): open_category(il))  # dublu click
			page.add_child(il)
			page.add_child(page_button("Deschide", func(): open_category(il)))

	page.add_child(page_button("Închide", close_book))

func close_book() -> void:
	book.visible = false

func page_label(t: String) -> Label:
	var l := Label.new()
	l.text = t
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_color", INK)
	l.add_theme_font_size_override("font_size", 16)
	return l

func page_list(with_general: bool) -> ItemList:
	var il := ItemList.new()
	il.size_flags_vertical = Control.SIZE_EXPAND_FILL
	il.custom_minimum_size = Vector2(0, 40)
	il.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	il.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	il.add_theme_stylebox_override("hovered", box(Color("b8893a", 0.25), Color(0, 0, 0, 0), 0))
	il.add_theme_stylebox_override("selected", box(Color("b8893a", 0.55), Color("6b4a1f"), 1))
	il.add_theme_stylebox_override("selected_focus", box(Color("b8893a", 0.55), Color("6b4a1f"), 1))
	for col in ["font_color", "font_hovered_color", "font_selected_color"]:
		il.add_theme_color_override(col, INK)
	il.add_theme_font_size_override("font_size", 15)
	for c in cat_data["categories"]:
		if c == "General" and not with_general:
			continue  # General nu se șterge
		var i := il.add_item("%s (%d)" % [c, notes_in(c)])
		il.set_item_metadata(i, c)
		if with_general and c == current_category:
			il.select(i)  # la "Access" e selectată categoria curentă
	return il

func page_button(t: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.custom_minimum_size.y = 30
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(action)
	var wood := Color("3a2314")
	b.add_theme_stylebox_override("normal", box(wood, Color("8a6420")))
	b.add_theme_stylebox_override("hover", box(Color("5c3a1e"), Color("e0b04a")))
	b.add_theme_stylebox_override("pressed", box(Color("24150b"), Color("e0b04a")))
	b.add_theme_stylebox_override("focus", box(Color(0, 0, 0, 0), Color("e0b04a")))
	b.add_theme_color_override("font_color", Color("f3e4b8"))
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	return b

func style_input(le: LineEdit) -> void:
	le.add_theme_font_size_override("font_size", 15)
	le.add_theme_stylebox_override("normal", box(Color("d9c08a"), Color("6b4a1f")))
	le.add_theme_stylebox_override("focus", box(Color("e6cf9d"), Color("3a2314")))
	le.add_theme_color_override("font_color", INK)
	le.add_theme_color_override("font_placeholder_color", Color("3b2412", 0.5))
	le.add_theme_color_override("caret_color", INK)

func box(bg: Color, border: Color, bw := 2) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_content_margin_all(5)
	s.anti_aliasing = false
	return s

func picked(il: ItemList) -> String:
	var sel := il.get_selected_items()
	return "" if sel.is_empty() else il.get_item_metadata(sel[0])

func notes_in(cat: String) -> int:
	var n := 0
	for note in DataManager.data["notes"]:
		if category_of(note["id"]) == cat:
			n += 1
	return n

# ---------- salvare categorii și desene ----------

func load_categories() -> void:
	if FileAccess.file_exists(CAT_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(CAT_PATH))
		if d is Dictionary:
			cat_data = d
	if not cat_data.has("drafts"):
		cat_data["drafts"] = {}

func save_categories() -> void:
	FileAccess.open(CAT_PATH, FileAccess.WRITE).store_string(JSON.stringify(cat_data))

func load_ink() -> void:
	if FileAccess.file_exists(INK_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(INK_PATH))
		if d is Dictionary:
			ink_data = d

func save_ink() -> void:
	FileAccess.open(INK_PATH, FileAccess.WRITE).store_string(JSON.stringify(ink_data))

func category_of(id) -> String:
	return cat_data["of"].get(str(id), "General")

# ---------- categorii ----------

func refresh_categories() -> void:
	if not (current_category in cat_data["categories"]):
		current_category = "General"

func switch_category(c: String) -> void:
	keep_draft()
	current_category = c
	refresh_categories()
	refresh_list()
	load_draft()

func submit_category(t: String) -> void:
	var c := t.strip_edges()
	if c == "" or c in cat_data["categories"]:
		return
	cat_data["categories"].append(c)
	save_categories()
	refresh_categories()
	close_book()

func open_category(il: ItemList) -> void:
	var c := picked(il)
	if c == "":
		return
	close_book()
	if c != current_category:
		switch_category(c)

func ask_erase(il: ItemList) -> void:
	var c := picked(il)
	if c == "":
		return
	erase_target = c
	erase_dialog.dialog_text = "Ștergi categoria %s și TOATE notițele din ea?" % c
	erase_dialog.popup_centered()

func erase_category() -> void:
	keep_draft()  # ce scrii acum în categoria curentă nu se pierde

	var to_delete: Array = []
	for note in DataManager.data["notes"]:
		if category_of(note["id"]) == erase_target:
			to_delete.append(note["id"])
	for id in to_delete:
		DataManager.delete_note(id)
		cat_data["of"].erase(str(id))
		ink_data.erase(str(id))
		drop_drafts(str(id))

	cat_data["categories"].erase(erase_target)
	cat_data["drafts"].erase(erase_target)
	if current_category == erase_target:
		current_category = "General"

	save_categories()
	save_ink()
	refresh_categories()
	refresh_list()
	load_draft()
	close_book()

# ---------- ciorne (textul și desenul rămas în fiecare categorie) ----------

func keep_draft() -> void:
	ink.finish_stroke()
	var title: String = %TitleInput.text
	var content: String = %ContentInput.text
	if current_note_id == "" and title == "" and content == "" and ink.strokes.is_empty():
		cat_data["drafts"].erase(current_category)
	else:
		cat_data["drafts"][current_category] = {
			"id": current_note_id,
			"title": title,
			"content": content,
			"ink": ink.strokes.duplicate(true)
		}
	save_categories()

func load_draft() -> void:
	_on_new_note_pressed()
	if not cat_data["drafts"].has(current_category):
		return
	var d: Dictionary = cat_data["drafts"][current_category]
	current_note_id = d["id"]
	%TitleInput.text = d["title"]
	%ContentInput.text = d["content"]
	ink.strokes = d.get("ink", []).duplicate(true)
	ink.queue_redraw()
	for i in %NotesList.item_count:
		if %NotesList.get_item_metadata(i) == current_note_id:
			%NotesList.select(i)

func drop_drafts(id: String) -> void:
	for k in cat_data["drafts"].keys():
		if cat_data["drafts"][k]["id"] == id:
			cat_data["drafts"].erase(k)

# ---------- notițe ----------

func refresh_list() -> void:
	%NotesList.clear()
	for note in DataManager.data["notes"]:
		if category_of(note["id"]) != current_category:
			continue
		var display_title: String = note["title"]
		if display_title.strip_edges() == "":
			display_title = "Fără titlu"
		var i: int = %NotesList.add_item(display_title)
		%NotesList.set_item_metadata(i, note["id"])

func _on_note_selected(index: int) -> void:
	var id = %NotesList.get_item_metadata(index)
	_on_save_pressed()
	open_note(id)

func open_note(id) -> void:
	for i in %NotesList.item_count:
		if %NotesList.get_item_metadata(i) != id:
			continue
		%NotesList.select(i)
		for note in DataManager.data["notes"]:
			if note["id"] == id:
				current_note_id = id
				%TitleInput.text = note["title"]
				%ContentInput.text = note["content"]
				ink.strokes = ink_data.get(str(id), []).duplicate(true)
				ink.queue_redraw()

func _on_new_button() -> void:
	_on_save_pressed()
	_on_new_note_pressed()
	refresh_list()

func _on_new_note_pressed() -> void:
	current_note_id = ""
	%TitleInput.text = ""
	%ContentInput.text = ""
	ink.strokes = []
	ink.current = {}
	ink.queue_redraw()
	%NotesList.deselect_all()
	%TitleInput.grab_focus()

func _on_save_pressed() -> void:
	ink.finish_stroke()  # dacă ultima linie nu era încheiată, o încheie acum
	var title: String = %TitleInput.text.strip_edges()
	var content: String = %ContentInput.text
	if title == "" and content.strip_edges() == "" and ink.strokes.is_empty():
		return
	if current_note_id == "":
		var created: Dictionary = DataManager.add_note(title, content)
		current_note_id = created["id"]
		cat_data["drafts"].erase(current_category)
	else:
		DataManager.update_note(current_note_id, title, content)
		drop_drafts(current_note_id)
	cat_data["of"][current_note_id] = current_category
	if ink.strokes.is_empty():
		ink_data.erase(str(current_note_id))
	else:
		ink_data[str(current_note_id)] = ink.strokes.duplicate(true)
	save_categories()
	save_ink()
	refresh_list()

func _on_delete_pressed() -> void:
	if current_note_id == "":
		return
	DataManager.delete_note(current_note_id)
	cat_data["of"].erase(current_note_id)
	ink_data.erase(str(current_note_id))
	drop_drafts(current_note_id)
	save_categories()
	save_ink()
	_on_new_note_pressed()
	refresh_list()

func _on_back_pressed() -> void:
	keep_draft()
	get_tree().change_scene_to_file("res://meniu_moduri.tscn")

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		keep_draft()
