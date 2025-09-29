extends Node2D

@export_group("Bullet Properties")
@export var speed: float = 300.0
@export var damage: int = 10

@export_group("Explosion on Hit")
@export var explosion_radius: float = 80.0
@export var explosion_strength: float = 600.0

@onready var damage_zone: Area2D = $DamageZone
@onready var wall_detector: RayCast2D = $WallDetector

func _physics_process(delta: float) -> void:
	# Move the bullet forward based on its rotation.
	# transform.x is the local forward vector for a Node2D.
	position += transform.x * speed * delta
	
	if wall_detector.is_colliding():
		create_explosion_force(global_position)
		queue_free()
		return

func create_explosion_force(explosion_position: Vector2):
	"""
	Scans for RigidBody2D nodes in a radius and applies an outward impulse.
	"""
	var space_state = get_world_2d().direct_space_state
	
	var query_shape = CircleShape2D.new()
	query_shape.radius = explosion_radius
	
	var query_params = PhysicsShapeQueryParameters2D.new()
	query_params.shape = query_shape
	query_params.transform = Transform2D(0, explosion_position)
	# The query will use the collision mask from our DamageZone Area2D.
	query_params.collision_mask = damage_zone.collision_mask
	
	var results = space_state.intersect_shape(query_params)
	
	for result in results:
		var body = result.collider
		if body is RigidBody2D:
			var direction = (body.global_position - explosion_position).normalized()
			var distance = explosion_position.distance_to(body.global_position)
			
			var falloff = 1.0 - (distance / explosion_radius)
			var force_magnitude = explosion_strength * falloff
			
			body.apply_central_impulse(direction * force_magnitude)

func _on_damage_zone_body_entered(body: Node2D) -> void:
	# This single function now handles all collisions reliably.
	# Check if the body we hit can take damage (player, other enemies, etc.)
	# It's better to use a single damage function name for all objects.
	if body.is_in_group("player") and body.has_method("take_damage_player"):
		body.take_damage_player(damage)
	
		# Create an explosion effect at the point of impact.
		create_explosion_force(global_position)
	
		# Destroy the bullet on any collision.
		queue_free()
		
	if body.is_in_group("Rigids") and body.has_method("take_damage_rigidbody"):
		body.take_damage_rigidbody(damage)
		
		create_explosion_force(global_position)
		
		queue_free()

func _on_visible_on_screen_notifier_2d_screen_exited() -> void:
	# This is a good way to clean up bullets that miss everything.
	queue_free()
