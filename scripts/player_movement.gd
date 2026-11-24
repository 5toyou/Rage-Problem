extends CharacterBody2D 

# Movement parameters 
const speed = 80.0 
const sprint_speed = 150.0 
const air_acceleration = 1100.0 
const air_deceleration = 400.0 
const jump_velocity = -320.0 
const jump_cutoff = 0.8 
const wall_slide_speed = 55.0 

# Ground Acceleration & Deceleration (Base Traction)
const default_ground_accel = 1200.0
const default_ground_decel = 1600.0

# Wall jump parameters 
const wall_jump_velocity_x = 200.0 
const wall_jump_velocity_y = -250.0 
const wall_jump_lock_time = 0.05 
const wall_coyote_time = 0.1      

# Ledge Assist / Mantle Parameters
@export var ledge_ray_top_offset: float = -20.0   
@export var ledge_ray_bottom_offset: float = -4.0 
@export var ledge_forward_distance: float = 12.0  
@export var ledge_vault_boost_y: float = -280.0   
@export var ledge_vault_boost_x: float = 150.0    

# CLIMB MODE PARAMETERS
@export var climb_speed: float = 90.0
@export var climb_acceleration: float = 350.0 
@export var climb_vault_velocity_y: float = -260.0
@export var climb_vault_velocity_x: float = 110.0
@export var climb_detect_distance: float = 24.0 
@export var climb_wall_offset: float = 10.0     

const coyote_time = 0.15        
const jump_buffer_time = 0.12   

# PARTICLES
@export var landing_particles: GPUParticles2D
@export var wall_slide_particles: GPUParticles2D

# Sound FX (Single streams; pitch varies for walk, jump, and land)
@export var walk_sound: AudioStream 
@export var jump_sound: AudioStream 
@export var land_sound: AudioStream 
@export var wall_slide_sound: AudioStream 

@export var chainsaw_equip_sound: AudioStream
@export var chainsaw_idle_sound: AudioStream
@export var death_sound: AudioStream 
@export var step_interval_walk = 0.32 
@export var step_interval_run = 0.20 

# Raycast offsets for wall detection
@export var wall_ray_top_offset: float = -12.0
@export var wall_ray_bottom_offset: float = 8.0
@export var wall_ray_distance: float = 6.0

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var audio_player: AudioStreamPlayer2D = get_node_or_null("AudioStreamPlayer2D") as AudioStreamPlayer2D
@onready var anim_player: AnimationPlayer = get_node_or_null("AnimationPlayer") as AnimationPlayer
@onready var chainsaw_pivot: Node2D = get_node_or_null("chainsaw_pivot") as Node2D
@onready var chainsaw: Node2D = get_node_or_null("chainsaw_pivot/chainsaw") as Node2D
@onready var spark_particles: GPUParticles2D = get_node_or_null("chainsaw_pivot/chainsaw/spark_particles") as GPUParticles2D

var slide_audio_player: AudioStreamPlayer2D 
var chainsaw_audio_player: AudioStreamPlayer2D
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity") 
var is_wall_sliding: bool = false 
var is_dead: bool = false 
var can_move: bool = true    
var was_running_on_jump: bool = false 
var last_wall_normal: float = 0.0 
var slide_wall_normal: float = 0.0    

# Persistent Facing Direction (1.0 = Right, -1.0 = Left)
var facing_dir: float = 1.0

# Climb State Variables
var is_climb_mode: bool = false
var is_climbing: bool = false
var is_equipping: bool = false
var must_release_jump_to_climb: bool = false
var is_ledge_vaulting: bool = false
var is_pit_dying: bool = false
var pit_dying_timer: float = 0.0

var coyote_timer: float = 0.0 
var jump_buffer_timer: float = 0.0 
var wall_jump_lock_timer: float = 0.0
var wall_coyote_timer: float = 0.0
var footstep_timer: float = 0.0 
var air_time: float = 0.0             
var just_spawned: bool = true        
var was_on_floor: bool = true

signal climb_mode_changed(is_climbing: bool)

