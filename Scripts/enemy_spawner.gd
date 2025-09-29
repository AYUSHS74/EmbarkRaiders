extends Area2D

# --- MODIFIED: Configuration ---
# This is now an array. It can hold one, two, or many different enemy scenes.
@export var enemy_scenes: Array[PackedScene]

# --- Private Variables ---
var _spawn_points: Array[Marker2D] = []


func _ready() -> void:
	# --- Initial Setup ---
	# 1. Populate the list of available spawn points.
	var spawn_points_container: Node = $SpawnPoints
	for child in spawn_points_container.get_children():
		if child is Marker2D:
			_spawn_points.append(child)

	# 2. Check for configuration errors.
	if _spawn_points.is_empty():
		print("ERROR: No spawn points (Marker2D) found inside the 'SpawnPoints' node for this spawner.")
		return

	# --- MODIFIED: Check if the enemy scenes array is empty ---
	if enemy_scenes.is_empty():
		print("ERROR: 'Enemy Scenes' array is empty in the Inspector for this spawner.")
		return
		
	# 3. Register this spawner with the SpawningDirector.
	var director = get_tree().get_first_node_in_group("director")
	if director:
		director.register_spawner(self)
	else:
		print("ERROR: Could not find a SpawningDirector node in the scene.")


func spawn_enemies(count: int) -> void:
	if _spawn_points.is_empty() or enemy_scenes.is_empty(): return
	
	for i in range(count):
		# 1. Pick a random spawn point.
		var random_spawn_point = _spawn_points.pick_random()
		
		# --- MODIFIED: Spawning Logic ---
		# 2a. Pick a random enemy TYPE from the array.
		var random_enemy_scene = enemy_scenes.pick_random()
		
		# 2b. Create a new instance of that randomly chosen enemy.
		var enemy_instance = random_enemy_scene.instantiate()
		
		# 3. Add the enemy to the main scene tree FIRST.
		get_parent().add_child(enemy_instance)
		
		# 4. THEN set its position.
		enemy_instance.global_position = self.global_position + random_spawn_point.position
