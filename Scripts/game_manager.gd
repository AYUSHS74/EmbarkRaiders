# game_manager.gd
# This is the global "master clock" for the level.
extends Node

var time_elapsed_seconds: float = 0.0
var is_timer_running: bool = false

func _process(delta: float):
	if is_timer_running:
		time_elapsed_seconds += delta

# This should be called from your main game scene when the level starts.
func start_level_timer():
	time_elapsed_seconds = 0.0
	is_timer_running = true

func stop_level_timer():
	is_timer_running = false
