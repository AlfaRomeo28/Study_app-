extends Control

@onready var play_button: Button = $Play
@onready var exit_button: Button = $Exit
@onready var anim_player: AnimationPlayer = $AnimationPlayer
@onready var fade_rect: ColorRect = $ColorRect


func _ready() -> void:
	# fara negru la start: fade_rect transparent
	fade_rect.color = Color(0, 0, 0, 0)
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE




func _on_play_pressed() -> void:
	play_button.disabled = true
	exit_button.disabled = true

	anim_player.play("Walk_in")
	await anim_player.animation_finished

	var tween := create_tween()
	tween.tween_property(fade_rect, "color:a", 1.0, 1.5)
	await tween.finished

	get_tree().change_scene_to_file("res://meniu_moduri.tscn")


func _on_exit_pressed() -> void:
	get_tree().quit()
