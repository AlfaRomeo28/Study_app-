extends Control  

@export var fade_duration: float = 0.5

@onready var fade_rect: ColorRect = $FadeRect
@onready var ad_button: BaseButton = $Ad_Button
@onready var bp_button: BaseButton = $Bp_Button
@onready var back_button: BaseButton = $Back

var _changing := false

func _ready() -> void:
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.color = Color(0, 0, 0, 0)

	ad_button.pressed.connect(_go_to.bind("res://adventure.tscn"))
	bp_button.pressed.connect(_go_to.bind("res://battle_plan.tscn"))
	back_button.pressed.connect(_go_to.bind("res://meniu_moduri.tscn"))

func _go_to(scene_path: String) -> void:
	if _changing:
		return
	_changing = true


	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP

	var tween := create_tween()
	tween.tween_property(fade_rect, "color:a", 1.0, fade_duration)
	await tween.finished

	get_tree().change_scene_to_file(scene_path)
