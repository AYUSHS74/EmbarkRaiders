extends CharacterBody2D

# --- States ---
enum State { IDLE, CHASING, PRIMED }
var current_state = State.IDLE

# --- Health System ---
@export_group("Health")
@export var max_health: int = 100
@export var health_regen_delay: float = 8.0 # Time in seconds before health is fully restored
signal healthChanged
var current_health: int = max_health
var _time_since_last_hit: float = 0.0

# --- Loot on Death ---
@export_group("Loot on Death")
@export var loot_scene: PackedScene
@export_range(0.0, 1.0) var loot_drop_chance: float = 1.0 # 1.0 = always, 0.5 = 50% chance

# --- Explosion Properties ---
@export_group("Explosion")
@export var explosion_damage: int = 50
@export var explosion_strength: float = 600.0
@export var explosion_sound: AudioStream # The sound to play on explosion
@export var explosion_sound_volume_db: float = 0.0

# --- Alert Sound ---
@export_group("Alert Sound")
# This sound plays once when the roller spots the player.
@export var alert_sound: AudioStream
@export var alert_sound_volume_db: float = 0.0

# --- Movement & Physics ---
@export_group("Movement")
@export var acceleration: float = 600.0
@export var patrol_speed: float = 35.0
@export var chase_speed: float = 75.0
@export var upward_gravity: float = 980.0 # For any upward movement
@export var fall_gravity: float = 980.0   # A weaker gravity for a floatier fall

# --- Time Effects ---
@export_group("Time Effects")
@export var effect_duration_minutes: float = 7.0
@export var min_gravity_multiplier: float = 0.5 # At the end, gravity will be 50% of its initial value

# --- Targeting ---
@export_group("Targeting")
@export var prime_distance: float = 25.0 # How close the player must be to trigger the explosion
@export var vertical_chase_threshold: float = 45.0
@export var target: Node2D = null
@export var chase_duration: float = 5.0
var chase_timer: float = 0.0

# --- Stuck Logic ---
@export_group("Stuck Logic")
@export var stuck_time_threshold: float = 1.0
var stuck_timer: float = 0.0
var last_position: Vector2

# --- Private State Variables ---
var patrol_direction: int = 1 # 1 for right, -1 for left
var bodies_in_explosion_zone: Array[Node2D] = []
var _is_dying: bool = false

# --- Time Effect Private Variables ---
var _time_elapsed: float = 0.0
var _initial_upward_gravity: float
var _initial_fall_gravity: float

# --- Node References ---
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var explosion_sprite: AnimatedSprite2D = $Explosion
@onready var explosion_zone: Area2D = $ExplosionZone
@onready var explosion_timer: Timer = $ExplosionTimer
@onready var prime_ray: RayCast2D = $PrimeRay
@onready var floor_detector: RayCast2D = $FloorDetector
@onready var wall_detector: RayCast2D = $WallDetector
@onready var vision_cone: Node2D = $VisionCone
@onready var ray_up_front: RayCast2D = $VisionCone/RayUpFront
@onready var ray_down_front: RayCast2D = $VisionCone/RayDownFront
@onready var ray_forward: RayCast2D = $VisionCone/RayForward
@onready var ray_up_back: RayCast2D = $VisionCone/RayUpBack
@onready var ray_down_back: RayCast2D = $VisionCone/RayDownBack
@onready var ray_backward: RayCast2D = $VisionCone/RayBackward
@onready var collision_shape: CollisionShape2D = $CollisionShape2D
# --- NEW: Reference to the PointLight2D node ---
# IMPORTANT: You must add a PointLight2D node named "PointLight2D" to this scene.
@onready var point_light_2d: PointLight2D = $PointLight2D


# --- Engine Functions ---
func _ready() -> void:
	target = get_tree().get_first_node_in_group("player")
	if not target:
		print("ERROR: Roller enemy could not find a node in the 'player' group.")

	explosion_zone.monitoring = false
	animated_sprite.play("idle")
	explosion_sprite.visible = false
	last_position = global_position
	current_health = max_health

	_initial_upward_gravity = upward_gravity
	_initial_fall_gravity = fall_gravity

	explosion_timer.one_shot = true
	
	# --- NEW: Set initial light color ---
	update_light_color()


