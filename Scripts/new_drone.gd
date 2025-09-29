extends CharacterBody2D

enum VisionState { SWEEPING, LOCKED_ON }
enum State { PATROL, CHASE, SEARCH }

var count = 0
var sweep_time: float = 0.0
var lock_on_timer: float = 0.0
var current_vision_state = VisionState.SWEEPING
var current_state = State.PATROL
var current_target_offset: Vector2
var chase_timer: float = 0.0
var patrol_target_position: Vector2
var last_known_player_position: Vector2
var dist_when_lost = 0
var search_timer: float = 0
var last_position: Vector2
var speed = 0.0
var is_dying: bool = false
var _active_gravity_puller: Area2D = null

const PLAYER = preload("res://Scenes/player.tscn")

# --- Health System ---
@export_group("Health")
@export var max_health: int = 100
@export var health_regen_delay: float = 8.0
signal healthChanged
var current_health: int
var _time_since_last_hit: float = 0.0

# --- MODIFIED: Shooting ---
@export_group("Shooting")
@export var bullet_scene: PackedScene
@export var fire_rate: float = 1.0
# --- NEW: Sound for firing a bullet ---
@export var shoot_sound: AudioStream
@export var shoot_sound_volume_db: float = 0.0
var _shoot_cooldown: float = 0.0

# --- Death Effect ---
@export_group("Death Effect")
@export var gravity_puller_scene: PackedScene
@export var death_effect_duration: float = 4.0
@export var explosion_radius: float = 120.0
@export var explosion_strength: float = 800.0
@export var explosion_damage: int = 40
@export var explosion_sound: AudioStream
@export var explosion_sound_volume_db: float = 0.0
@export var vortex_sound: AudioStream
@export var vortex_sound_volume_db: float = 0.0

# --- Alert Sounds ---
@export_group("Alert Sounds")
@export var alert_sound: AudioStream 
@export var alert_sound_volume_db: float = 0.0

# --- MODIFIED: Loot on Death ---
@export_group("Loot on Death")
# This is now a simple array. Drag your loot scenes (scrap, medkit) here.
@export var loot_scenes: Array[PackedScene]

# --- Stuck Behaviour ---
@export_group("Stuck Behaviour")
@export var stuck_time_threshold: float = 2.0
@export var stuck_distance_threshold: float = 1.0
var stuck_timer: float = 0.0

# --- Speeds ---
@export_group("Speeds")
@export var patrol_speed: float = 35.0
@export var chase_speed: float = 50.0
@export var search_speed: float = 70.0

# --- Behaviour ---
@export_group("Behaviour")
@export var chase_duration: float = 5.0
@export var search_duration: float = 6.0
@export var patrol_range: float = 400.0
@export var search_radius: float = 250.0
@export var drone_confidence = 0.5
@export var hearing_range: float = 300.0

# --- Vision Cone ---
@export_group("Vision Cone")
@export var target: Node2D = null
@export var sweep_speed: float = 0.8
@export var ray_turn_speed: float = 8.0

# --- Hover Offset ---
@export_group("Hover Offset")
@export var y_min = -35
@export var y_max = -55
@export var x_min = -35
@export var x_max = 35

# --- Node References ---
@onready var navigation_agent_2d: NavigationAgent2D = $NavigationAgent2D
@onready var animated_sprite_2d: AnimatedSprite2D = $AnimatedSprite2D
@onready var explosion_sprite: AnimatedSprite2D = $Explosion
@onready var vortex_sprite: AnimatedSprite2D = $Vortex
@onready var health_bar: TextureProgressBar = $HealthBar
@onready var timer: Timer = $Timer
@onready var rays: Node2D = $Rays
@onready var ray_left: RayCast2D = $Rays/RayLeft
@onready var ray_right: RayCast2D = $Rays/RayRight
@onready var ray_middle: RayCast2D = $Rays/RayMiddle
@onready var gravitation_pull: Area2D = $GravitationPull
@onready var muzzle: Marker2D = $Muzzle
@onready var death_timer: Timer = $DeathTimer
@onready var explosion_zone: Area2D = $ExplosionZone
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
@onready var point_light_2d: PointLight2D = $PointLight2D


func _ready() -> void:
	target = get_tree().get_first_node_in_group("player")
	if not target:
		print("ERROR: Drone could not find a node in the 'player' group.")
	
	explosion_sprite.visible = false
	vortex_sprite.visible = false
	
	speed = patrol_speed
	last_position = global_position
	current_health = max_health
	pick_new_hover_point()
	
	death_timer.one_shot = true
	
	update_light_color()


