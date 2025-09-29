# destructible_box.gd
extends StaticBody2D

# This will hold our effect scene. We'll drag the file here in the editor.
@export var gravity_puller_scene: PackedScene

# This is the function our bullet will call.
func take_damage_rigidbody() -> void:
	# Make sure a scene has been assigned in the Inspector.
	if not gravity_puller_scene:
		print("ERROR: Gravity Puller scene not set on DestructibleBox!")
		queue_free() # Still destroy the box, just without the effect.
		return

	# 1. Create an instance of our effect scene.
	var puller_instance = gravity_puller_scene.instantiate()

	# 2. Position the new effect where the box was.
	puller_instance.global_position = self.global_position

	# 3. Add the effect to the main game world.
	get_tree().current_scene.add_child(puller_instance)

	# 4. Destroy this box.
	queue_free()
	
