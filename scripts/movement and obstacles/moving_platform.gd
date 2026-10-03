extends Node2D

@export var speed: float = 50.0
@export var wait_time: float = 1.0

@onready var platform = $AnimatableBody2D
@onready var target_marker = $Marker2D

func _ready() -> void:
	# Hide the marker in-game just in case
	target_marker.visible = false
	
	var start_pos = platform.global_position
	var target_pos = target_marker.global_position
	
	var distance = start_pos.distance_to(target_pos)
	var duration = distance / speed if speed > 0 else 1.0

	# Create an infinitely looping physics Tween
	var tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_loops()
	
	# Move to the marker
	tween.tween_property(platform, "global_position", target_pos, duration)
	tween.tween_interval(wait_time)
	
	# Move back to the start
	tween.tween_property(platform, "global_position", start_pos, duration)
	tween.tween_interval(wait_time)
