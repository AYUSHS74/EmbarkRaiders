# This script should be attached to your loot item scene (e.g., a RigidBody2D).
extends RigidBody2D

# --- CONFIGURATION ---
@export var scrap_value: int = 1

# --- NODE REFERENCES ---
# This assumes your loot has an Area2D for detecting the player.
@onready var pickup_zone: Area2D = $PickupZone

func _ready() -> void:
	# Connect the signal from the pickup zone to this script.
	pickup_zone.body_entered.connect(_on_pickup_zone_body_entered)

func _on_pickup_zone_body_entered(body: Node2D):
	# --- NEW: Diagnostic Print ---

	# Check if the body that entered is the player.
	if body.is_in_group("player"):
		
		# Check if the player has the 'collect_scraps' function and call it.
		if body.has_method("collect_scraps"):
			body.collect_scraps(scrap_value)

		# Destroy the loot item after it's been collected.
		queue_free()