func _physics_process(delta: float) -> void:
	if _is_dying:
		return

	handle_health_regeneration(delta)
	update_physics_over_time(delta)

	if not is_on_floor():
		if velocity.y >= 0:
			velocity.y += fall_gravity * delta
		else:
			velocity.y += upward_gravity * delta
		
	if not target:
		return
	
	var player_is_visible = can_see_player()
	
	match current_state:
		State.IDLE:
			idle_state(player_is_visible)
		State.CHASING:
			chase_state(delta, player_is_visible)
		State.PRIMED:
			pass
			
	handle_movement(delta)
	check_if_stuck(delta)
	update_visuals()

# --- State Logic Functions ---
func idle_state(player_is_visible: bool):
	floor_detector.enabled = true
	wall_detector.enabled = true
	if player_is_visible:
		change_state(State.CHASING)
		chase_timer = chase_duration

func chase_state(delta, player_is_visible: bool):
	floor_detector.enabled = false
	wall_detector.enabled = false

	if is_player_in_prime_range():
		prime_for_explosion()
		return

	if player_is_visible:
		chase_timer = chase_duration
		var distance_vec = target.global_position - global_position
		var x_distance = abs(distance_vec.x)
		var y_distance = abs(distance_vec.y)
		
		if y_distance > vertical_chase_threshold and x_distance > 10:
			change_state(State.IDLE)
			return
	else:
		chase_timer -= delta

	if chase_timer <= 0:
		change_state(State.IDLE)
		return

# --- Helper Functions ---

func change_state(new_state: State):
	if new_state == current_state:
		return # No change needed.

	var old_state = current_state
	current_state = new_state
	
	if new_state == State.CHASING and old_state == State.IDLE:
		play_alert_sound()
	
	# --- NEW: Update the light color whenever the state changes ---
	update_light_color()

func play_alert_sound():
	if alert_sound:
		var sound_player = AudioStreamPlayer2D.new()
		sound_player.stream = alert_sound
		sound_player.volume_db = alert_sound_volume_db
		get_tree().current_scene.add_child(sound_player)
		sound_player.global_position = global_position
		sound_player.play()
		sound_player.finished.connect(sound_player.queue_free)

func update_physics_over_time(delta: float):
	_time_elapsed += delta
	var effect_duration_seconds = effect_duration_minutes * 60.0
	var progress = clamp(_time_elapsed / effect_duration_seconds, 0.0, 1.0)
	upward_gravity = lerp(_initial_upward_gravity, _initial_upward_gravity * min_gravity_multiplier, progress)
	fall_gravity = lerp(_initial_fall_gravity, _initial_fall_gravity * min_gravity_multiplier, progress)

func handle_movement(delta):
	var move_input = 0
	var target_speed = 0.0

	match current_state:
		State.IDLE:
			target_speed = patrol_speed
			if is_on_floor() and (not floor_detector.is_colliding() or wall_detector.is_colliding()):
				patrol_direction *= -1
				velocity.x *= -0.5
			move_input = patrol_direction
			
		State.CHASING:
			target_speed = chase_speed
			move_input = sign(target.global_position.x - global_position.x)
				
		State.PRIMED:
			target_speed = chase_speed
			move_input = sign(target.global_position.x - global_position.x)

	if move_input != 0:
		velocity.x = move_toward(velocity.x, target_speed * move_input, acceleration * delta)
	else:
		velocity.x = move_toward(velocity.x, 0, acceleration * delta)
		
	move_and_slide()

func check_if_stuck(delta: float):
	if velocity.is_zero_approx():
		stuck_timer = 0.0
		return
	if global_position.distance_to(last_position) < 0.1:
		stuck_timer += delta
	else:
		stuck_timer = 0.0
	if stuck_timer >= stuck_time_threshold:
		get_unstuck()
		stuck_timer = 0.0
	last_position = global_position

func get_unstuck():
	match current_state:
		State.IDLE:
			patrol_direction *= -1
		State.CHASING:
			change_state(State.IDLE)

func update_visuals():
	if abs(velocity.x) > 1:
		animated_sprite.flip_h = velocity.x < 0
		patrol_direction = 1 if velocity.x > 0 else -1
	
	if is_instance_valid(target):
		prime_ray.target_position = (target.global_position - global_position).normalized() * 10
	else:
		prime_ray.target_position = Vector2(10, 0) if patrol_direction == 1 else Vector2(-10, 0)

	var new_animation = ""
	match current_state:
		State.IDLE:
			new_animation = "idle"
		State.CHASING, State.PRIMED:
			new_animation = "chase"
	
	if new_animation and animated_sprite.animation != new_animation:
		animated_sprite.play(new_animation)

	if not animated_sprite.flip_h:
		floor_detector.position.x = 12
		wall_detector.target_position.x = 20
	else:
		floor_detector.position.x = -12
		wall_detector.target_position.x = -20
		