func _ready() -> void: 
	add_to_group("player") 
	
	is_climb_mode = false
	is_climbing = false
	is_equipping = false
	must_release_jump_to_climb = false
	is_ledge_vaulting = false
	is_pit_dying = false
	
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	
	slide_audio_player = AudioStreamPlayer2D.new() 
	slide_audio_player.bus = "Sound" 
	add_child(slide_audio_player)
	
	chainsaw_audio_player = AudioStreamPlayer2D.new()
	chainsaw_audio_player.bus = "Sound"
	add_child(chainsaw_audio_player)

	if audio_player: 
		audio_player.bus = "Sound" 

	if not landing_particles:
		landing_particles = get_node_or_null("landing_particles") as GPUParticles2D
	if not wall_slide_particles:
		wall_slide_particles = get_node_or_null("wall_slide_particles") as GPUParticles2D

	if landing_particles:
		landing_particles.one_shot = true
		landing_particles.emitting = false

	if wall_slide_particles:
		wall_slide_particles.one_shot = false
		wall_slide_particles.emitting = false

	if chainsaw_pivot:
		chainsaw_pivot.visible = false

	if spark_particles:
		spark_particles.emitting = false

	var transition_active = false
	if Engine.has_singleton("SceneTransition"):
		var transition = Engine.get_singleton("SceneTransition")
		if transition and "is_transitioning" in transition and transition.is_transitioning:
			transition_active = true
			
	if transition_active:
		set_active(false)


func _exit_tree() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	
	if is_climb_mode:
		is_climb_mode = false
		is_climbing = false
		is_equipping = false
		is_ledge_vaulting = false
		climb_mode_changed.emit(false)


func _unhandled_input(event: InputEvent) -> void:
	if can_move and not is_dead and not is_equipping and event.is_action_pressed("toggle_climb") and not event.is_echo():
		if not is_climb_mode:
			if is_on_floor() and abs(velocity.x) < 5.0:
				equip_climb_gear()
		else:
			if is_on_floor() and abs(velocity.x) < 5.0:
				is_climb_mode = false
				is_climbing = false
				must_release_jump_to_climb = false
				climb_mode_changed.emit(false)


func equip_climb_gear() -> void:
	is_equipping = true
	is_climb_mode = true
	is_ledge_vaulting = false
	velocity.x = 0.0
	
	play_sfx(chainsaw_equip_sound, false)
	if animated_sprite and animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("chainsaw_equip"):
		animated_sprite.play("chainsaw_equip")
	if anim_player and anim_player.has_animation("chainsaw_equip"):
		anim_player.play("chainsaw_equip")
	
	if animated_sprite:
		await animated_sprite.animation_finished
		
	is_equipping = false
	if is_climb_mode:
		climb_mode_changed.emit(true)


func _process(_delta: float) -> void:
	var transition_active = false
	if Engine.has_singleton("SceneTransition"):
		var transition = Engine.get_singleton("SceneTransition")
		if transition and "is_transitioning" in transition:
			transition_active = transition.is_transitioning

	if get_tree().paused or is_dead or transition_active:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func handle_chainsaw_idle_sound() -> void:
	if not chainsaw_idle_sound or not chainsaw_audio_player:
		return

	if is_climb_mode and not is_equipping and not is_dead:
		if not chainsaw_audio_player.playing:
			chainsaw_audio_player.stream = chainsaw_idle_sound
			chainsaw_audio_player.play()
	else:
		if chainsaw_audio_player.playing:
			chainsaw_audio_player.stop()


func set_active(active: bool) -> void: 
	can_move = active 
	if not can_move: 
		velocity.x = 0.0 
		footstep_timer = 0.0 
		is_climbing = false
		must_release_jump_to_climb = false
		is_ledge_vaulting = false
		
		if slide_audio_player and slide_audio_player.playing: 
			slide_audio_player.stop() 
		if chainsaw_audio_player and chainsaw_audio_player.playing:
			chainsaw_audio_player.stop()
		if wall_slide_particles:
			wall_slide_particles.emitting = false
		if spark_particles:
			spark_particles.emitting = false


