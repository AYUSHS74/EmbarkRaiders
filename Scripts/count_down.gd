# countdown_display.gd
# This script's only job is to find a specific Timer in the scene,
# watch its remaining time, and display it as a formatted string.
# It should be attached to the Label node that will show the countdown.
extends Label

# This variable will hold a reference to the main timer in your scene.
var level_timer: Timer = null

# The _ready function is called once when the UI is loaded.
func _ready() -> void:
	# Find the timer node in the main scene. We search the whole tree for it.
	# IMPORTANT: Your main timer node MUST be named "LevelTimer" for this to work.
	level_timer = get_tree().root.find_child("GravityTimer", true, false)
	
	# If the timer can't be found, print an error and hide the label
	# to prevent the game from crashing.
	if not level_timer:
		print("ERROR (CountdownDisplay): Could not find a Timer node named 'LevelTimer' in the scene.")
		visible = false

# The _process function is called every frame.
func _process(delta: float) -> void:
	# If the timer exists, update this label's text with the formatted time.
	if level_timer:
		# Get the remaining time in seconds from the timer node.
		var time_remaining = level_timer.time_left
		
		# Format the seconds into a "MM:SS" string.
		var minutes = int(time_remaining / 60)
		var seconds = int(time_remaining) % 60
		# The "%02d" format ensures numbers get a leading zero (e.g., "07" instead of "7").
		var time_string = "%02d:%02d" % [minutes, seconds]
		
		# Update the text of this label.
		self.text = time_string
