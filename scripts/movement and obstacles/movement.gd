extends CharacterBody2D 

# Movement parameters 
const speed = 100.0 
const sprint_speed = 170.0 
const air_acceleration = 1100.0 
const air_deceleration = 400.0 
const jump_velocity = -320.0 
const jump_cutoff = 0.4 
const wall_slide_speed = 55.0 

# Wall jump parameters 
const wall_jump_velocity_x = 125.0 
const wall_jump_velocity_y = -275.0 
const wall_jump_lock_time = 0.15 # Briefly locks horizontal input after a wall jump
const wall_coyote_time = 0.1     # Forgiveness window after leaving a wall

const coyote_time = 0.15        # Time window (seconds) to jump after walking off a ledge 
const jump_buffer_time = 0.12   # Time window (seconds) to remember jump input before landing 

# PARTICLES
@export var landing_particles: GPUParticles2D
@export var wall_slide_particles: GPUParticles2D

# Sound FX 
@export var walk_sounds: Array[AudioStream] = [] 
@export var jump_sounds: Array[AudioStream] = [] 
@export var land_sounds: Array[AudioStream] = [] 
@export var wall_slide_sound: AudioStream 
@export var death_sound: AudioStream 
@export var step_interval_walk = 0.32 
@export var step_interval_run = 0.20 

# Raycast offsets for wall detection
@export var wall_ray_top_offset: float = -12.0
@export var wall_ray_bottom_offset: float = 8.0
@export var wall_ray_distance: float = 6.0

@onready var animated_sprite = $AnimatedSprite2D 
@onready var audio_player = get_node_or_null("AudioStreamPlayer2D") 

var slide_audio_player: AudioStreamPlayer2D 
var gravity = ProjectSettings.get_setting("physics/2d/default_gravity") 
var is_wall_sliding = false 
var is_dead = false 
var can_move = true   # Controls whether player input is registered 
var was_running_on_jump = false 
var last_wall_normal = 0.0 
var slide_wall_normal = 0.0   # Separate wall tracking for sticky sliding

var coyote_timer = 0.0 
var jump_buffer_timer = 0.0 
var wall_jump_lock_timer = 0.0
var wall_coyote_timer = 0.0
var footstep_timer = 0.0 
var air_time = 0.0            # Tracks actual time spent airborne
var just_spawned = true       # Prevents landing particles on level load


func _ready(): 
	add_to_group("player") # Automatically adds player to "player" group for PauseMenu 
	 
	# Create and configure slide audio player 
	slide_audio_player = AudioStreamPlayer2D.new() 
	slide_audio_player.bus = "Sound" 
	add_child(slide_audio_player) 

	if audio_player: 
		audio_player.bus = "Sound" 

	# Fallback node search if not assigned in Inspector
	if not landing_particles:
		landing_particles = get_node_or_null("landing_particles") as GPUParticles2D
	if not wall_slide_particles:
		wall_slide_particles = get_node_or_null("wall_slide_particles") as GPUParticles2D

	# Force particle nodes off on scene start
	if landing_particles:
		landing_particles.one_shot = true
		landing_particles.emitting = false

	if wall_slide_particles:
		wall_slide_particles.one_shot = false
		wall_slide_particles.emitting = false


# Called by Pause_menu.gd when menu opens/closes 
func set_active(active: bool) -> void: 
	can_move = active 
	if not can_move: 
		velocity.x = 0.0 
		footstep_timer = 0.0 
		if slide_audio_player and slide_audio_player.playing: 
			slide_audio_player.stop() 
		if wall_slide_particles:
			wall_slide_particles.emitting = false