func _physics_process(delta: float) -> void:
	if is_dead:
		if is_pit_dying:
			_process_pit_death(delta)
		return

	var can_control = can_move and not is_equipping
	var direction = Input.get_axis("move_left", "move_right") if can_control else 0.0
	var wall_normal = get_wall_normal().x if is_on_wall() else 0.0
	var jump_held = Input.is_action_pressed("jump") if can_control else false
	var on_floor = is_on_floor()
	var on_wall = is_on_wall()
	
	if not jump_held:
		must_release_jump_to_climb = false
	
	if wall_normal != 0.0:
		slide_wall_normal = wall_normal

	var is_pressing_into_wall = (direction < 0 and wall_normal > 0) or (direction > 0 and wall_normal < 0) 
	var is_pressing_away = (direction < 0 and slide_wall_normal < 0) or (direction > 0 and slide_wall_normal > 0)

	if wall_jump_lock_timer > 0.0:
		wall_jump_lock_timer -= delta

	if is_wall_sliding or on_wall:
		wall_coyote_timer = wall_coyote_time
	else:
		wall_coyote_timer -= delta

	# --- CLIMB MECHANIC LOGIC ---
	if is_climb_mode and can_control:
		var wall_info = get_nearby_wall_info()

		if not wall_info.is_empty():
			slide_wall_normal = wall_info["normal"]

			if jump_held and not must_release_jump_to_climb:
				if not is_climbing and velocity.y > 0:
					velocity.y = 0.0
					
				is_climbing = true
				velocity.y = move_toward(velocity.y, -climb_speed, climb_acceleration * delta)
				var target_x = wall_info["hit_x"] + (wall_info["normal"] * climb_wall_offset)
				velocity.x = (target_x - global_position.x) * 15.0
			else:
				is_climbing = false
		else:
			if is_climbing and jump_held:
				velocity.y = climb_vault_velocity_y
				velocity.x = -slide_wall_normal * climb_vault_velocity_x
			is_climbing = false
	else:
		is_climbing = false

	# 1. Gravity & Coyote Time Management
	if on_floor:
		coyote_timer = coyote_time
		air_time = 0.0
		last_wall_normal = 0.0
	else:
		coyote_timer -= delta
		air_time += delta
		if not is_climbing:
			velocity.y += gravity * delta 

	if can_control and not is_climb_mode and Input.is_action_just_pressed("jump"): 
		jump_buffer_timer = jump_buffer_time 
	else: 
		jump_buffer_timer -= delta 

	# 2. Wall Slide
	var can_wall_slide = not is_climb_mode and not is_climbing and not on_floor and velocity.y > 0 and (on_wall or wall_coyote_timer > 0.0) and check_is_full_wall(slide_wall_normal)

	if can_wall_slide:
		if is_pressing_away:
			is_wall_sliding = false
		else:
			is_wall_sliding = true
			velocity.y = min(velocity.y, wall_slide_speed)
	else:
		if is_climb_mode:
			is_wall_sliding = false
		elif not (is_pressing_into_wall and not on_floor and velocity.y > 0):
			is_wall_sliding = false

	handle_wall_slide_sound()
	handle_chainsaw_idle_sound()

	if wall_slide_particles:
		if is_wall_sliding and not is_climb_mode:
			wall_slide_particles.emitting = true
			wall_slide_particles.position.x = -6.0 if slide_wall_normal > 0 else 6.0
			wall_slide_particles.scale.x = 1.0 if slide_wall_normal > 0 else -1.0
			
			var wall_ray_dir = Vector2(-slide_wall_normal * 12.0, 0)
			var wall_color = get_tile_color_from_ray(global_position, global_position + wall_ray_dir)
			if wall_color is Color:
				wall_slide_particles.modulate = wall_color
		else:
			wall_slide_particles.emitting = false

	# 3. Jump & Wall Jump
	if not is_climb_mode:
		if jump_buffer_timer > 0.0 and (on_floor or coyote_timer > 0.0):
			velocity.y = jump_velocity
			coyote_timer = 0.0
			jump_buffer_timer = 0.0
			play_sfx(jump_sound, true)
			
		elif Input.is_action_just_pressed("jump") and wall_coyote_timer > 0.0 and velocity.y >= -25.0:
			var jump_wall = wall_normal if wall_normal != 0.0 else slide_wall_normal
			if jump_wall == 0.0:
				jump_wall = last_wall_normal

			if jump_wall != 0.0:
				velocity.x = jump_wall * wall_jump_velocity_x
				velocity.y = wall_jump_velocity_y
				wall_jump_lock_timer = wall_jump_lock_time
				
				was_running_on_jump = false 
				
				last_wall_normal = jump_wall
				is_wall_sliding = false
				wall_coyote_timer = 0.0
				jump_buffer_timer = 0.0
				play_sfx(jump_sound, true)

	if can_control and not is_climb_mode and Input.is_action_just_released("jump") and velocity.y < 0:
		velocity.y *= jump_cutoff

	# 4. Horizontal Speed, Sprinting & Friction
	var shift_pressed = Input.is_action_pressed("run") if can_control else false 
	var is_running = false 

	if not is_climb_mode:
		if on_floor: 
			was_running_on_jump = shift_pressed 
			is_running = shift_pressed 
		elif is_wall_sliding or on_wall:
			is_running = false
		else: 
			is_running = shift_pressed and was_running_on_jump 

	var current_speed = sprint_speed if is_running else speed 

	if on_floor: 
		var tile_friction = get_ground_friction()
		var accel = default_ground_accel * tile_friction
		var decel = default_ground_decel * tile_friction

		if direction != 0: 
			velocity.x = move_toward(velocity.x, direction * current_speed, accel * delta) 
		else: 
			velocity.x = move_toward(velocity.x, 0.0, decel * delta) 
	elif is_wall_sliding or is_climbing:
		pass 
	else: 
		if wall_jump_lock_timer <= 0.0:
			if direction: 
				velocity.x = move_toward(velocity.x, direction * current_speed, air_acceleration * delta) 
			else: 
				velocity.x = move_toward(velocity.x, 0, air_deceleration * delta) 

	# 5. Ledge Vault Assist
	if not is_climb_mode and not on_floor and direction != 0 and not is_ledge_vaulting:
		if velocity.y > -50.0:
			if check_for_ledge(direction):
				velocity.y = ledge_vault_boost_y
				velocity.x = direction * ledge_vault_boost_x
				is_ledge_vaulting = true
				
				var vault_sfx = land_sound if land_sound else jump_sound
				play_sfx(vault_sfx, true)
				
				if animated_sprite and animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("ledge climb"):
					animated_sprite.play("ledge climb")
				if anim_player and anim_player.has_animation("ledge climb"):
					anim_player.play("ledge climb")

	move_and_slide() 
	check_saw_collision() 
	_check_squish()

	if is_dead:
		return

	# --- LANDING DETECTION (AFTER MOVE_AND_SLIDE) ---
	var current_on_floor = is_on_floor()
	if not was_on_floor and current_on_floor:
		if just_spawned:
			just_spawned = false
		elif air_time > 0.15:
			if landing_particles:
				var floor_color = get_tile_color_from_ray(global_position, global_position + Vector2(0, 16.0))
				if floor_color is Color:
					landing_particles.modulate = floor_color
				landing_particles.restart()
				
			var sfx_to_play = land_sound if land_sound else jump_sound
			play_sfx(sfx_to_play, true)

	was_on_floor = current_on_floor

	if is_climbing and is_on_ceiling():
		is_climbing = false
		must_release_jump_to_climb = true
		velocity.y = 0.0

	# 6. Footstep Sound Logic 
	if on_floor and direction != 0 and abs(get_real_velocity().x) > 5.0: 
		footstep_timer -= delta 
		if footstep_timer <= 0.0: 
			play_sfx(walk_sound, true) 
			footstep_timer = step_interval_run if is_running else step_interval_walk 
	else: 
		footstep_timer = 0.0 

	# 7. Facing Direction
	if is_climbing or is_wall_sliding:
		facing_dir = -1.0 if slide_wall_normal > 0 else 1.0
	elif direction != 0:
		facing_dir = -1.0 if direction < 0 else 1.0

	if animated_sprite:
		animated_sprite.flip_h = (facing_dir < 0)

	if chainsaw_pivot:
		chainsaw_pivot.scale.x = facing_dir

	# 8. Animations, Chainsaw & Dynamic Spark Color
	if is_ledge_vaulting:
		var anim_done = false
		if not animated_sprite or animated_sprite.animation != "ledge climb" or not animated_sprite.is_playing():
			anim_done = true
		if on_floor or is_wall_sliding or anim_done:
			is_ledge_vaulting = false

	if chainsaw_pivot:
		chainsaw_pivot.visible = is_climb_mode and not is_equipping

	if spark_particles:
		spark_particles.emitting = is_climbing
		if is_climbing or is_wall_sliding:
			update_spark_color_from_wall()

	if is_equipping or is_ledge_vaulting:
		pass 
	elif is_climb_mode:
		if chainsaw and chainsaw.has_method("play"):
			if "sprite_frames" in chainsaw and chainsaw.sprite_frames and chainsaw.sprite_frames.has_animation("working_chainsaw_loop"):
				if not chainsaw.call("is_playing") or chainsaw.get("animation") != "working_chainsaw_loop":
					chainsaw.call("play", "working_chainsaw_loop")
					
		if is_climbing:
			if anim_player and anim_player.has_animation("chainsaw_slide"):
				anim_player.play("chainsaw_slide")
			if animated_sprite:
				animated_sprite.play("chainsaw_slide") 
		elif on_floor: 
			if direction != 0: 
				if anim_player and anim_player.has_animation("chainsaw_walk"):
					anim_player.play("chainsaw_walk")
				if animated_sprite:
					animated_sprite.play("chainsaw_walk") 
			else: 
				if anim_player and anim_player.has_animation("chainsaw_idle"):
					anim_player.play("chainsaw_idle")
				if animated_sprite:
					animated_sprite.play("chainsaw_idle") 
		else: 
			if anim_player and anim_player.has_animation("chainsaw_idle"):
				anim_player.play("chainsaw_idle")
			if animated_sprite:
				animated_sprite.play("chainsaw_idle") 
	else:
		if anim_player and anim_player.is_playing():
			anim_player.stop()
			
		if chainsaw and chainsaw.has_method("stop"):
			chainsaw.call("stop")
			
		if animated_sprite:
			if is_wall_sliding: 
				animated_sprite.play("wall slide") 
			elif on_floor: 
				if direction != 0 and abs(get_real_velocity().x) > 5.0: 
					if is_running: 
						animated_sprite.play("run") 
					else: 
						animated_sprite.play("walk") 
				else: 
					animated_sprite.play("idle") 
			else: 
				if velocity.y < 0: 
					animated_sprite.play("jump") 
				else: 
					animated_sprite.play("fall")


