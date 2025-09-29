extends Node2D

var total_time_in_secs: int = 0
# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	randomize()
	GameManager.start_level_timer()

# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
