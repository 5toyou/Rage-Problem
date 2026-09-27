class_name Door
extends StaticBody2D

@export var open_distance_tiles: Vector2 = Vector2(0, -2) # Slide up 2 tiles when opened
@export var grid_size: int = 16
@export var open_speed: float = 0.4

@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var sprite: Sprite2D = $Sprite2D
@onready var door_sound: AudioStreamPlayer2D = $Door_sound

var start_position: Vector2
var is_open: bool = false

func _ready() -> void:
	start_position = global_position

func play_open_sound() -> void:
	if door_sound:
		door_sound.play()

func open() -> void:
	if is_open:
		return
	is_open = true
	
	# Disable collision so player can pass through
	collision_shape.set_deferred("disabled", true)
	
	# Smoothly slide open using a Tween
	var target_pos = start_position + (open_distance_tiles * float(grid_size))
	var tween = create_tween()
	tween.tween_property(self, "global_position", target_pos, open_speed)\
		 .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func close() -> void:
	if not is_open:
		return
	is_open = false
	
	var tween = create_tween()
	tween.tween_property(self, "global_position", start_position, open_speed)\
		 .set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	await tween.finished
	collision_shape.disabled = false
