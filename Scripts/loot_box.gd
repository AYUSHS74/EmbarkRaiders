extends RigidBody2D

# --- MODIFIED: Interaction & Loot ---
@export_group("Interaction & Loot")
# This is now an array. You can add multiple loot scenes (scrap, medkit, etc.).
@export var loot_scenes: Array[PackedScene]
@export var interaction_range: float = 60.0 # How close the player needs to be.
@export var interaction_prompt_text: String = "[E] Open" # The text to display

# --- TIME-BASED GRAVITY MODIFICATION ---
@export_group("Time-Based Gravity")
@export var duration_minutes: float = 7.0
@export var final_gravity_scale_multiplier: float = 0.2

# --- Private State Variables ---
var _initial_gravity_scale: float
var _elapsed_time: float = 0.0
var _total_duration_seconds: float
var _player_in_range: bool = false # Tracks if the player is close enough.

# --- Node References ---
@onready var interaction_zone: Area2D = $InteractionZone
@onready var interaction_label: Label = $InteractionLabel


func _ready() -> void:
	_initial_gravity_scale = gravity_scale
	_total_duration_seconds = duration_minutes * 60.0

	# Configure the interaction zone's shape and connect its signals.
	var shape_owner = interaction_zone.get_node("CollisionShape2D") as CollisionShape2D
	if shape_owner and shape_owner.shape is CircleShape2D:
		shape_owner.shape.radius = interaction_range
	
	interaction_zone.body_entered.connect(_on_interaction_zone_body_entered)
	interaction_zone.body_exited.connect(_on_interaction_zone_body_exited)
	
	interaction_label.text = interaction_prompt_text
	interaction_label.visible = false
	
	
func _physics_process(delta: float) -> void:
	update_gravity_over_time(delta)

	# If the player is in range and presses the "interact" button, open the box.
	if _player_in_range and Input.is_action_just_pressed("InteractLoot"):
		open_box()


# --- MODIFIED: This function now spawns a random loot item from an array ---
func open_box():
	interaction_label.visible = false
	
	# Check if the loot scenes array has items in it.
	if loot_scenes.is_empty():
		print("WARNING: 'Loot Scenes' array is empty in the Inspector for this loot box.")
	else:
		# Pick a random scene from the array.
		var scene_to_spawn = loot_scenes.pick_random()
		
		if scene_to_spawn:
			var loot_instance = scene_to_spawn.instantiate()
			get_tree().current_scene.add_child(loot_instance)
			loot_instance.global_position = global_position
			
			# If the loot is a RigidBody2D, give it a nice "pop" upwards.
			if loot_instance is RigidBody2D:
				var random_direction = Vector2.from_angle(randf_range(0, TAU))
				random_direction.y = -abs(random_direction.y) # Ensure pop is upwards
				loot_instance.apply_central_impulse(random_direction * randf_range(150, 250))
	
	queue_free()


func update_gravity_over_time(delta: float) -> void:
	if _total_duration_seconds <= 0:
		return

	if _elapsed_time < _total_duration_seconds:
		_elapsed_time += delta
		var progress = clamp(_elapsed_time / _total_duration_seconds, 0.0, 1.0)
		var end_gravity_scale = _initial_gravity_scale * final_gravity_scale_multiplier
		gravity_scale = lerp(_initial_gravity_scale, end_gravity_scale, progress)


# --- Signal Callbacks to detect the player ---
func _on_interaction_zone_body_entered(body: Node2D):
	if body.is_in_group("player"):
		_player_in_range = true
		interaction_label.visible = true # Show the prompt


func _on_interaction_zone_body_exited(body: Node2D):
	if body.is_in_group("player"):
		_player_in_range = false
		interaction_label.visible = false # Hide the prompt
