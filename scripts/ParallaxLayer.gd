extends ParallaxLayer

# Adjust scrolling speed for this layer (e.g., 20 for background, 60 for pillars)
@export var scroll_speed: Vector2 = Vector2(20.0, 0.0)

func _process(delta: float) -> void:
	# Moves the parallax layer infinitely over time
	motion_offset += scroll_speed * delta