# --- HELPER: SAMPLE TILE FRICTION ---
func get_ground_friction() -> float:
	var space_state = get_world_2d().direct_space_state
	if not space_state:
		return 1.0

	var origin = global_position
	var target = global_position + Vector2(0, 16.0)
	var query = PhysicsRayQueryParameters2D.create(origin, target)
	query.exclude = [get_rid()]
	query.collision_mask = collision_mask

	var hit = space_state.intersect_ray(query)
	if hit.is_empty():
		return 1.0

	var collider = hit.get("collider")
	if not is_instance_valid(collider):
		return 1.0

	var val = _extract_custom_data_from_collider(collider, hit, "friction", 1.0)
	if val is float or val is int:
		return float(val)
	return 1.0


func get_tile_color_from_ray(origin: Vector2, target: Vector2) -> Variant:
	var space_state = get_world_2d().direct_space_state
	if not space_state:
		return null

	var query = PhysicsRayQueryParameters2D.create(origin, target)
	query.exclude = [get_rid()]
	query.collision_mask = collision_mask

	var hit = space_state.intersect_ray(query)
	if hit.is_empty():
		return null

	var collider = hit.get("collider")
	if not is_instance_valid(collider):
		return null

	return _extract_custom_data_from_collider(collider, hit, "particle_color", null)


