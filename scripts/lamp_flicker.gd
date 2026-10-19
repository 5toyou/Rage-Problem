extends PointLight2D

@export var base_energy: float = 1.0
@export var flicker_intensity: float = 0.05

var time: float = 1.0

func _process(delta: float) -> void:
	time += delta * 12.0
	# Subtle random noise flicker
	energy = base_energy + sin(time) * flicker_intensity + randf_range(-0.10, 0.05)
