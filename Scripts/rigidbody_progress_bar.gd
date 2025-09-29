extends TextureProgressBar

@export var player: RigidBody2D

func _ready() -> void:
	player.healthChanged.connect(update)
	update()

func update():
	value = player.current_health * 100 / player.max_health