func _extract_custom_data_from_collider(collider: Object, hit: Dictionary, key: String, default_val: Variant) -> Variant:
	if collider is TileMap:
		var rid = hit.get("rid", RID())
		var tile_coords = collider.get_coords_for_body_rid(rid)
		if tile_coords != Vector2i(-1, -1):
			for layer in range(collider.get_layers_count() - 1, -1, -1):
				var data = collider.get_cell_tile_data(layer, tile_coords)
				if data:
					var val = data.get_custom_data(key)
					if val != null:
						return val
	elif collider.has_method("local_to_map") and collider.has_method("get_cell_tile_data"):
		var hit_pos = hit.get("position", Vector2.ZERO)
		var tile_coords = collider.call("local_to_map", collider.call("to_local", hit_pos))
		var data = collider.call("get_cell_tile_data", tile_coords)
		if data:
			var val = data.get_custom_data(key)
			if val != null:
				return val

	return default_val


func update_spark_color_from_wall() -> void:
	if not spark_particles or slide_wall_normal == 0.0:
		return

	var ray_dir = Vector2(-slide_wall_normal * (climb_detect_distance + 8.0), 0)
	var wall_color = get_tile_color_from_ray(global_position, global_position + ray_dir)
	if wall_color is Color:
		spark_particles.modulate = wall_color


func is_ray_hit_hazard(hit: Dictionary) -> bool:
	if hit.is_empty():
		return false
	var collider = hit.get("collider")
	if not is_instance_valid(collider):
		return false
		
	var hazard_val = _extract_custom_data_from_collider(collider, hit, "is_hazard", false)
	return hazard_val == true


