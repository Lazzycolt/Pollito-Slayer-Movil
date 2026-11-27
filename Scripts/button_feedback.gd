extends Node
## Autoload "ButtonFeedback": hace que todos los botones del juego se hundan al tocarlos
## (se achican un poco al apretar y vuelven con un rebote al soltar).
##
## No hay que hacer nada en cada menú: escucha cada nodo que entra a la escena
## (SceneTree.node_added) y, si es un botón, le conecta button_down y button_up.
## Así sirve para el HUD, los menús y el minijuego, aunque se armen por código.
##
## También pone el sonido de todos los botones: "button" al apretar uno, y "no_gold" al tocar
## uno apagado (disabled), por ejemplo una mejora sin oro suficiente o un minijuego sin
## energía. Los botones apagados no emiten button_down (no se mueven), así que ese toque se
## escucha con gui_input. Con el celular el toque llega como clic (Godot emula el mouse).

## Tamaño del botón mientras está apretado (0,93 = 93 %).
const PRESSED_SCALE := 0.93
## Segundos que tarda en hundirse y en volver.
const PRESS_TIME := 0.05
const RELEASE_TIME := 0.2


func _ready() -> void:
	get_tree().node_added.connect(_on_node_added)


func _on_node_added(node: Node) -> void:
	var button := node as BaseButton
	if button == null or button.button_down.is_connected(_on_button_down):
		return  # no es un botón, o ya estaba conectado (salió y volvió a entrar a la escena)
	button.button_down.connect(_on_button_down.bind(button))
	button.button_up.connect(_on_button_up.bind(button))
	button.gui_input.connect(_on_button_input.bind(button))


func _on_button_down(button: BaseButton) -> void:
	AudioManager.play_sfx("button")
	_scale_to(button, PRESSED_SCALE, PRESS_TIME, Tween.TRANS_QUAD)


## Toque sobre un botón apagado: suena "no se puede".
func _on_button_input(event: InputEvent, button: BaseButton) -> void:
	var mouse := event as InputEventMouseButton
	if button.disabled and mouse and mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		AudioManager.play_sfx("no_gold", 0.0)


func _on_button_up(button: BaseButton) -> void:
	_scale_to(button, 1.0, RELEASE_TIME, Tween.TRANS_BACK)


## Lleva la escala del botón a "target", desde su centro.
func _scale_to(button: BaseButton, target: float, duration: float,
		transition: Tween.TransitionType) -> void:
	if not is_instance_valid(button):
		return
	if button.has_meta("press_tween"):
		(button.get_meta("press_tween") as Tween).kill()
	button.pivot_offset = button.size * 0.5
	var tween := button.create_tween()
	tween.tween_property(button, "scale", Vector2(target, target), duration) \
		.set_trans(transition).set_ease(Tween.EASE_OUT)
	button.set_meta("press_tween", tween)
