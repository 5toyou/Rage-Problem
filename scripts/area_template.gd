extends Node2D

@onready var player = get_node_or_null("player")

func _ready() -> void:
	# Guarantees gameplay physics and movement inputs process upon entering any area
	get_tree().paused = false
	Engine.time_scale = 1.0
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN

	music_manager.start_ambient_mode(["Ambient1", "Ambient2", "Ambient3"])
	
	# 1. Safely locate snow_particles inside the player or scene tree
	var snow_particles: CPUParticles2D = null
	
	if player:
		snow_particles = player.get_node_or_null("Camera2D/snow_particles")
	
	if not snow_particles:
		var p = get_tree().get_first_node_in_group("player")
		if p:
			snow_particles = p.get_node_or_null("Camera2D/snow_particles")

	# 2. Toggle particles based on the level's group
	if snow_particles:
		var operates_in_snow = is_in_group("snow_area")
		snow_particles.emitting = operates_in_snow
		snow_particles.visible = operates_in_snow
		snow_particles.z_as_relative = false
		snow_particles.z_index = -1

	# 3. Connect player climb signal safely
	if player and player.has_signal("climb_mode_changed"):
		player.climb_mode_changed.connect(_on_player_climb_mode_changed)

func _on_player_climb_mode_changed(is_climbing: bool) -> void:
	if is_climbing:
		pass
	else:
		pass
