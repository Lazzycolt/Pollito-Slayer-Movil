extends Node3D
## Raíz común para los jefes, las sardinas y el pollito.
## Usa el AnimationPlayer "AnimationPlayer" de la escena, con las animaciones "idle" y "death"
## (generadas por Herramientas/generar_animaciones.gd a partir del proyecto de s&box).
## Además tiene reacciones hechas por código: hit() (squash al recibir un golpe),
## appear() (aparece creciendo cuando entra a la arena) y launch() (sale volando al morir).

## Se emite cuando termina la animación de muerte o el vuelo de launch().
signal died

@export var initial_animation := "idle"
## Segundos de mezcla al pasar de una animación a otra.
@export var blend_time := 0.15
## Cuánto se aplasta al recibir un golpe (0,15 = 15 %).
@export var hit_squash := 0.15
## Gravedad del vuelo de launch() (metros por segundo al cuadrado).
@export var launch_gravity := 14.0
## Segundos que dura el vuelo antes de emitir "died".
@export var launch_time := 1.2

@onready var anim_player: AnimationPlayer = $AnimationPlayer

var is_dead := false

## Escala original del personaje: los Tweens siempre vuelven a esta.
var _base_scale := Vector3.ONE
var _scale_tween: Tween


func _ready() -> void:
	_base_scale = scale
	if initial_animation != "" and anim_player.has_animation(initial_animation):
		anim_player.play(initial_animation)


func idle() -> void:
	is_dead = false
	anim_player.play("idle", blend_time)


func die() -> void:
	if is_dead:
		return
	is_dead = true
	_reset_scale()
	# Sin la animación, esperar animation_finished trabaría el juego para siempre:
	# se avisa y se sigue igual. (Pasa si los .res de Animaciones/ están desactualizados.)
	if not anim_player.has_animation("death"):
		push_warning("%s no tiene la animación \"death\": regenerá Animaciones/ con Herramientas/generar_animaciones.gd" % name)
		await get_tree().create_timer(0.3).timeout
		died.emit()
		return
	anim_player.play("death", blend_time)
	await anim_player.animation_finished
	died.emit()


## Sale volando por el golpe: impulso inicial en "direction", gravedad y giro al azar.
## Se mueve a mano en cada frame (no usa física). Al terminar el vuelo emite "died".
func launch(direction: Vector3, speed: float = 9.0) -> void:
	if is_dead:
		return
	is_dead = true
	_reset_scale()
	var velocity := direction.normalized() * speed
	var spin_axis := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	spin_axis = spin_axis.normalized() if spin_axis.length() > 0.1 else Vector3.RIGHT
	var spin_speed := randf_range(10.0, 16.0)  # radianes por segundo
	var elapsed := 0.0
	while elapsed < launch_time:
		await get_tree().process_frame
		var delta := get_process_delta_time()
		elapsed += delta
		velocity.y -= launch_gravity * delta
		global_position += velocity * delta
		rotate(spin_axis, spin_speed * delta)
	died.emit()


## Reacción al golpe: se aplasta (más ancho y más bajo) y rebota a su tamaño normal.
func hit() -> void:
	if is_dead:
		return
	_reset_scale()
	scale = _base_scale * Vector3(1.0 + hit_squash, 1.0 - hit_squash, 1.0 + hit_squash)
	_scale_tween = create_tween()
	_scale_tween.tween_property(self, "scale", _base_scale, 0.18) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Entrada a la arena: crece desde casi cero con un pequeño rebote.
func appear() -> void:
	_reset_scale()
	scale = _base_scale * 0.01  # 0 exacto rompe la base de la transformación
	_scale_tween = create_tween()
	_scale_tween.tween_property(self, "scale", _base_scale, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Corta el Tween de escala que esté corriendo y deja la escala original.
func _reset_scale() -> void:
	if _scale_tween:
		_scale_tween.kill()
	scale = _base_scale
