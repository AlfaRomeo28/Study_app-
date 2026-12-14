extends Node2D

# ---------------- SETARI ----------------
const TEST_MODE := false         # true = timpi scurti, ca sa testezi rapid
const MENU_SCENE := "res://meniu_moduri.tscn" # verifica numele exact al fisierului
const MiniFereastra := preload("res://mini_fereastra.gd")

var CHECK_SECONDS := 30.0 * 60.0       # mesajul apare O SINGURA DATA, la 30 min
var MAX_SECONDS := 3.0 * 60.0 * 60.0   # sesiune maxima: 3 ore
var BIOME_SECONDS := 10.0              # cat timp sta pe fiecare peisaj
var FADE_TIME := 6.0                   # durata trecerii dintre peisaje
const ZOOM_AMOUNT := 1.06              # zoom lent pe fiecare peisaj
const DIVE_TIME := 1.8                 # cat dureaza coborarea dragonului inainte de fade
const DIVE_OFFSET := Vector2(120, 260) # cat coboara dragonul (dreapta, jos)


const FLY_NAMES := ["fly", "zbor", "default"]
const DOWN_NAMES := ["down", "jos", "land", "dive"]

const FINAL_TEXT := "Gata sesiunea de învățat la această materie.\nVremea pentru o pauză de odihnă.\nNe revedem la următoarea aventură!"
# ----------------------------------------

enum State { FLYING, ASKING, RESTING, FINISHED }
var state: State = State.FLYING
var busy := false             # true cat timp ruleaza o tranzitie (ignora apasarile de butoane)
var question_asked := false   # mesajul de 30 de minute apare o singura data

var flight_time := 0.0
var biome_idx := 0
var biome_time := 0.0
var bob_tween: Tween
var biome_tween: Tween
var zoom_tweens := {}
var dragon_base_pos := Vector2.ZERO
var dragon_base_scale := Vector2.ONE
var base_scales := {}
var question_text := ""
var mini_fer := MiniFereastra.new()

@onready var backgrounds: Node2D = $Backgrounds
@onready var biomes: Array[CanvasItem] = [
	$Backgrounds/BgMunte,
	$Backgrounds/BgMare,
	$Backgrounds/BgPasune,
]
@onready var restpoint: CanvasItem = $Backgrounds/Restpoint
@onready var acasa: CanvasItem = $Backgrounds/Acasa
@onready var dragon: Node2D = $dragon
@onready var clock: Label = $Label
@onready var panel: Control = $PanelMesaj
@onready var message: Label = $PanelMesaj/Label
@onready var btn_exit: BaseButton = $exit
@onready var btn_pause: BaseButton = $pause
@onready var btn_continue: BaseButton = $continue
@onready var fade: ColorRect = $ColorRect
var dragon_anim: AnimatedSprite2D


func _ready() -> void:
	if TEST_MODE:
		CHECK_SECONDS = 10.0
		MAX_SECONDS = 35.0
		BIOME_SECONDS = 6.0
		FADE_TIME = 3.0

	# textul intrebarii = cel scris de tine in Label, in editor
	question_text = message.text
	if question_text.strip_edges() == "":
		question_text = "Ai învățat încă 30 de minute!\nCe vrei să faci?"

	# ordinea de desenare: panoul inaintea butoanelor, fade-ul ultimul
	move_child(panel, btn_exit.get_index())
	move_child(fade, get_child_count() - 1)

	# fade-ul sa nu blocheze click-urile si sa porneasca invizibil
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.color = Color.BLACK
	fade.modulate.a = 0.0

	var view := get_viewport_rect().size

	# cele 3 peisaje de zbor: aliniate exact unul peste altul
	for b in biomes:
		_fit_to_screen(b, view)
		base_scales[b] = (b as Node2D).scale
		b.modulate.a = 1.0
		b.hide()
	biomes[0].show()
	backgrounds.move_child(biomes[0], backgrounds.get_child_count() - 1)
	_start_zoom(biomes[0])

	# popasul si acasa: potrivite pe tot ecranul si ascunse pana la nevoie
	_fit_to_screen(restpoint, view)
	_fit_to_screen(acasa, view)
	restpoint.modulate.a = 1.0
	acasa.modulate.a = 1.0
	restpoint.hide()
	acasa.hide()

	dragon_anim = dragon as AnimatedSprite2D
	dragon_base_pos = dragon.position
	dragon_base_scale = dragon.scale

	panel.hide()
	_show_buttons(true, true, true)   # in zbor: toate butoanele mereu pe ecran

	btn_exit.pressed.connect(_on_exit)
	btn_pause.pressed.connect(_on_pause)
	btn_continue.pressed.connect(_on_continue)

	add_child(mini_fer)
	mini_fer.pauza_ceruta.connect(_on_pause)

	_update_clock()
	_start_flying()


