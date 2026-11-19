extends Node3D
## Hace girar el nodo sobre su eje Y (vitrina). Poné la velocidad en 0 para frenarlo.

@export var speed_degrees := 20.0


func _process(delta: float) -> void:
	rotate_y(deg_to_rad(speed_degrees) * delta)
