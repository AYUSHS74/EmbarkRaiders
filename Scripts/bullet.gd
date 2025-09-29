extends Node2D

# --- Sound Effects ---
@export_group("Impact Sounds")
# --- MODIFIED: The dictionary is now strongly typed ---
# This tells the Inspector to expect a String for the Key and an AudioStream for the Value,
# which gives you a dedicated slot to drag your sound files into.
@export var hit_sounds_by_group: Dictionary[String, AudioStream]
# A fallback sound if the hit object isn't in the dictionary above.
@export var default_hit_sound: AudioStream
# A specific sound for hitting walls/the environment.
@export var wall_hit_sound: AudioStream

# --- Explosion Properties ---
@export_group("Explosion on Hit")
@export var explosion_radius: float = 80.0
@export var explosion_strength: float = 600.0
@export var bullet_damage: int = 15

@export var speed = 300

@onready var damage_zone: Area2D = $damage_zone


# --- NEW: The _ready() function now handles the spawn collision ---
func _ready() -> void:
	# Disable the damage zone immediately upon spawning to prevent it
	# from colliding with the player who fired it.
	damage_zone.monitoring = false
	
	# Wait for a very short time before re-enabling it. This gives the
	# bullet a chance to move out of the player's collision shape.
	await get_tree().create_timer(0.05).timeout
	
	# After the wait, check if the bullet still exists before re-enabling.
	# This is a safety check in case it was destroyed by other means.
	if is_instance_valid(self):
		damage_zone.monitoring = true


func _physics_process(delta: float) -> void:
	# Move the bullet forward along its local X-axis
	position += transform.x * speed * delta

# --- NEW: This function plays sounds reliably ---
func play_hit_sound(sound_stream: AudioStream):
	# This "fire-and-forget" method ensures the full sound plays
	# even after the bullet is destroyed.
	if not sound_stream:
		return
	
	var sound_player = AudioStreamPlayer2D.new()
	sound_player.stream = sound_stream
	get_tree().current_scene.add_child(sound_player)
	sound_player.global_position = global_position
	sound_player.play()
	# Tell the temporary sound player to destroy itself when it's finished.
	sound_player.finished.connect(sound_player.queue_free)


func create_explosion_force(explosion_position: Vector2):
	var space_state = get_world_2d().direct_space_state
	var query_shape = CircleShape2D.new()
	query_shape.radius = explosion_radius
	var query_params = PhysicsShapeQueryParameters2D.new()
	query_params.shape = query_shape
	query_params.transform = Transform2D(0, explosion_position)
	query_params.collision_mask = damage_zone.collision_mask
	var results = space_state.intersect_shape(query_params)
	
	for result in results:
		var body = result.collider
		if body is RigidBody2D:
			var direction = (body.global_position - explosion_position).normalized()
			var distance = explosion_position.distance_to(body.global_position)
			var falloff = 1.0 - (distance / explosion_radius)
			var force_magnitude = explosion_strength * falloff
			body.apply_central_impulse(direction * force_magnitude)


func _on_visible_on_screen_notifier_2d_screen_exited() -> void:
	queue_free()


# --- MODIFIED: This function now handles all collision logic, including sound ---
func _on_damage_zone_body_entered(body: Node2D) -> void:
	# --- NEW: DIAGNOSTIC PRINT ---
	# This will tell us the exact name of the object the bullet is hitting.

	# --- Sound Logic ---
	var sound_played = false
	# Loop through all the groups the hit body belongs to.
	for group in body.get_groups():
		# Check if our dictionary has a sound for this group.
		if hit_sounds_by_group.has(group):
			play_hit_sound(hit_sounds_by_group[group])
			sound_played = true
			break # Stop checking once we find a match.
	
	# If we hit a wall (StaticBody2D, like a TileMap), play the wall sound.
	if body is StaticBody2D:
		play_hit_sound(wall_hit_sound)
		sound_played = true
	# If no specific sound was played, use the default fallback sound.
	elif not sound_played:
		play_hit_sound(default_hit_sound)

	# --- Damage & Effect Logic ---
	if body.has_method("take_damage_rigidbody"):
		body.take_damage_rigidbody(bullet_damage)
	
	if body.is_in_group("enemy") and body.has_method("take_damage_enemy"):
		body.take_damage_enemy(bullet_damage)
			
	# Create an explosion force on any hit.
	create_explosion_force(global_position)
			
	# Destroy the bullet.
	queue_free()
