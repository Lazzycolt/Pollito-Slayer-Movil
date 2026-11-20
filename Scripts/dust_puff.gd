class_name DustPuff
extends CPUParticles3D
## Partículas de arena y polvo del piso (juice). Dos efectos, los dos se borran solos:
## - spawn_sand(): un puñado de arena que salta bajito donde murió un enemigo, junto con
##   sus monedas.
## - spawn_ring(): un anillo de polvo a ras del piso que se abre alrededor del jefe cuando
##   aparece, como si hubiera caído pesado (va junto con la sacudida de la cámara).
##
## Igual que HitSparks: CPUParticles3D (anda mejor con GL Compatibility) y se prende recién
## cuando ya está en su lugar (si no, las partículas salen del centro del mundo).
## Las imágenes son del "Particle Pack" de Kenney (CC0), en gris: el color de cada
## partícula las tiñe de un marrón arena, más oscuro que el piso para que se note.

const SAND_TEXTURE := preload("res://Assets/FX/Kenney/dirt_01.png")
const DUST_TEXTURE := preload("res://Assets/FX/Kenney/smoke_04.png")
const SAND_COLOR := Color("a8814f")
const DUST_COLOR := Color("dcc296")

## Un material por imagen, compartido por todos los efectos (se crean la primera vez).
static var _materials := {}


## Arena que salta en "at" (posición global, en el piso). "size" es la escala del efecto:
## 1 con las sardinas; más grande con el jefe.
static func spawn_sand(parent: Node, at: Vector3, size: float) -> void:
	var puff := DustPuff.new()
	puff._setup_common(SAND_TEXTURE, 8, 0.55)
	puff.direction = Vector3.UP
	puff.spread = 35.0  # para arriba, abriéndose un poco
	puff.initial_velocity_min = 1.5 * size
	puff.initial_velocity_max = 2.6 * size
	puff.gravity = Vector3(0, -9.0 * size, 0)
	puff.scale_amount_min = 0.55 * size
	puff.scale_amount_max = 0.85 * size
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	puff.emission_sphere_radius = 0.25 * size
	puff.color_ramp = _fade_ramp(SAND_COLOR)
	puff._start(parent, at + Vector3.UP * 0.15 * size)


## Anillo de polvo que se abre a ras del piso alrededor de "at" (los pies del jefe).
## "radius" es más o menos el ancho del jefe (en metros).
static func spawn_ring(parent: Node, at: Vector3, radius: float) -> void:
	var puff := DustPuff.new()
	puff._setup_common(DUST_TEXTURE, 18, 0.9)
	puff.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	puff.emission_ring_axis = Vector3.UP
	puff.emission_ring_radius = radius * 0.6
	puff.emission_ring_inner_radius = radius * 0.5
	puff.emission_ring_height = 0.0
	# Velocidad radial: empuja cada partícula hacia afuera desde el centro (el anillo se abre).
	puff.direction = Vector3.ZERO
	puff.spread = 0.0
	puff.radial_accel_min = radius * 6.0
	puff.radial_accel_max = radius * 8.0
	puff.damping_min = radius * 4.0
	puff.damping_max = radius * 5.0
	puff.gravity = Vector3.ZERO
	puff.scale_amount_min = radius * 0.45
	puff.scale_amount_max = radius * 0.7
	var grow := Curve.new()  # nace chiquita, se infla y se queda grande mientras se va
	grow.add_point(Vector2(0.0, 0.4))
	grow.add_point(Vector2(0.4, 1.0))
	grow.add_point(Vector2(1.0, 1.2))
	puff.scale_amount_curve = grow
	puff.color_ramp = _fade_ramp(DUST_COLOR)
	puff._start(parent, at + Vector3.UP * radius * 0.2)


## Lo que comparten los dos efectos: una ráfaga corta, partículas sueltas en el mundo,
## giradas al azar.
func _setup_common(image: Texture2D, count: int, life: float) -> void:
	emitting = false  # arranca apagado: _start() lo prende cuando ya está en su lugar
	one_shot = true
	explosiveness = 1.0
	local_coords = false
	amount = count
	lifetime = life
	angle_min = 0.0
	angle_max = 360.0
	var quad := QuadMesh.new()
	quad.material = _get_material(image)
	mesh = quad


func _start(parent: Node, at: Vector3) -> void:
	parent.add_child(self)
	global_position = at
	restart()
	finished.connect(queue_free)


## Color que se desvanece: entero hasta la mitad de la vida y transparente al final.
static func _fade_ramp(color: Color) -> Gradient:
	var ramp := Gradient.new()
	ramp.set_color(0, color)
	ramp.set_color(1, Color(color, 0.0))
	ramp.add_point(0.5, color)
	return ramp


static func _get_material(image: Texture2D) -> StandardMaterial3D:
	if not _materials.has(image):
		var material := StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		material.billboard_keep_scale = true  # si no, todas miden 1 metro (ver hit_sparks.gd)
		material.vertex_color_use_as_albedo = true
		material.albedo_texture = image
		# Con prueba de profundidad (a diferencia de las estrellitas): el polvo está en el
		# piso y el jefe tiene que poder taparlo.
		_materials[image] = material
	return _materials[image]
