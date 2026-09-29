extends Node2D

@onready var player = get_node_or_null("player")

func _ready() -> void:
	#music_manager.play_music("soundtrack_3")
	
	if player and player.has_signal("climb_mode_changed"):
		player.climb_mode_changed.connect(_on_player_climb_mode_changed)


func _on_player_climb_mode_changed(is_climbing: bool) -> void:
	if is_climbing:
		#music_manager.play_music("soundtrack_3_var")
		pass
	else:
		#music_manager.play_music("soundtrack_3")
		pass
