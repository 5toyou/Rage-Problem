extends AnimatableBody2D

@export var shake_time: float = 0.5
@export var respawn_time: float = 3.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var player_detector: Area2D = $PlayerDetector
@onready var respawn_timer: Timer = $RespawnTimer

var is_crumbling: bool = false

func _ready() -> void:
	player_detector.body_entered.connect(_on_body_entered)
	respawn_timer.timeout.connect(_on_respawn_timer_timeout)
	sprite.play("idle")

func _on_body_entered(body: Node2D) -> void:
	if is_crumbling:
		return
		
	if body.is_in_group("player"):
		_start_crumble()

func _start_crumble() -> void:
	is_crumbling = true
	sprite.play("shake")
	
	# Wait for shaking duration before breaking
	await get_tree().create_timer(shake_time).timeout
	
	# Break block
	sprite.play("break") # or hide sprite if no break animation
	collision_shape.set_deferred("disabled", true)
	
	# Start cooldown timer for restoring
	respawn_timer.start(respawn_time)

func _on_respawn_timer_timeout() -> void:
	# Restore block
	collision_shape.set_deferred("disabled", false)
	sprite.play("respawn")
	await sprite.animation_finished
	
	sprite.play("idle")
	is_crumbling = false