# potriveste un Sprite2D / AnimatedSprite2D pe latimea ecranului, centrat
func _fit_to_screen(node: CanvasItem, view: Vector2) -> void:
	var tex: Texture2D = null
	var centered := true
	if node is Sprite2D:
		var s := node as Sprite2D
		tex = s.texture
		centered = s.centered
	elif node is AnimatedSprite2D:
		var a := node as AnimatedSprite2D
		if a.sprite_frames:
			tex = a.sprite_frames.get_frame_texture(a.animation, 0)
		centered = a.centered
	if tex == null:
		push_warning("'%s' nu are textura setata, nu il pot afisa." % node.name)
		return
	var n2 := node as Node2D
	var k: float = view.x / float(tex.get_width())
	n2.scale = Vector2(k, k)
	n2.position = view / 2.0 if centered else Vector2.ZERO


func _process(delta: float) -> void:
	_update_mini()

	# timpul merge si cat timp intrebarea asteapta raspuns
	if state != State.FLYING and state != State.ASKING:
		return

	flight_time += delta
	_update_clock()

	biome_time += delta
	if biome_time >= BIOME_SECONDS:
		biome_time = 0.0
		_next_biome()

	if flight_time >= MAX_SECONDS:
		_finish_session()
	elif not question_asked and flight_time >= CHECK_SECONDS:
		question_asked = true
		_ask_question()


func _update_mini() -> void:
	var status := "Zbor"
	match state:
		State.ASKING:
			status = "30 min! Vrei o pauză?"
		State.RESTING:
			status = "Pauză"
		State.FINISHED:
			status = "Sesiune gata"
	var poate_pauza := not busy and (state == State.FLYING or state == State.ASKING)
	mini_fer.actualizeaza(clock.text, status, poate_pauza)


func _update_clock() -> void:
	var t := int(flight_time)
	clock.text = "%02d:%02d:%02d" % [int(t / 3600.0), int(t / 60.0) % 60, t % 60]


func _show_buttons(e: bool, p: bool, c: bool) -> void:
	btn_exit.visible = e
	btn_pause.visible = p
	btn_continue.visible = c


# ---------------- PEISAJE ----------------
# peisajul nou apare PE DEASUPRA celui vechi, care ramane opac dedesubt
func _next_biome() -> void:
	var old := biomes[biome_idx]
	biome_idx = (biome_idx + 1) % biomes.size()
	var nw := biomes[biome_idx]

	backgrounds.move_child(nw, backgrounds.get_child_count() - 1)
	nw.modulate.a = 0.0
	nw.show()
	_start_zoom(nw)

	if biome_tween:
		biome_tween.kill()
	biome_tween = create_tween()
	biome_tween.tween_property(nw, "modulate:a", 1.0, FADE_TIME)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	biome_tween.finished.connect(func():
		if old != nw:
			old.hide()
	)


func _start_zoom(b: CanvasItem) -> void:
	var node := b as Node2D
	var base: Vector2 = base_scales[b]
	var old_tw: Tween = zoom_tweens.get(b)
	if old_tw:
		old_tw.kill()
	node.scale = base
	var tw := create_tween()
	tw.tween_property(node, "scale", base * ZOOM_AMOUNT, BIOME_SECONDS + FADE_TIME * 2.0)\
		.set_trans(Tween.TRANS_LINEAR)
	zoom_tweens[b] = tw


# ascunde / arata scena de zbor (peisaje + dragon)
func _hide_flight_scene() -> void:
	for b in biomes:
		b.hide()
	dragon.hide()


func _show_flight_scene() -> void:
	for i in biomes.size():
		biomes[i].visible = (i == biome_idx)
		biomes[i].modulate.a = 1.0
	_start_zoom(biomes[biome_idx])


