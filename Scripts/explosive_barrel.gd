extends RigidBody2D

# --- Health System ---
@export_group("Health")
@export var max_health: int = 40
var current_health: int
signal healthChanged

# --- Explosion Properties ---
@export_group("Explosion")
@export var explosion_damage: int = 60
@export var explosion_strength: float = 700.0
@export var explosion_radius: float = 150.0
# --- NEW: Sound Effect ---
@export var explosion_sound: AudioStream # Drag your sound file here

# --- TIME-BASED GRAVITY MODIFICATION ---
@export_group("Time-Based Gravity")
@export var duration_minutes: float = 7.0
@export var final_gravity_scale_multiplier: float = 0.2

var _initial_gravity_scale: float
var _elapsed_time: float = 0.0
var _total_duration_seconds: float

# --- Node References ---
@onready var barrel_sprite: Sprite2D = $Sprite2D
@onready var explosion_sprite: AnimatedSprite2D = $Explosion
@onready var explosion_zone: Area2D = $ExplosionZone
# --- NEW: Reference to the audio player node ---
# IMPORTANT: You must add an AudioStreamPlayer2D named "SfxPlayer" to this scene.
@onready var sfx_player: AudioStreamPlayer2D = $SfxPlayer

func _ready() -> void:
	current_health = max_health
	add_to_group("Rigids")
	explosion_sprite.visible = false
	_initial_gravity_scale = gravity_scale
	_total_duration_seconds = duration_minutes * 60.0


func _physics_process(delta: float) -> void:
	update_gravity_over_time(delta)

func take_damage_rigidbody(amount: int):
	if current_health <= 0: return
	
	current_health -= amount
	healthChanged.emit()
	
	if current_health <= 0:
		die()

func die():
	explode()

# --- MODIFIED: Explode function now also plays a sound ---
func explode():
	
	# --- NEW: Diagnostic Checks for Sound ---
	if not is_instance_valid(sfx_player):
		pass
	else:
		# If both checks pass, play the sound.
		sfx_player.stream = explosion_sound
		sfx_player.play()
	
	barrel_sprite.visible = false
	self.freeze = true
	
	explosion_sprite.visible = true
	explosion_sprite.play("explosion")
	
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

		if body != self and body.is_in_group("Rigids") and body.has_method("take_damage_rigidbody"):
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
			
# This function handles the smooth reduction of gravity over time.
func update_gravity_over_time(delta: float) -> void:
	if _total_duration_seconds <= 0:
		return

	if _elapsed_time < _total_duration_seconds:
		_elapsed_time += delta
		
		var progress = clamp(_elapsed_time / _total_duration_seconds, 0.0, 1.0)
		var end_gravity_scale = _initial_gravity_scale * final_gravity_scale_multiplier
		gravity_scale = lerp(_initial_gravity_scale, end_gravity_scale, progress)

func _on_explosion_animation_finished():
	queue_free()
