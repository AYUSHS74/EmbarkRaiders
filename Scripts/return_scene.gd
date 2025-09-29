# This script is for your new, self-contained exit screen scene.
# Its only job is to show a message, wait, and then change the scene.
extends Control

# --- CONFIGURATION (Set these in the Inspector) ---
# How long the exit screen should be visible before changing scenes.
@export var wait_time: float = 2.0
# The path to the scene you want to load (e.g., the main menu).
@export var target_scene_path: String = "res://Scenes/main_menu.tscn"

# --- Node References ---
# IMPORTANT: This scene must have a Timer node named "Timer".
@onready var timer: Timer = $Timer

func _ready() -> void:
	# 1. Ensure this screen's logic runs even when the game is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	# 2. Configure and start the countdown timer.
	timer.wait_time = wait_time
	timer.one_shot = true # Make sure the timer only runs once.
	timer.timeout.connect(_on_timer_timeout)
	timer.start()

# This function is called when the timer finishes its countdown.
func _on_timer_timeout() -> void:
	# 1. Unpause the game first. This is a crucial step.
	get_tree().paused = false
	
	# 2. Now it's safe to change to the main menu scene.
	var error = get_tree().change_scene_to_file(target_scene_path)
	if error != OK:
		print("ERROR: Could not load target scene at path: ", target_scene_path)
