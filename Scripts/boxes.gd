extends RigidBody2D

# --- Health System ---
@export_group("Health")
@export var max_health: int = 50
var current_health: int
signal healthChanged

# --- MODIFIED: Sound Effect ---
@export_group("Sound")
@export var destruction_sound: AudioStream
# --- NEW: Volume Control ---
# The volume in decibels. 0 is full volume, negative values are quieter.
@export var destruction_sound_volume_db: float = 0.0

# --- TIME-BASED GRAVITY MODIFICATION ---
@export_group("Time-Based Gravity")
@export var duration_minutes: float = 7.0
@export var final_gravity_scale_multiplier: float = 0.2

var _initial_gravity_scale: float
var _elapsed_time: float = 0.0
var _total_duration_seconds: float


func _ready() -> void:
	# Initialize current health when the node is ready.
	current_health = max_health
	
	# Store the starting gravity scale so we have a baseline.
	_initial_gravity_scale = gravity_scale
	# Convert the duration from minutes to seconds for easier calculations.
	_total_duration_seconds = duration_minutes * 60.0


func _physics_process(delta: float) -> void:
	# This function is called every physics frame to update the gravity.
	update_gravity_over_time(delta)

# --- This function correctly handles damage and sound on death ---
func take_damage_rigidbody(damage: int):
	# Don't take damage if already destroyed.
	if current_health <= 0:
		return
		
	current_health -= damage
	healthChanged.emit()
	
	# Check if health has reached zero.
	if current_health <= 0:
		
		# Play the destruction sound using a temporary, "fire-and-forget" player.
		# This ensures the full sound plays even after this object is gone.
		if destruction_sound:
			var sound_player = AudioStreamPlayer2D.new()
			sound_player.stream = destruction_sound
			# --- NEW: Set the volume before playing ---
			sound_player.volume_db = destruction_sound_volume_db
			# Add the temporary player to the main scene tree to avoid it being deleted with this node.
			get_tree().current_scene.add_child(sound_player)
			# Position it where the rigid body was.
			sound_player.global_position = global_position
			sound_player.play()
			# Tell the sound player to destroy itself when it's done playing.
			sound_player.finished.connect(sound_player.queue_free)

		# Destroy the rigid body object.
		queue_free()


# This function handles the smooth reduction of gravity over time.
func update_gravity_over_time(delta: float) -> void:
	if _total_duration_seconds <= 0:
		return

	if _elapsed_time < _total_duration_seconds:
		_elapsed_time += delta
		
		var progress = clamp(_elapsed_time / _total_duration_seconds, 0.0, 1.0)
		
		var end_gravity_scale = _initial_gravity_scale * final_gravity_scale_multiplier
		
		gravity_scale = lerp(_initial_gravity_scale, end_gravity_scale, progress)