func can_see_player() -> bool:
	return (ray_up_front.is_colliding() and ray_up_front.get_collider() == target) or \
		   (ray_down_front.is_colliding() and ray_down_front.get_collider() == target) or \
		   (ray_forward.is_colliding() and ray_forward.get_collider() == target) or \
		   (ray_backward.is_colliding() and ray_backward.get_collider() == target) or \
		   (ray_up_back.is_colliding() and ray_up_back.get_collider() == target) or \
		   (ray_down_back.is_colliding() and ray_down_back.get_collider() == target)

func is_player_in_prime_range() -> bool:
	if not is_instance_valid(target):
		return false
	
	var distance_vec = target.global_position - global_position
	var x_distance = abs(distance_vec.x)
	var y_distance = abs(distance_vec.y)

	if global_position.distance_to(target.global_position) <= prime_distance:
		return true

	if x_distance < 10 and y_distance <= vertical_chase_threshold:
		return true

	return false

func prime_for_explosion():
	if current_state == State.PRIMED:
		return
	change_state(State.PRIMED)
	explosion_zone.monitoring = true
	explosion_timer.start()

# --- NEW: Function to control the light color based on state ---
func update_light_color():
	if not is_instance_valid(point_light_2d):
		return # Do nothing if the light doesn't exist.

	match current_state:
		State.IDLE:
			point_light_2d.color = Color.YELLOW
		State.CHASING, State.PRIMED:
			point_light_2d.color = Color.RED

func explode():

	if explosion_sound:
		var sound_player = AudioStreamPlayer2D.new()
		sound_player.stream = explosion_sound
		sound_player.volume_db = explosion_sound_volume_db
		get_tree().current_scene.add_child(sound_player)
		sound_player.global_position = global_position
		sound_player.play()
		sound_player.finished.connect(sound_player.queue_free)
	
	animated_sprite.visible = false
	explosion_sprite.visible = true
	explosion_sprite.play("explosion")
	
	var space_state = get_world_2d().direct_space_state
	var query_shape = (explosion_zone.get_node("CollisionShape2D") as CollisionShape2D).shape.duplicate()
	var query_params = PhysicsShapeQueryParameters2D.new()
	query_params.shape = query_shape
	query_params.transform = explosion_zone.global_transform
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
		var radius = (query_shape as CircleShape2D).radius if query_shape is CircleShape2D else prime_distance
		var falloff = 1.0 - clamp(distance / radius, 0.0, 1.0)
		var force_magnitude = explosion_strength * falloff
		var impulse_vector = direction * force_magnitude

		if body.has_method("apply_knockback"):
			body.apply_knockback(impulse_vector)
		elif body is RigidBody2D:
			body.apply_central_impulse(impulse_vector)
			
	spawn_loot()
	
# --- Health Functions ---
func handle_health_regeneration(delta: float):
	if current_health < max_health:
		_time_since_last_hit += delta
		if _time_since_last_hit >= health_regen_delay:
			current_health = max_health
			_time_since_last_hit = 0.0

func take_damage_enemy(amount: int):
	if current_health <= 0 or current_state == State.PRIMED: return
	
	current_health -= amount
	healthChanged.emit()
	_time_since_last_hit = 0.0

	if current_health <= 0:
		die()

func die():
	if _is_dying:
		return
	_is_dying = true
	
	# --- NEW: Turn off the light on death ---
	if is_instance_valid(point_light_2d):
		point_light_2d.visible = false
	
	velocity = Vector2.ZERO
	collision_shape.call_deferred("set_disabled", true)
	
	explode()

func spawn_loot():
	if not loot_scene:
		return

	if randf() < loot_drop_chance:
		var loot_instance = loot_scene.instantiate()
		get_tree().current_scene.add_child(loot_instance)
		loot_instance.global_position = global_position
		
		if loot_instance is RigidBody2D:
			var random_direction = Vector2.from_angle(randf_range(0, TAU))
			random_direction.y = -abs(random_direction.y)
			loot_instance.apply_central_impulse(random_direction * randf_range(100, 200))


# --- Signal Callbacks ---
func _on_explosion_timer_timeout() -> void:
	explode()

func _on_explosion_zone_body_entered(body: Node2D) -> void:
	if not body in bodies_in_explosion_zone:
		bodies_in_explosion_zone.append(body)

func _on_explosion_zone_body_exited(body: Node2D) -> void:
	if body in bodies_in_explosion_zone:
		bodies_in_explosion_zone.erase(body)

func _on_explosion_animation_finished():
	queue_free()
