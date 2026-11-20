class_name HitSparks
extends CPUParticles3D
## Estrellitas que saltan donde pega el golpe (juice): un estallido corto que se borra solo.
## En el crítico salen más, más grandes y amarillas.
##
## Cómo se usa (lo hace principal.gd en cada golpe):
##     HitSparks.spawn(parent, posicion, tamaño, es_critico)
## "size" es la escala del efecto: 1 con las sardinas y el zoom de la cámara con los jefes,
## así se ve igual de grande en pantalla aunque la cámara esté más lejos.
##
## Usa CPUParticles3D y no GPUParticles3D: con el renderer GL Compatibility anda en más
## celulares (las partículas se calculan en el procesador, y son pocas).
## La estrella es un SVG blanco con borde oscuro (Assets/FX/star.svg): el color de cada
## partícula multiplica el blanco, así una misma imagen sirve para blanco y amarillo.

const STAR_TEXTURE := preload("res://Assets/FX/star.svg")
const NORMAL_COLOR := Color(1, 1, 1)
const CRIT_COLOR := Color("ffc93c")

## Material compartido por todos los estallidos (se crea la primera vez).
static var _material: StandardMaterial3D


## Crea un estallido en "at" (posición global) y lo agrega a "parent". Se borra solo al terminar.
static func spawn(parent: Node, at: Vector3, size: float, is_crit: bool) -> void:
	var sparks := HitSparks.new()
	sparks._setup(size, is_crit)
	parent.add_child(sparks)
	sparks.global_position = at
	# Recién ahora, ya en su lugar, empieza a emitir. Si emitiera al entrar a la escena,
	# las partículas saldrían del centro del mundo (donde está el nodo antes de moverlo).
	sparks.restart()
	sparks.finished.connect(sparks.queue_free)


func _setup(size: float, is_crit: bool) -> void:
	emitting = false  # arranca apagado: spawn() lo prende cuando ya está en su lugar
	one_shot = true
	explosiveness = 1.0  # salen todas juntas
	local_coords = false
	amount = 14 if is_crit else 8
	lifetime = 0.5 if is_crit else 0.4
	var power := 1.4 if is_crit else 1.0

	var quad := QuadMesh.new()
	quad.material = _get_material()
	mesh = quad

	# Para todos lados, frenando rápido y cayendo un poco.
	direction = Vector3.UP
	spread = 180.0
	initial_velocity_min = 1.8 * size * power
	initial_velocity_max = 3.2 * size * power
	damping_min = 4.0 * size
	damping_max = 6.0 * size
	gravity = Vector3(0, -6.0 * size, 0)

	# Tamaño al azar, girada al azar, y se achica hasta desaparecer.
	scale_amount_min = 0.22 * size * power
	scale_amount_max = 0.34 * size * power
	var shrink := Curve.new()
	shrink.add_point(Vector2(0.0, 1.0))
	shrink.add_point(Vector2(1.0, 0.0))
	scale_amount_curve = shrink
	angle_min = 0.0
	angle_max = 360.0
	color = CRIT_COLOR if is_crit else NORMAL_COLOR


static func _get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED  # sin luces ni sombras
		_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES  # siempre mira a la cámara
		# Sin esto el billboard descarta el tamaño de cada partícula (scale_amount) y todas
		# miden 1 metro, más que una sardina.
		_material.billboard_keep_scale = true
		_material.vertex_color_use_as_albedo = true  # toma el color de la partícula
		_material.albedo_texture = STAR_TEXTURE
		_material.no_depth_test = true  # se dibuja delante del enemigo, no adentro
	return _material
