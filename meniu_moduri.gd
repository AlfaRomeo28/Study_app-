extends Control


const SCENE_FLASHCARD := "res://study_modules/flashcards.tscn"
const SCENE_NOTES := "res://study_modules/notes.tscn"
const SCENE_FOCUS := "res://Focus.tscn"


const WAIT_BEFORE_MENU := 3.0
const FADE_IN_TIME := 1.0
const FADE_OUT_TIME := 0.8

# ref catre nodurile cheie din arborele scenei
var fade_rect: ColorRect
var papirus: CanvasItem
var interior: CanvasItem
var vrajitor: CanvasItem
var flashcard_btn: Button
var notes_btn: Button
var focus_btn: Button
var exit_btn: Button

var _changing := false


func _find(names: Array) -> Node:
	for n in names:
		var node := get_node_or_null(NodePath(n))
		if node:
			return node
	push_error("Nu gasesc niciun nod cu numele: " + str(names))
	return null


func _ready() -> void:

	fade_rect = _find(["FadeRect", "ColorRect"])
	papirus = _find(["Papirus", "TextureRect2"])
	interior = _find(["Interiorcabana", "TextureRect"])
	vrajitor = _find(["Vrajitor"])
	flashcard_btn = _find(["Flashcard", "FlashcardBtn", "Button"])
	notes_btn = _find(["Notes", "NotesBtn", "Button2"])
	focus_btn = _find(["Modfocus", "FocusBtn", "Button3"])
	exit_btn = _find(["Exit", "ExitBtn", "Button4"])

	#  config overlay de fade: mutat in varful ierarhiei de randare si setat negru opac
	if fade_rect:
		move_child(fade_rect, -1) 
		fade_rect.color = Color(0, 0, 0, 1)
		fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE 

	# evit ca texturile de fundal/pergament sa consume evenimentele de mouse destinate butoanelor
	for n in [interior, papirus]:
		if n is Control:
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE

	# pornire meniu
	for n in _menu_nodes():
		n.modulate.a = 0.0
		n.visible = false

	
	_start_wizard_animation()

	# legarea semnalelor pressed ale butoanelor catre handlere cu argumente bind-uite
	_connect_button(flashcard_btn, _change_scene.bind(SCENE_FLASHCARD))
	_connect_button(notes_btn, _change_scene.bind(SCENE_NOTES))
	_connect_button(focus_btn, _change_scene.bind(SCENE_FOCUS))
	_connect_button(exit_btn, _quit_app)

	# #tranzitie intro
	if fade_rect:
		var t := create_tween()
		t.tween_property(fade_rect, "color:a", 0.0, FADE_IN_TIME)
		await t.finished # Blocare asincrona a functiei pana se termina interpolarea

	# asteapta 3 secunde inainte sa apara optiunile de meniu
	await get_tree().create_timer(WAIT_BEFORE_MENU).timeout

	# afisare paralela a tuturor elementelor de meniu printr-un Tween comun
	for n in _menu_nodes():
		n.visible = true
	var t2 := create_tween().set_parallel(true)
	for n in _menu_nodes():
		t2.tween_property(n, "modulate:a", 1.0, 0.8)


# deconecteaza conexiuni vechi pentru a evita apeluri multiple
func _connect_button(btn: Button, callable: Callable) -> void:
	if btn == null:
		return
	for c in btn.pressed.get_connections():
		btn.pressed.disconnect(c["callable"])
	btn.pressed.connect(callable)


# grupeaza toate elementele ce compun interfata de comanda
func _menu_nodes() -> Array:
	var list: Array = []
	for n in [papirus, flashcard_btn, notes_btn, focus_btn, exit_btn]:
		if n != null:
			list.append(n)
	return list


# fallback procedural daca personajul nu are cadre predefinite
func _start_wizard_animation() -> void:
	if vrajitor == null:
		return
	vrajitor.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


	if vrajitor is AnimatedSprite2D:
		var frames: SpriteFrames = vrajitor.sprite_frames
		if frames:
			if frames.has_animation("idle"):
				vrajitor.play("idle")
			elif frames.get_animation_names().size() > 0:
				vrajitor.play(frames.get_animation_names()[0])
			return

#in caz ca nu lua animatia creea un efect static de respiratie
	var base: Vector2 = vrajitor.scale
	var t := create_tween().set_loops()
	t.tween_property(vrajitor, "scale", Vector2(base.x, base.y * 1.03), 0.9)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	t.tween_property(vrajitor, "scale", base, 0.9)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


# blocheaza interfata: dezactiveaza butoanele si seteaza filtrul de mouse pentru a opri orice interactiune
func _lock_ui() -> void:
	_changing = true
	for n in _menu_nodes():
		if n is Button:
			n.disabled = true
	if fade_rect:
		fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP 


#  tranzitie la negru fade out
func _fade_out() -> void:
	if fade_rect:
		var t := create_tween()
		t.tween_property(fade_rect, "color:a", 1.0, FADE_OUT_TIME)
		await t.finished


# logica de rutare catre alta scena: valideaza calea pe disc, blocheaza UI-ul si ruleaza tranzitia
func _change_scene(path: String) -> void:
	if _changing:
		return
	if not ResourceLoader.exists(path):
		push_warning("Scena nu exista inca: " + path)
		return
	_lock_ui()
	await _fade_out()
	get_tree().change_scene_to_file(path)


# iesire din aplicatie dupa rularea animatiei de fade out
func _quit_app() -> void:
	if _changing:
		return
	_lock_ui()
	await _fade_out()
	get_tree().quit()
