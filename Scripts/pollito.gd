extends "res://Scripts/jefe.gd"
## Pollito (héroe): suma el golpe a las animaciones de idle y muerte de jefe.gd.
##
## El golpe se hace por código con Tweens, no con el generador de animaciones: los guantes
## son nodos sueltos (no están pegados a los huesos del ala), así que es más simple moverlos
## directo. Cada golpe alterna guante derecho e izquierdo: sale rápido hacia el enemigo,
## vuelve más lento, y el cuerpo da un pasito adelante.

## Cuánto avanza el guante hacia el enemigo (metros).
@export var punch_reach := 0.5
## Cuánto se cierra el guante hacia el centro (golpe recto en vez de abierto).
@export var punch_inward := 0.2
## Segundos que tarda el guante en llegar.
@export var punch_out_time := 0.06
## Segundos que tarda el guante en volver a la guardia.
@export var punch_back_time := 0.14
## Cuánto se inclina el cuerpo hacia adelante en cada golpe (metros).
@export var body_lunge := 0.12

@onready var right_glove: Node3D = $RightGlove
@onready var left_glove: Node3D = $LeftGlove
@onready var model: Node3D = $Model

## Posición de reposo de cada nodo que se mueve en el golpe.
var _rest_positions := {}
## Tween activo de cada nodo, para cortarlo si llega otro tap antes de que termine.
var _tweens := {}
var _use_right := true


func _ready() -> void:
	super()
	for node: Node3D in [right_glove, left_glove, model]:
		_rest_positions[node] = node.position


## Lanza un golpe con el guante que toca. Se puede llamar muy seguido (spam de taps):
## cada golpe nuevo corta al anterior del mismo guante.
func punch() -> void:
	if is_dead:
		return
	var glove := right_glove if _use_right else left_glove
	_use_right = not _use_right

	# Adelante del pollito es +Z local (los guantes ya están en z positivo).
	var glove_rest: Vector3 = _rest_positions[glove]
	var glove_target := glove_rest + Vector3(-signf(glove_rest.x) * punch_inward, 0.08, punch_reach)
	_jab(glove, glove_target)

	var model_rest: Vector3 = _rest_positions[model]
	_jab(model, model_rest + Vector3(0, 0, body_lunge))


## Mueve el nodo hasta "target" y lo devuelve a su posición de reposo.
func _jab(node: Node3D, target: Vector3) -> void:
	if _tweens.has(node):
		(_tweens[node] as Tween).kill()
	var tween := create_tween()
	tween.tween_property(node, "position", target, punch_out_time) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(node, "position", _rest_positions[node], punch_back_time) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tweens[node] = tween