func get_nearby_wall_info() -> Dictionary:
	var space_state = get_world_2d().direct_space_state
	if not space_state:
		return {}

	var check_offsets = [Vector2(0, -10), Vector2(0, 0), Vector2(0, 8)]
	for offset in check_offsets:
		for dir in [-1.0, 1.0]:
			var origin = global_position + offset
			var ray_target = origin + Vector2(dir * climb_detect_distance, 0)
			var query = PhysicsRayQueryParameters2D.create(origin, ray_target)
			query.exclude = [get_rid()]
			query.collision_mask = collision_mask
			var hit = space_state.intersect_ray(query)
			if not hit.is_empty():
				if is_ray_hit_hazard(hit):
					continue
				if abs(hit.normal.x) > 0.7: 
					return {
						"normal": hit.normal.x,
						"hit_x": hit.position.x
					}
	return {}


func check_is_full_wall(wall_normal_x: float) -> bool:
	if wall_normal_x == 0.0:
		return false

	var space_state = get_world_2d().direct_space_state
	if not space_state:
		return true

	var ray_dir = Vector2(-wall_normal_x * wall_ray_distance, 0)

	var query_top = PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0, wall_ray_top_offset),
		global_position + Vector2(0, wall_ray_top_offset) + ray_dir
	)
	query_top.exclude = [get_rid()]
	query_top.collision_mask = collision_mask
	var hit_top = space_state.intersect_ray(query_top)

	var query_bottom = PhysicsRayQueryParameters2D.create(
		global_position + Vector2(0, wall_ray_bottom_offset),
		global_position + Vector2(0, wall_ray_bottom_offset) + ray_dir
	)
	query_bottom.exclude = [get_rid()]
	query_bottom.collision_mask = collision_mask
	var hit_bottom = space_state.intersect_ray(query_bottom)

	if is_ray_hit_hazard(hit_top) or is_ray_hit_hazard(hit_bottom):
		return false

	return not hit_top.is_empty() and not hit_bottom.is_empty()


func check_for_ledge(dir: float) -> bool:
	if dir == 0.0:
		return false

	var space_state = get_world_2d().direct_space_state
	if not space_state:
		return false

	# 1. Check if there is a wall in front to grab/vault
	var ray_dir = Vector2(dir * ledge_forward_distance, 0)
	var bottom_origin = global_position + Vector2(0, ledge_ray_bottom_offset)
	var query_bottom = PhysicsRayQueryParameters2D.create(bottom_origin, bottom_origin + ray_dir)
	query_bottom.exclude = [get_rid()]
	query_bottom.collision_mask = collision_mask
	var hit_bottom = space_state.intersect_ray(query_bottom)

	if hit_bottom.is_empty() or is_ray_hit_hazard(hit_bottom):
		return false

	# 2. Check head level: must be clear
	var top_origin = global_position + Vector2(0, ledge_ray_top_offset)
	var query_top = PhysicsRayQueryParameters2D.create(top_origin, top_origin + ray_dir)
	query_top.exclude = [get_rid()]
	query_top.collision_mask = collision_mask
	var hit_top = space_state.intersect_ray(query_top)

	if not hit_top.is_empty():
		return false

	# 3. Check ledge surface for hazards across multiple points
	var ledge_top_pos = hit_bottom.position + Vector2(0, -1.0)
	for x_offset in [-8.0, 0.0, 8.0, dir * 14.0]:
		var check_origin = ledge_top_pos + Vector2(x_offset, -2.0)
		var check_target = check_origin + Vector2(0, 16.0)
		var query_surface = PhysicsRayQueryParameters2D.create(check_origin, check_target)
		query_surface.exclude = [get_rid()]
		query_surface.collision_mask = collision_mask
		var hit_surface = space_state.intersect_ray(query_surface)
		
		if not hit_surface.is_empty() and is_ray_hit_hazard(hit_surface):
			return false

	return true


func play_sfx(sound: AudioStream, apply_pitch: bool = false) -> void: 
	if not audio_player or not sound: 
		return 

	audio_player.stream = sound 
	if apply_pitch:
		audio_player.pitch_scale = randf_range(0.94, 1.06) 
	else:
		audio_player.pitch_scale = 1.0
	audio_player.play() 


