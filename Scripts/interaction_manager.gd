extends Node2D

@onready var label: Label = $Label

const base_text = "[E] to"

var active_areas = []
var can_interact = true
var player: Node2D = null # We will find the player in _ready()

func _ready() -> void:
	# --- MODIFIED: Safer player assignment ---
	# Find the player node when this node is ready.
	player = get_tree().get_first_node_in_group("player")
	
	# If no player is found, print an error and disable this script
	# to prevent the game from crashing.
	if not player:
		set_process(false)
		set_process_input(false)
		return

func register_area(area: InteractionArea):
	active_areas.push_back(area)

func unregister_area(area: InteractionArea):
	var index = active_areas.find(area)
	if index != -1:
		active_areas.remove_at(index)

func _process(delta):
	# This check is important in case the player was destroyed.
	if not is_instance_valid(player):
		label.hide()
		return
		
	if active_areas.size() > 0 and can_interact:
		active_areas.sort_custom(_sort_by_distance_to_player)
		label.text = base_text + active_areas[0].action_name
		label.global_position = active_areas[0].global_position
		label.global_position.y -= 36
		label.global_position.x -= label.size.x / 2
		label.show()
	else:
		label.hide()
	
	# --- MODIFIED: Input handling is now in _process for reliability ---
	if Input.is_action_just_pressed("InteractLoot") and can_interact:
		if active_areas.size() > 0:
			# Temporarily disable interaction to prevent spamming.
			can_interact = false
			label.hide()
			
			# --- MODIFIED: Removed 'await' as it's not needed here ---
			# Call the interact function on the closest object.
			active_areas[0].interact.call()
			
			# Re-enable interaction. A small delay can be added here if needed.
			can_interact = true
			
func _sort_by_distance_to_player(area1, area2):
	# This check prevents a crash if the player is destroyed mid-game.
	if not is_instance_valid(player):
		return false
		
	var area1_to_player = player.global_position.distance_to(area1.global_position)
	var area2_to_player = player.global_position.distance_to(area2.global_position)
	return area1_to_player < area2_to_player