func generate_random_vector2(min_x: float, max_x: float, min_y: float, max_y: float) -> Vector2:
	var random_x = randf() * (max_x - min_x) + min_x
	var random_y = randf() * (max_y - min_y) + min_y
	return Vector2(random_x, random_y)

func pick_new_hover_point():
	current_target_offset = generate_random_vector2(x_min, x_max, y_min, y_max)
		
func can_see_player():
	return (ray_left.is_colliding() and ray_left.get_collider() == target) or \
		   (ray_right.is_colliding() and ray_right.get_collider() == target) or \
		   (ray_middle.is_colliding() and ray_middle.get_collider() == target)

func _physics_process(delta: float) -> void:
	if is_dying:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	
	handle_health_regeneration(delta)
	
	if _shoot_cooldown > 0:
		_shoot_cooldown -= delta
	
	if not target:
		velocity = Vector2.ZERO
		move_and_slide()
		return
	
	var player_is_visible = can_see_player()
	
	match current_state:
		State.PATROL:
			patrol_state(delta, player_is_visible)
		State.CHASE:
			chase_state(delta, player_is_visible)
		State.SEARCH:
			search_state(delta, player_is_visible)
			
	check_if_stuck(delta)
	handle_movement(delta)
	handle_vision_cone(delta, player_is_visible)
	update_visuals()

func patrol_state(_delta, player_is_visible: bool):
	speed = patrol_speed
	if player_is_visible:
		change_state(State.CHASE)
		return

	if navigation_agent_2d.is_navigation_finished() or patrol_target_position == Vector2.ZERO:
		var random_direction = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()
		patrol_target_position = global_position + random_direction * patrol_range
		navigation_agent_2d.set_target_position(patrol_target_position)
		
func chase_state(delta, player_is_visible):
	speed = chase_speed
	if player_is_visible:
		last_known_player_position = target.global_position
		chase_timer = chase_duration
	else:
		chase_timer -= delta
		
	if chase_timer <= 0:
		change_state(State.SEARCH)
		search_timer = search_duration
		navigation_agent_2d.set_target_position(last_known_player_position)
		return
	
	if _shoot_cooldown <= 0:
		shoot()
		_shoot_cooldown = 1.0 / fire_rate
	
	navigation_agent_2d.set_target_position(target.global_position + current_target_offset)

func search_state(_delta, player_is_visible: bool):
	speed = search_speed
	if player_is_visible:
		change_state(State.CHASE)
		return
	else:
		search_timer -= _delta
		
	if search_timer <= 0:
		change_state(State.PATROL)
		return
	
	if navigation_agent_2d.is_navigation_finished():
		var random_direction = Vector2.from_angle(randf_range(0, TAU))
		dist_when_lost = global_position.distance_to(target.global_position)
		var dynamic_search_radius = search_radius + (dist_when_lost * drone_confidence)
		var search_point = target.global_position + random_direction * dynamic_search_radius
		navigation_agent_2d.set_target_position(search_point)

func change_state(new_state: State):
	if new_state == current_state:
		return

	var old_state = current_state
	current_state = new_state
	
	if (new_state == State.CHASE or new_state == State.SEARCH) and old_state == State.PATROL:
		play_alert_sound()
	
	update_light_color()


func play_alert_sound():
	if not alert_sound:
		return
		
	var sound_player = AudioStreamPlayer2D.new()
	sound_player.stream = alert_sound
	sound_player.volume_db = alert_sound_volume_db
	get_tree().current_scene.add_child(sound_player)
	sound_player.global_position = global_position
	sound_player.play()
	sound_player.finished.connect(sound_player.queue_free)

func handle_movement(_delta):
	if navigation_agent_2d.is_navigation_finished():
		if current_state != State.CHASE:
			velocity = Vector2.ZERO
	else:
		var current_agent_position = global_position
		var next_path_position = navigation_agent_2d.get_next_path_position()
		var new_velocity = current_agent_position.direction_to(next_path_position) * speed
	
		if navigation_agent_2d.avoidance_enabled:
			navigation_agent_2d.set_velocity(new_velocity)
		else:
			_on_navigation_agent_2d_velocity_computed(new_velocity)
	
	move_and_slide()
	
