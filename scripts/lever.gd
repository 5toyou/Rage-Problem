extends Area2D

@export var target_door: Door
@export var is_one_time_use: bool = true

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var prompt_hud: Node = $PromptHUD # Label or Sprite2D
@onready var lever_sound: AudioStreamPlayer2D = $Lever_sound
# 1. Get reference to the PointLight2D node
@onready var point_light: PointLight2D = $PointLight2D # or $AnimatedSprite2D/PointLight2D if nested

var player_in_range: bool = false
var is_activated: bool = false
var prompt_tween: Tween

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	
	if prompt_hud:
		prompt_hud.visible = false

func _unhandled_input(event: InputEvent) -> void:
	if player_in_range and event.is_action_pressed("interact"):
		if is_activated and is_one_time_use:
			return
		
		toggle_lever()

func toggle_lever() -> void:
	is_activated = !is_activated
	
	# Hide prompt immediately on activation
	if is_activated and is_one_time_use:
		_show_prompt(false)
	
	# 2. Toggle the light state when activated
	if point_light:
		point_light.enabled = not is_activated # Turns OFF when activated, ON when deactivated
	
	# Play non-looping animation forward or backward
	if animated_sprite:
		if is_activated:
			animated_sprite.play("toggle")
		else:
			animated_sprite.play_backwards("toggle")
	
	# Play lever sound and wait for it to finish before opening the door
	if lever_sound:
		lever_sound.play()
		await lever_sound.finished
	
	# Trigger target door and play door sound sequentially
	if target_door:
		if is_activated:
			target_door.open()
			if target_door.has_method("play_open_sound"):
				target_door.play_open_sound()
		else:
			target_door.close()

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		if is_activated and is_one_time_use:
			return
		player_in_range = true
		_show_prompt(true)

func _on_body_exited(body: Node2D) -> void:
	if body.is_in_group("player"):
		player_in_range = false
		_show_prompt(false)

func _show_prompt(should_show: bool) -> void:
	if not prompt_hud:
		return
		
	if prompt_tween:
		prompt_tween.kill()
		
	if should_show:
		prompt_hud.visible = true
	else:
		prompt_hud.visible = false
