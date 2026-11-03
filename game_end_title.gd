extends Area2D

@export var end_screen_scene: PackedScene 

func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	print("Entered by: ", body.name) # Check if this prints in the Output log!
	
	if body.is_in_group("player"):
		if body.has_method("set_active"):
			body.set_active(false)
		else:
			body.set_process(false)
			body.set_physics_process(false)

		if end_screen_scene:
			var end_screen_instance = end_screen_scene.instantiate()
			get_tree().current_scene.add_child(end_screen_instance)
			if end_screen_instance.has_method("show_end_screen"):
				end_screen_instance.show_end_screen()
		else:
			push_warning("End Screen Scene is not assigned in the Inspector!")
		
		set_deferred("monitoring", false)