func _physics_process(delta): 
	if is_dead: 
		return 

	# Only take input direction if can_move is true 
	var direction = Input.get_axis("move_left", "move_right") if can_move else 0.0 
	var wall_normal = get_wall_normal().x 
	
	# Update sticky wall normal when touching a wall
	if wall_normal != 0.0:
		slide_wall_normal = wall_normal

	var is_pressing_into_wall = (direction < 0 and wall_normal > 0) or (direction > 0 and wall_normal < 0) 
	
	# CANCEL WALL SLIDE: Detect when pressing direction key away from wall
	var is_pressing_away = (direction < 0 and slide_wall_normal < 0) or (direction > 0 and slide_wall_normal > 0)

	# Update Wall Jump Lock & Wall Coyote Timers
	if wall_jump_lock_timer > 0.0:
		wall_jump_lock_timer -= delta

	if is_wall_sliding or is_on_wall():
		wall_coyote_timer = wall_coyote_time
	else:
		wall_coyote_timer -= delta

	# 1. Gravity, Timers & Landing Logic
	if is_on_floor(): 
		if just_spawned:
			just_spawned = false
			air_time = 0.0
		elif air_time > 0.15: # Ignore small ground steps / micro-drops
			if landing_particles:
				landing_particles.restart()
			
			var sfx_to_play = land_sounds if not land_sounds.is_empty() else jump_sounds
			play_sfx(sfx_to_play, 0.85, 0.98)

		air_time = 0.0
		coyote_timer = coyote_time 
		last_wall_normal = 0.0 
	else: 
		air_time += delta
		coyote_timer -= delta 
		velocity.y += gravity * delta 

	# Jump Buffer Input (Only accept press if can_move is true) 
	if can_move and Input.is_action_just_pressed("jump"): 
		jump_buffer_timer = jump_buffer_time 
	else: 
		jump_buffer_timer -= delta 

	# 2. Wall Slide 
	if is_on_wall() and not is_on_floor() and velocity.y > 0 and check_is_full_wall(slide_wall_normal): 
		if is_pressing_away:
			is_wall_sliding = false
		elif is_wall_sliding or is_pressing_into_wall: 
			is_wall_sliding = true 
			velocity.y = min(velocity.y, wall_slide_speed) 
		else: 
			is_wall_sliding = false 
	else: 
		is_wall_sliding = false 

	handle_wall_slide_sound() 

	# Particles for wall sliding (handles both left and right walls)
	if wall_slide_particles:
		if is_wall_sliding:
			wall_slide_particles.emitting = true
			wall_slide_particles.position.x = -6.0 if slide_wall_normal > 0 else 6.0
			wall_slide_particles.scale.x = 1.0 if slide_wall_normal > 0 else -1.0
		else:
			wall_slide_particles.emitting = false

# 3. Jump & Wall Jump (with Coyote Time, Buffer & Corner Hops) 
	if jump_buffer_timer > 0.0: 
		if is_on_floor() or coyote_timer > 0.0: 
			velocity.y = jump_velocity 
			coyote_timer = 0.0 
			jump_buffer_timer = 0.0 
			play_sfx(jump_sounds) 
		elif wall_coyote_timer > 0.0: 
			var jump_wall = wall_normal if wall_normal != 0.0 else slide_wall_normal
			if jump_wall == 0.0:
				jump_wall = last_wall_normal

			if jump_wall != 0.0: 
				# Check if the player is holding the directional key TOWARD the wall
				var holding_toward_wall = (direction < 0 and jump_wall > 0) or (direction > 0 and jump_wall < 0)
				
				if holding_toward_wall:
					# CLIMB / CORNER HOP: Push straight up and maintain movement onto the platform
					velocity.y = wall_jump_velocity_y 
					velocity.x = direction * speed
					wall_jump_lock_timer = 0.0 # Do NOT lock input so player glides onto floor
				else:
					# STANDARD WALL JUMP: Launch away from wall
					velocity.x = jump_wall * wall_jump_velocity_x 
					velocity.y = wall_jump_velocity_y 
					wall_jump_lock_timer = wall_jump_lock_time # Briefly lock input
				
				last_wall_normal = jump_wall 
				is_wall_sliding = false
				wall_coyote_timer = 0.0
				jump_buffer_timer = 0.0 
				play_sfx(jump_sounds)

	if can_move and Input.is_action_just_released("jump") and velocity.y < 0: 
		velocity.y *= jump_cutoff 

	# 4. Horizontal Speed & Sprinting 
	var shift_pressed = (Input.is_action_pressed("run") or Input.is_key_pressed(KEY_SHIFT)) if can_move else false 
	var is_running = false 

	if is_on_floor() or is_wall_sliding or is_on_wall(): 
		was_running_on_jump = shift_pressed 
		is_running = shift_pressed 
	else: 
		is_running = shift_pressed and was_running_on_jump 

	var current_speed = sprint_speed if is_running else speed 

	if is_on_floor(): 
		if direction: 
			velocity.x = direction * current_speed 
		else: 
			velocity.x = 0 
	elif is_wall_sliding:
		velocity.x = -slide_wall_normal * 10.0
	else: 
		# Ignore player horizontal input if locked from a wall jump
		if wall_jump_lock_timer <= 0.0:
			if direction: 
				velocity.x = move_toward(velocity.x, direction * current_speed, air_acceleration * delta) 
			else: 
				velocity.x = move_toward(velocity.x, 0, air_deceleration * delta) 

	# 5. Move & Collision 
	move_and_slide() 
	check_saw_collision() 

	if is_dead: 
		return 

	# 6. Footstep Sound Logic 
	if is_on_floor() and direction != 0 and abs(get_real_velocity().x) > 5.0: 
		footstep_timer -= delta 
		if footstep_timer <= 0.0: 
			play_sfx(walk_sounds, 0.92, 1.08) 
			footstep_timer = step_interval_run if is_running else step_interval_walk 
	else: 
		footstep_timer = 0.0 

	# 7. Animations 
	if is_wall_sliding: 
		animated_sprite.play("wall slide") 
		animated_sprite.flip_h = slide_wall_normal > 0 
	elif is_on_floor(): 
		if direction != 0 and abs(get_real_velocity().x) > 5.0: 
			animated_sprite.flip_h = direction < 0 
			if is_running: 
				animated_sprite.play("run") 
			else: 
				animated_sprite.play("walk") 
		else: 
			animated_sprite.play("idle") 
	else: 
		if direction != 0: 
			animated_sprite.flip_h = direction < 0 

		if velocity.y < 0: 
			animated_sprite.play("jump") 
		else: 
			animated_sprite.play("fall") 


