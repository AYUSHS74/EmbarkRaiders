extends Node

# --- CONFIGURATION (Set these in the Inspector) ---
@export_group("Global Spawner Settings")
# The minimum number of enemies that should be in the entire scene.
@export var min_enemies_in_world: int = 5
# How many enemies to spawn when the count is too low.
@export var enemies_to_spawn: int = 2
# How often (in seconds) the director should check the enemy count.
@export var check_interval: float = 3.0

# --- Node References ---
@onready var timer: Timer = $Timer

# --- Private Variables ---
var _spawners: Array[Area2D] = []

func _ready() -> void:
	# Add this node to a group so spawners can find it easily.
	add_to_group("director")
	
	# Set up and start the timer.
	timer.wait_time = check_interval
	timer.timeout.connect(_on_timer_timeout)
	timer.start()


# This function is called by each EnemySpawner when it enters the game.
func register_spawner(spawner: Area2D) -> void:
	# Add the spawner to our list of available spawn locations.
	if not spawner in _spawners:
		_spawners.append(spawner)


func _on_timer_timeout() -> void:
	# This is the core logic loop.
	
	# 1. Check if we have any spawners available.
	if _spawners.is_empty():
		return # Can't spawn if we don't know where.
		
	# 2. Get the current total number of enemies in the game.
	var current_enemy_count = get_tree().get_nodes_in_group("enemy").size()
	
	# 3. Decide if we need to spawn more.
	if current_enemy_count < min_enemies_in_world:
		
		# 4. Pick a random spawner from our list.
		var random_spawner = _spawners.pick_random()
		
		# 5. Tell that spawner to create the new enemies.
		random_spawner.spawn_enemies(enemies_to_spawn)