func handle_vision_cone(delta, player_is_visible):
	if player_is_visible:
		current_vision_state = VisionState.LOCKED_ON
		lock_on_timer = chase_duration
	
	if current_state == State.SEARCH:
		var search_point = navigation_agent_2d.get_target_position()
		var target_angle = (search_point - global_position).angle()
		var corrected_target_angle = target_angle + deg_to_rad(-90)
		rays.rotation = lerp_angle(rays.rotation, corrected_target_angle, ray_turn_speed * delta)
		return

	match current_vision_state:
		VisionState.SWEEPING:
			sweep_time += delta
			var sin_wave = sin(sweep_time * sweep_speed)
			var sweep_angle_deg = -10 + sin_wave * 70.0
			rays.rotation = deg_to_rad(sweep_angle_deg)
			
		VisionState.LOCKED_ON:
			if target:
				var target_angle = (target.global_position - global_position).angle()
				var corrected_target_angle = target_angle + deg_to_rad(-90)
				rays.rotation = lerp_angle(rays.rotation, corrected_target_angle, ray_turn_speed * delta)
			
			lock_on_timer -= delta
			if lock_on_timer <= 0:
				current_vision_state = VisionState.SWEEPING

func shoot():
	if not bullet_scene: return
	if not is_instance_valid(target): return
	
	if shoot_sound:
		var sound_player = AudioStreamPlayer2D.new()
		sound_player.stream = shoot_sound
		sound_player.volume_db = shoot_sound_volume_db
		get_tree().current_scene.add_child(sound_player)
		sound_player.global_position = global_position
		sound_player.play()
		sound_player.finished.connect(sound_player.queue_free)
		
	var bullet_instance = bullet_scene.instantiate()
	get_tree().root.add_child(bullet_instance)
	bullet_instance.global_position = muzzle.global_position
	bullet_instance.look_at(target.global_position)

func check_if_stuck(delta):
	if navigation_agent_2d.is_navigation_finished():
		stuck_timer = 0.0
		last_position = global_position
		return

	if global_position.distance_to(last_position) < stuck_distance_threshold * delta:
		stuck_timer += delta
	else:
		stuck_timer = 0.0

	if stuck_timer >= stuck_time_threshold:
		get_unstuck()
		stuck_timer = 0.0

	last_position = global_position

func get_unstuck():
	match current_state:
		State.PATROL:
			var random_direction = Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized()
			patrol_target_position = global_position + random_direction * (patrol_range * 0.5)
			navigation_agent_2d.set_target_position(patrol_target_position)
		
		State.SEARCH:
			var random_direction = Vector2.from_angle(randf_range(0, TAU))
			dist_when_lost = global_position.distance_to(target.global_position)
			var dynamic_search_radius = search_radius + (dist_when_lost * drone_confidence)
			var search_point = target.global_position + random_direction * dynamic_search_radius
			navigation_agent_2d.set_target_position(search_point)
		
		State.CHASE:
			change_state(State.SEARCH)
			search_timer = search_duration
			navigation_agent_2d.set_target_position(global_position)
	
func update_visuals():
	if velocity.x != 0:
		animated_sprite_2d.flip_h = velocity.x < 0
	
	var new_animation = ""
	match current_state:
		State.PATROL:
			new_animation = "patrol"
		State.CHASE:
			new_animation = "chase"
		State.SEARCH:
			new_animation = "search"

	if new_animation and animated_sprite_2d.animation != new_animation:
		animated_sprite_2d.play(new_animation)

func update_light_color():
	if not is_instance_valid(point_light_2d):
		return

	match current_state:
		State.PATROL, State.SEARCH:
			point_light_2d.color = Color.YELLOW
		State.CHASE:
			point_light_2d.color = Color.RED

func handle_health_regeneration(delta: float):
	if current_health < max_health:
		_time_since_last_hit += delta
		if _time_since_last_hit >= health_regen_delay:
			current_health = max_health
			_time_since_last_hit = 0.0
			
func take_damage_enemy(amount: int):
	if is_dying or current_health <= 0: return
	
	current_health -= amount
	healthChanged.emit()
	_time_since_last_hit = 0.0

	if current_health <= 0:
		die()

