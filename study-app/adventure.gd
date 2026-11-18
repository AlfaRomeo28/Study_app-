extends Control

@export var fade_duration: float = 0.5
@export var fly_delay: float = 2 

@onready var anim: AnimatedSprite2D = $AnimatedSprite2D
@onready var start_button: BaseButton = $Start1
@onready var back_button: BaseButton = $Back
@onready var fade_rect: ColorRect = $ColorRect

var _busy := false

func _ready() -> void:
	# fade in la intrarea în scenă
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade_rect.color = Color(0, 0, 0, 0)
	create_tween().tween_property(fade_rect, "color:a", 0.0, fade_duration)

	anim.play("idle")

	start_button.pressed.connect(_on_start_pressed)
	back_button.pressed.connect(_on_back_pressed)

func _on_start_pressed() -> void:
	if _busy:
		return
	_busy = true
	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP

	anim.stop()        # oprește idle
	anim.play("fly")   # pornește fly

	await get_tree().create_timer(fly_delay).timeout
	await _fade_to_black()
	get_tree().change_scene_to_file("res://zbor.tscn")

func _on_back_pressed() -> void:
	if _busy:
		return
	_busy = true
	fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP

	await _fade_to_black()
	get_tree().change_scene_to_file("res://Focus.tscn")

func _fade_to_black() -> void:
	var tween := create_tween()
	tween.tween_property(fade_rect, "color:a", 1.0, fade_duration)
	await tween.finished
