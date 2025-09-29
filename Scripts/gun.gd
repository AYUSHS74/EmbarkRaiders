extends Node2D

# --- FIX ---
# Preload the bullet scene file.
# You MUST replace "res://bullet.tscn" with the actual path to your bullet scene.
# You can drag the scene file from the FileSystem dock into the code editor
# to automatically get the correct path.
const BULLET = preload("res://Scenes/bullet.tscn")
@onready var muzzle: Marker2D = $Marker2D

# --- NEW ---
# Get a reference to the parent node. This assumes the Gun node is a direct
# child of your Player node in the scene tree.
@onready var player = get_parent()


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	# --- AIMING LOGIC ---
	# The gun will still point towards the mouse for accurate firing.
	look_at(get_global_mouse_position())
	
	# --- MODIFIED ---
	# Instead of calculating the flip based on rotation, we now directly use
	# the 'direc' variable from the parent player node. This ensures the gun's
	# orientation is always in sync with the player's sprite.
	
	# Based on your description:
	# - When player faces left: flip_h is true, direc is 1 -> we need scale.y = -1
	# - When player faces right: flip_h is false, direc is -1 -> we need scale.y = 1
	# The formula scale.y = -player.direc achieves this perfectly.
	if player and "direc" in player: # Check if player and variable exist
		if player.direc == 1:
			rotation_degrees = clamp(rotation_degrees, -85, 80)
			scale.y = 1
		elif player.direc == -1:
			scale.y = -1
			rotation_degrees = clamp(rotation_degrees, -250, -105)
		
	# --- FIRING LOGIC ---
	if Input.is_action_just_pressed("Fire"):
		# 1. Spawn the bullet as normal.
		if player.is_grappling():
			return
		var bullet_instance = BULLET.instantiate()
		get_tree().root.add_child(bullet_instance)
		bullet_instance.global_position = muzzle.global_position
		# The muzzle's global rotation is the final, correct direction for the bullet.
		bullet_instance.global_rotation = muzzle.global_rotation
		
		# --- 2. MODIFIED: "Town Crier" Logic ---
		# Alert nearby enemies by directly calling their function.
		var all_enemies = get_tree().get_nodes_in_group("enemy")
		
		for enemy in all_enemies:
			# Check if the enemy is valid and has the function we want to call.
			if is_instance_valid(enemy) and enemy.has_method("heard_gunshot"):
				# Check if the enemy has a hearing_range property to read from.
				if "hearing_range" in enemy:
					var distance_to_enemy = global_position.distance_to(enemy.global_position)
					
					# The enemy's hearing_range is a public variable we can read.
					if distance_to_enemy <= enemy.hearing_range:
						# If it's close enough, call its function directly.
						enemy.heard_gunshot(global_position)
		
	if Input.is_action_just_pressed("Reload"):
		pass