func handle_wall_slide_sound() -> void: 
	if wall_slide_sound:
		if (is_wall_sliding or is_climbing) and not slide_audio_player.playing: 
			slide_audio_player.stream = wall_slide_sound 
			slide_audio_player.play() 
		elif not (is_wall_sliding or is_climbing) and slide_audio_player.playing: 
			slide_audio_player.stop() 


func check_saw_collision() -> void: 
	for i in range(get_slide_collision_count()): 
		var collision = get_slide_collision(i) 
		var collider = collision.get_collider() 

		if collider is TileMap: 
			var rid = collision.get_collider_rid() 
			var tile_coords = collider.get_coords_for_body_rid(rid) 

			for layer in range(collider.get_layers_count()): 
				var tile_data = collider.get_cell_tile_data(layer, tile_coords) 
				if tile_data and tile_data.get_custom_data("is_hazard") == true: 
					die() 
					return 


func _check_squish() -> void:
	if is_dead:
		return

	if _is_sandwiched_axis(Vector2.UP, Vector2.DOWN):
		die()
		return

	if _is_sandwiched_axis(Vector2.LEFT, Vector2.RIGHT):
		die()
		return


func _is_sandwiched_axis(dir_a: Vector2, dir_b: Vector2) -> bool:
	var col_a = KinematicCollision2D.new()
	var hit_a = test_move(global_transform, dir_a * 2.0, col_a)

	var col_b = KinematicCollision2D.new()
	var hit_b = test_move(global_transform, dir_b * 2.0, col_b)

	if hit_a and hit_b:
		var body_a = col_a.get_collider()
		var body_b = col_b.get_collider()

		if body_a != body_b:
			if body_a is AnimatableBody2D or body_b is AnimatableBody2D or body_a is CharacterBody2D or body_b is CharacterBody2D:
				return true

	return false


func pit_die() -> void:
	if is_dead:
		return
	
	is_dead = true
	is_pit_dying = true
	pit_dying_timer = 0.0
	is_equipping = false
	is_ledge_vaulting = false
	can_move = false
	
	if landing_particles: landing_particles.emitting = false
	if wall_slide_particles: wall_slide_particles.emitting = false
	if spark_particles: spark_particles.emitting = false
	if slide_audio_player and slide_audio_player.playing: slide_audio_player.stop()
	if chainsaw_audio_player and chainsaw_audio_player.playing: chainsaw_audio_player.stop()
	
	play_sfx(death_sound, false)
	
	var camera = get_node_or_null("Camera2D")
	if camera:
		var cam_global_pos = camera.global_position
		remove_child(camera)
		get_tree().current_scene.add_child(camera)
		camera.global_position = cam_global_pos
	
	var col_shape = get_node_or_null("CollisionShape2D")
	if col_shape:
		col_shape.set_deferred("disabled", true)
	
	velocity.x = 0.0
	velocity.y = max(velocity.y, 250.0)


func _process_pit_death(delta: float) -> void:
	velocity.y += gravity * delta * 1.5
	move_and_slide()
	pit_dying_timer += delta
	if pit_dying_timer >= 1.2:
		is_pit_dying = false
		get_tree().reload_current_scene()


func die() -> void: 
	if is_dead: 
		return 
	
	is_dead = true 
	is_equipping = false
	is_ledge_vaulting = false
	velocity = Vector2.ZERO 
	
	if landing_particles: landing_particles.emitting = false
	if wall_slide_particles: wall_slide_particles.emitting = false
	if spark_particles: spark_particles.emitting = false
	if chainsaw_pivot: chainsaw_pivot.visible = false
	
	if slide_audio_player and slide_audio_player.playing: slide_audio_player.stop()
	if chainsaw_audio_player and chainsaw_audio_player.playing: chainsaw_audio_player.stop()
	if audio_player: audio_player.stop() 
	
	play_sfx(death_sound, false) 
	
	var col_shape = get_node_or_null("CollisionShape2D") 
	if col_shape: 
		col_shape.set_deferred("disabled", true) 
	
	if animated_sprite:
		animated_sprite.play("death") 
	
	if animated_sprite and animated_sprite.sprite_frames and animated_sprite.sprite_frames.has_animation("death"): 
		if not animated_sprite.sprite_frames.get_animation_loop("death"): 
			await animated_sprite.animation_finished 
		else: 
			await get_tree().create_timer(0.8).timeout 
	else: 
		await get_tree().create_timer(0.8).timeout 
	
	get_tree().reload_current_scene()
