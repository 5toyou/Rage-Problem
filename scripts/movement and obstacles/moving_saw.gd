extends Area2D

@export_category("Grid & Movement")
@export var grid_size: int = 16 # Розмір тайла в пікселях
@export var move_distance_tiles: Vector2 = Vector2(4, 0) # Дистанція руху в тайлах (наприклад, 4 тайли вправо)
@export var speed: float = 2.0 # Швидкість руху

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

var start_position: Vector2
var move_distance_pixels: Vector2
var time_passed: float = 0.0

func _ready() -> void:
	start_position = global_position
	move_distance_pixels = move_distance_tiles * float(grid_size)
	
	body_entered.connect(_on_body_entered)
	
	if animated_sprite:
		animated_sprite.play("default")

func _process(delta: float) -> void:
	# Лінійний рух туди-сюди
	time_passed += delta * speed
	var factor = (sin(time_passed) + 1.0) / 2.0
	global_position = start_position + (move_distance_pixels * factor)

func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player") and body.has_method("die"):
		body.die()
