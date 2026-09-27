extends Area2D

func _on_body_entered(body):
	if body.is_in_group("player"):
		var current_scene_file = get_tree().current_scene.scene_file_path
		var next_level_number = current_scene_file.to_int() + 1
		var next_level_path = "res://scenes/areas/area_" + str(next_level_number) + ".tscn"

		if ResourceLoader.exists(next_level_path):
			# Save progress into GameManager
			GameManager.current_level_path = next_level_path
			GameManager.save_game()
			
			get_tree().call_deferred("change_scene_to_file", next_level_path)
		else:
			print("Could not find next level at: ", next_level_path)
