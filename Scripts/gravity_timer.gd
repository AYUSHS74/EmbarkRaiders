extends Timer

# This variable will hold the reference to the player node.
var player: Node2D = null


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	# Scan the entire scene tree for the first node that belongs to the "player" group.
	# This is a robust way to find the player without needing a direct node path.
	player = get_tree().get_first_node_in_group("player")
	
	# It's good practice to check if a player was actually found.
	# This prevents errors later if the player scene isn't in the main tree for some reason.
	if not player:
		print("ERROR: Timer script could not find a node in the 'player' group.")
		
	# --- NEW: Connect the timeout signal ---
	# This tells the script to run the "_on_timer_timeout" function when the timer finishes.
	self.timeout.connect(_on_timer_timeout)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	# You can now use the 'player' variable here if needed, for example:
	# if is_instance_valid(player):
	#     print("Player position is: ", player.global_position)
	pass

# --- NEW: This function is called when the timer's countdown reaches zero ---
func _on_timer_timeout() -> void:
	# Check if the player variable holds a valid reference.
	if is_instance_valid(player):
		get_tree().change_scene_to_file("res://Scenes/return_scene.tscn")
