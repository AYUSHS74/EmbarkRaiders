# currency_manager.gd
# This is a global singleton (Autoload). Its job is to manage the player's
# permanent currency that persists between levels and game sessions.
extends Node

# The file path for our save game. 'user://' is a special Godot path that
# ensures the save file is stored in a safe, OS-specific location.
const SAVE_PATH = "user://player_data.save"

# This holds the total amount of currency the player owns.
var total_scraps: int = 0

# The _ready function is called once when the game starts.
func _ready() -> void:
	load_data()

# This is a public function that other scripts can call to add currency.
func add_scraps(amount: int):
	total_scraps += amount
	save_data()

# This function saves the current total_scraps to a file.
func save_data():
	# Create a dictionary to hold our save data. This makes it easy to add
	# more things to save in the future (like unlocked levels, upgrades, etc.).
	var data_to_save = {
		"scraps": total_scraps
	}
	
	# Open the save file for writing.
	var file = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	# Convert our dictionary to a JSON string and store it.
	file.store_string(JSON.stringify(data_to_save))
	print("Game data saved.")

# This function loads the total_scraps from the file.
func load_data():
	# First, check if the save file actually exists.
	if not FileAccess.file_exists(SAVE_PATH):
		return # Do nothing if there's no save file.

	# Open the file for reading.
	var file = FileAccess.open(SAVE_PATH, FileAccess.READ)
	# Read the entire file as text.
	var json_string = file.get_as_text()
	
	# Parse the JSON string back into a Godot dictionary.
	var parsed_data = JSON.parse_string(json_string)
	
	# Check if the data was loaded and parsed correctly.
	if parsed_data:
		# Safely get the scraps value from the dictionary.
		total_scraps = parsed_data.get("scraps", 0)
