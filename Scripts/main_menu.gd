extends Control

@onready var currency: Label = $Currency
@onready var bg_sound: AudioStreamPlayer2D = $BgSound

# This function is called once, as soon as the main menu is loaded.
func _ready() -> void:
	# --- NEW: Update the display when the menu loads ---
	# This assumes you have the CurrencyManager singleton set up.
	# It asks the manager for the total scraps and updates the label's text.
	currency.text = str(CurrencyManager.total_scraps)
	bg_sound.play()

	
func _on_button_pressed() -> void:
	get_tree().change_scene_to_file("res://Scenes/game.tscn")


func _on_button_2_pressed() -> void:
	pass


func _on_button_3_pressed() -> void:
	get_tree().quit()


func _on_reset_pressed() -> void:
	# 1. Tell the CurrencyManager to set its total scraps to 0.
	CurrencyManager.total_scraps = 0
	
	# 2. Tell the CurrencyManager to save this new value to the file.
	#    This makes the reset permanent.
	CurrencyManager.save_data()
	
	# 3. Update the display on the main menu to show the new total.
	currency.text = str(CurrencyManager.total_scraps)