# Helper function to cast two rays (top and bottom) ensuring wall covers body height
func check_is_full_wall(wall_normal_x: float) -> bool:
	if wall_normal_x == 0.0:
		return false

	var space_state = get_world_2d().direct_space_state
	if not space_state:
		return true

	var ray_dir = Vector2(-wall_normal_x * wall_ray_distance, 0)

	# Top ray check
	var query_top = PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0, wall_ray_top_offset),
		global_position + Vector2(0, wall_ray_top_offset) + ray_dir
	)
	query_top.exclude = [get_rid()]
	query_top.collision_mask = collision_mask
	var hit_top = space_state.intersect_ray(query_top)

	# Bottom ray check
	var query_bottom = PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0, wall_ray_bottom_offset),
		global_position + Vector2(0, wall_ray_bottom_offset) + ray_dir
	)
	query_bottom.exclude = [get_rid()]
	query_bottom.collision_mask = collision_mask
	var hit_bottom = space_state.intersect_ray(query_bottom)

	return not hit_top.is_empty() and not hit_bottom.is_empty()


# Universal SFX Helper 
func play_sfx(sound, min_pitch = 0.94, max_pitch = 1.06): 
	if not audio_player or not sound: 
		return 

	if sound is Array: 
		if sound.is_empty(): 
			return 
		audio_player.stream = sound.pick_random() 
	else: 
		audio_player.stream = sound 

	audio_player.pitch_scale = randf_range(min_pitch, max_pitch) 
	audio_player.play() 


func handle_wall_slide_sound(): 
	if not wall_slide_sound: 
		return 

	if is_wall_sliding and not slide_audio_player.playing: 
		slide_audio_player.stream = wall_slide_sound 
		slide_audio_player.play() 
	elif not is_wall_sliding and slide_audio_player.playing: 
		slide_audio_player.stop() 


func check_saw_collision(): 
	for i in get_slide_collision_count(): 
		var collision = get_slide_collision(i) 
		var collider = collision.get_collider() 

		if collider is TileMap: 
			var rid = collision.get_collider_rid() 
			var tile_coords = collider.get_coords_for_body_rid(rid) 

			for layer in collider.get_layers_count(): 
				var tile_data = collider.get_cell_tile_data(layer, tile_coords) 
				if tile_data and tile_data.get_custom_data("is_hazard"): 
					die() 
					return 


func die(): 
	if is_dead: 
		return 

	is_dead = true 
	velocity = Vector2.ZERO 

	if landing_particles:
		landing_particles.emitting = false
	if wall_slide_particles:
		wall_slide_particles.emitting = false

	if slide_audio_player and slide_audio_player.playing: 
		slide_audio_player.stop() 

	if audio_player: 
		audio_player.stop() 
	play_sfx(death_sound, 0.95, 1.05) 

	var col_shape = get_node_or_null("CollisionShape2D") 
	if col_shape: 
		col_shape.set_deferred("disabled", true) 

	animated_sprite.play("death") 

	if animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("death"): 
		if not animated_sprite.sprite_frames.get_animation_loop("death"): 
			await animated_sprite.animation_finished 
		else: 
			await get_tree().create_timer(0.8).timeout 
	else: 
		await get_tree().create_timer(0.8).timeout 

	get_tree().reload_current_scene()
