extends CharacterBody2D
var speed = 25
@export var target: Node2D = null

@onready var navigation_agent_2d: NavigationAgent2D = $NavigationAgent2D

# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	print("ready")
	call_deferred("seeker_setup")
	pass # Replace with function body.

func seeker_setup():
	await get_tree().physics_frame
	if target:
		navigation_agent_2d.set_target_position(target.global_position)

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _physics_process(delta: float) -> void:
	print("called")
	if target:
		navigation_agent_2d.set_target_position(target.global_position)
		print("check")
	else:
		print("NULL")
	if navigation_agent_2d.is_navigation_finished():
		print("reached!")
	var current_agent_position = global_position
	var next_path_position = navigation_agent_2d.get_next_path_position()
	velocity = current_agent_position.direction_to(next_path_position) * speed
	
	move_and_slide()
	pass