func die():
	if is_dying: return
	
	is_dying = true
	
	if is_instance_valid(point_light_2d):
		point_light_2d.visible = false
	
	navigation_agent_2d.set_target_position(global_position)
	velocity = Vector2.ZERO
	collision_shape.call_deferred("set_disabled", true)
	
	if is_instance_valid(health_bar):
		health_bar.queue_free()

	if vortex_sound:
		var sound_player = AudioStreamPlayer2D.new()
		sound_player.stream = vortex_sound
		sound_player.volume_db = vortex_sound_volume_db
		get_tree().current_scene.add_child(sound_player)
		sound_player.global_position = global_position
		sound_player.play()
		sound_player.finished.connect(sound_player.queue_free)

	if gravity_puller_scene:
		var puller_instance = gravity_puller_scene.instantiate()
		_active_gravity_puller = puller_instance
		get_tree().current_scene.add_child(puller_instance)
		puller_instance.global_position = global_position
		
	vortex_sprite.visible = true
	vortex_sprite.play("vortex")
	animated_sprite_2d.play("death")


func explode():
	if explosion_sound:
		var sound_player = AudioStreamPlayer2D.new()
		sound_player.stream = explosion_sound
		sound_player.volume_db = explosion_sound_volume_db
		get_tree().current_scene.add_child(sound_player)
		sound_player.global_position = global_position
		sound_player.play()
		sound_player.finished.connect(sound_player.queue_free)

	var space_state = get_world_2d().direct_space_state
	var query_shape = CircleShape2D.new()
	query_shape.radius = explosion_radius
	
	var query_params = PhysicsShapeQueryParameters2D.new()
	query_params.shape = query_shape
	query_params.transform = Transform2D(0, global_position)
	query_params.collision_mask = explosion_zone.collision_mask
	
	var results = space_state.intersect_shape(query_params)
	
	for result in results:
		var body = result.collider
		
		if body.is_in_group("player") and body.has_method("take_damage_player"):
			body.take_damage_player(explosion_damage)

		if body.is_in_group("Rigids") and body.has_method("take_damage_rigidbody"):
			body.take_damage_rigidbody(explosion_damage)
			
		if body.is_in_group("enemy") and body.has_method("take_damage_enemy"):
			body.take_damage_enemy(explosion_damage)
		
		var direction = (body.global_position - global_position).normalized()
		var distance = global_position.distance_to(body.global_position)
		var falloff = 1.0 - clamp(distance / explosion_radius, 0.0, 1.0)
		var force_magnitude = explosion_strength * falloff
		var impulse_vector = direction * force_magnitude

		if body.has_method("apply_knockback"):
			body.apply_knockback(impulse_vector)
		elif body is RigidBody2D:
			body.apply_central_impulse(impulse_vector)
	
	animated_sprite_2d.visible = false
	explosion_sprite.visible = true
	explosion_sprite.play("explosion")
	
	if is_instance_valid(_active_gravity_puller):
		_active_gravity_puller.queue_free()
		_active_gravity_puller = null
	
	spawn_loot()


# --- MODIFIED: Function to handle loot drops using a simple array ---
func spawn_loot():
	# Only proceed if the loot scenes array is not empty.
	if loot_scenes.is_empty():
		return

	# Pick a random scene from the array.
	var scene_to_spawn = loot_scenes.pick_random()
	
	if scene_to_spawn:
		var loot_instance = scene_to_spawn.instantiate()
		
		get_tree().current_scene.add_child(loot_instance)
		loot_instance.global_position = global_position
		
		# If the loot is a RigidBody2D, give it a small "pop" upwards and outwards.
		if loot_instance is RigidBody2D:
			var random_direction = Vector2.from_angle(randf_range(0, TAU))
			# Ensure the vertical component of the pop is always upwards.
			random_direction.y = -abs(random_direction.y) 
			loot_instance.apply_central_impulse(random_direction * randf_range(150, 250))


func _on_navigation_agent_2d_velocity_computed(safe_velocity: Vector2) -> void:
	velocity = safe_velocity

func _on_timer_timeout() -> void:
	pick_new_hover_point()

func heard_gunshot(shot_location: Vector2):
	if current_state != State.PATROL: return
	if global_position.distance_to(shot_location) > hearing_range: return
	
	change_state(State.SEARCH)
	search_timer = search_duration
	navigation_agent_2d.set_target_position(shot_location)

func _on_death_timer_timeout():
	explode()

func _on_animated_sprite_2d_animation_finished():
	if animated_sprite_2d.animation == "death":
		death_timer.wait_time = death_effect_duration
		death_timer.start()

func _on_vortex_animation_finished():
	if vortex_sprite.animation == "vortex":
		vortex_sprite.visible = false

func _on_explosion_animation_finished():
	queue_free()