# ---------------- DRAGON ----------------
func _find_anim(candidates: Array) -> String:
	if dragon_anim == null or dragon_anim.sprite_frames == null:
		return ""
	for n in candidates:
		if dragon_anim.sprite_frames.has_animation(n):
			return n
	return ""


func _start_flying() -> void:
	state = State.FLYING
	panel.hide()
	_show_buttons(true, true, true)
	dragon.position = dragon_base_pos
	dragon.scale = dragon_base_scale
	dragon.show()
	var fly := _find_anim(FLY_NAMES)
	if fly != "":
		dragon_anim.play(fly)
	_start_bob()


func _start_bob() -> void:
	if bob_tween:
		bob_tween.kill()
	dragon.position = dragon_base_pos
	bob_tween = create_tween().set_loops()
	bob_tween.tween_property(dragon, "position:y", dragon_base_pos.y - 10.0, 1.2).set_trans(Tween.TRANS_SINE)
	bob_tween.tween_property(dragon, "position:y", dragon_base_pos.y + 10.0, 1.2).set_trans(Tween.TRANS_SINE)


# animatia "down": dragonul coboara pe ecran in timp ce ruleaza cadrele de picaj
func _dragon_dive() -> void:
	if bob_tween:
		bob_tween.kill()
	var down := _find_anim(DOWN_NAMES)
	if down != "":
		dragon_anim.sprite_frames.set_animation_loop(down, false)
		dragon_anim.play(down)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(dragon, "position", dragon_base_pos + DIVE_OFFSET, DIVE_TIME)\
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_property(dragon, "scale", dragon_base_scale * 0.8, DIVE_TIME)
	await tw.finished


# porneste animatia dragonului culcat (daca e AnimatedSprite2D)
func _play_culcat() -> void:
	var spr := get_node_or_null("Backgrounds/Restpoint/culcat") as AnimatedSprite2D
	if spr == null or spr.sprite_frames == null:
		return
	var names := spr.sprite_frames.get_animation_names()
	if names.size() > 0:
		spr.play(names[0])


# ---------------- FLUX ----------------
func _ask_question() -> void:
	state = State.ASKING
	message.text = question_text
	panel.show()
	mini_fer.notifica("Au trecut 30 de minute. Intra in aplicatie daca vrei o pauza.")


# 1) animatia down  2) fade la negru  3) arata destinatia  4) fade inapoi
func _travel_to(target: CanvasItem, new_state: State) -> void:
	state = new_state          # opreste ceasul imediat
	if biome_tween:
		biome_tween.kill()
	await _dragon_dive()
	await _fade_to(1.0, 0.7)
	_hide_flight_scene()
	target.show()
	target.modulate.a = 1.0
	# muta destinatia deasupra celorlalte, in caz ca ordinea s-a schimbat
	backgrounds.move_child(target, backgrounds.get_child_count() - 1)
	if target == restpoint:
		_play_culcat()
	await _fade_to(0.0, 0.7)


func _on_pause() -> void:
	if busy or state == State.RESTING or state == State.FINISHED:
		return
	busy = true
	panel.hide()
	_show_buttons(false, false, false)
	await _travel_to(restpoint, State.RESTING)
	_show_buttons(true, false, true)   # la popas: fara Pause, ramane Exit + Continue
	busy = false


func _on_continue() -> void:
	if busy:
		return
	match state:
		State.ASKING:
			# raspunsul "continua" la mesajul de 30 de minute
			panel.hide()
			state = State.FLYING
		State.RESTING:
			busy = true
			_show_buttons(false, false, false)
			await _fade_to(1.0, 0.5)
			restpoint.hide()
			_show_flight_scene()
			_start_flying()
			await _fade_to(0.0, 0.5)
			busy = false
		_:
			pass


func _on_exit() -> void:
	if busy:
		return
	busy = true
	panel.hide()
	_show_buttons(false, false, false)
	await _fade_to(1.0, 1.0)
	get_tree().change_scene_to_file(MENU_SCENE)


func _finish_session() -> void:
	mini_fer.notifica("Sesiunea s-a terminat. E timpul pentru odihna!")
	busy = true
	panel.hide()
	_show_buttons(false, false, false)
	await _travel_to(acasa, State.FINISHED)
	message.text = FINAL_TEXT
	panel.show()
	_show_buttons(true, false, false)   # la final: doar Exit
	busy = false


func _fade_to(alpha: float, t: float) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "modulate:a", alpha, t)
	await tw.finished
