# PlayerController.gd
extends CharacterBody2D

# --- Movement Variables ---
# You can tweak these in the Inspector!
@export var speed = 250.0
@export var jump_velocity = -450.0
# A value of 1.0 means full speed in the air.
# A value of 0.5 means half speed in the air.
@export var air_control = 0.8

# Get the gravity value from the project settings
var gravity = ProjectSettings.get_setting("physics/2d/default_gravity")

func _physics_process(delta):
	# --- Vertical Movement (Gravity) ---
	# We only apply gravity if the character is airborne.
	if not is_on_floor():
		velocity.y += gravity * delta

	# --- Vertical Movement (Jumping) ---
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

	# --- Horizontal Movement (Input) ---
	# This section works whether you are on the ground or in the air.
	var direction = Input.get_axis("move_left", "move_right")
	
	var current_speed = speed
	# Use the air_control multiplier if not on the floor
	if not is_on_floor():
		current_speed *= air_control

	if direction:
		# Apply movement speed
		velocity.x = direction * current_speed
	else:
		# Apply friction/drag to slow down
		velocity.x = move_toward(velocity.x, 0, current_speed)

	# --- Finalize Movement ---
	# This executes the move based on the velocity we've built.
	move_and_slide()
