extends CanvasLayer
# Fereastra mica cu timer + notificare Windows. Se adauga din scriptul scenei zbor.

signal pauza_ceruta

const MARIME_MINI := Vector2i(320, 180)

var activ := false
var _mod_vechi := Window.MODE_WINDOWED
var _marime_veche := Vector2i.ZERO
var _pozitie_veche := Vector2i.ZERO
var _scalare_veche := Window.CONTENT_SCALE_MODE_DISABLED
var _top_vechi := false
var _ultimul_mod := Window.MODE_WINDOWED

var _fundal: ColorRect
var _timp: Label
var _status: Label
var _btn_pauza: Button


func _ready() -> void:
	layer = 100

	_fundal = ColorRect.new()
	_fundal.color = Color("2b1d14")
	add_child(_fundal)
	_fundal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var cutie := VBoxContainer.new()
	cutie.alignment = BoxContainer.ALIGNMENT_CENTER
	_fundal.add_child(cutie)
	cutie.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_timp = Label.new()
	_timp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timp.add_theme_font_size_override("font_size", 48)
	cutie.add_child(_timp)

	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cutie.add_child(_status)

	var rand := HBoxContainer.new()
	rand.alignment = BoxContainer.ALIGNMENT_CENTER
	cutie.add_child(rand)

	_btn_pauza = Button.new()
	_btn_pauza.text = "Pauză"
	_btn_pauza.pressed.connect(_cere_pauza)
	rand.add_child(_btn_pauza)

	var btn_mare := Button.new()
	btn_mare.text = "Mărește"
	btn_mare.pressed.connect(iesi)
	rand.add_child(btn_mare)

	_fundal.hide()


func _process(_delta: float) -> void:
	if activ:
		return
	var mod := get_window().mode
	if mod == Window.MODE_MINIMIZED:
		_intra()
	else:
		_ultimul_mod = mod


func actualizeaza(timp: String, status: String, poate_pauza: bool) -> void:
	_timp.text = timp
	_status.text = status
	_btn_pauza.visible = poate_pauza


func _intra() -> void:
	activ = true
	var w := get_window()
	_mod_vechi = _ultimul_mod

	w.mode = Window.MODE_WINDOWED
	await get_tree().process_frame

	_marime_veche = w.size
	_pozitie_veche = w.position
	_scalare_veche = w.content_scale_mode
	_top_vechi = w.always_on_top

	w.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	w.size = MARIME_MINI
	var ecran := DisplayServer.screen_get_usable_rect(w.current_screen)
	w.position = Vector2i(ecran.end.x - MARIME_MINI.x - 20, ecran.position.y + 50)
	w.always_on_top = true
	_fundal.show()


func iesi() -> void:
	if not activ:
		return
	var w := get_window()
	w.always_on_top = _top_vechi
	w.size = _marime_veche
	w.position = _pozitie_veche
	w.content_scale_mode = _scalare_veche
	w.mode = _mod_vechi
	_fundal.hide()
	await get_tree().process_frame
	activ = false


func _cere_pauza() -> void:
	await iesi()
	pauza_ceruta.emit()


# trimite notificare doar daca nu te uiti deja la scena mare
func notifica(text: String) -> void:
	var w := get_window()
	if not activ and w.has_focus():
		return
	w.request_attention()   # clipeste iconita din taskbar
	if OS.get_name() != "Windows":
		return
	var sigur := text.replace("'", "''")
	var script := "Add-Type -AssemblyName System.Windows.Forms; Add-Type -AssemblyName System.Drawing; " \
		+ "$n = New-Object System.Windows.Forms.NotifyIcon; " \
		+ "$n.Icon = [System.Drawing.SystemIcons]::Information; $n.Visible = $true; " \
		+ "$n.ShowBalloonTip(10000, 'Study App', '" + sigur + "', 'Info'); " \
		+ "Start-Sleep -Seconds 10; $n.Dispose()"
	OS.create_process("powershell.exe", ["-NoProfile", "-WindowStyle", "Hidden", "-Command", script])
