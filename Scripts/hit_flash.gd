class_name HitFlash
extends Sprite3D
## Destello del golpe (juice): una imagen que aparece, crece y se desvanece en un instante.
## Va junto con las estrellitas de HitSparks, en el mismo punto.
##
## Cómo se usa (lo hace principal.gd en cada golpe):
##     HitFlash.spawn(parent, posicion, tamaño, es_critico)
##
## Para que cada golpe se vea distinto, el destello se elige al azar entre varias formas y se
## da vuelta al azar. En el crítico, además, sale un anillo que se agranda y un tajo.
## Las imágenes son del "Particle Pack" de Kenney (licencia CC0, ver Assets/FX/Kenney/License.txt),
## blancas: "modulate" las pinta del color que se pida.
##
## Siempre mira a la cámara (billboard) y se dibuja delante de todo. El tamaño se anima con
## pixel_size (metros por píxel de la imagen) y no con "scale", que el billboard puede ignorar.

const FLASH_TEXTURES: Array[Texture2D] = [
	preload("res://Assets/FX/Kenney/star_06.png"),
	preload("res://Assets/FX/Kenney/star_07.png"),
	preload("res://Assets/FX/Kenney/star_08.png"),
	preload("res://Assets/FX/Kenney/star_09.png"),
	preload("res://Assets/FX/Kenney/scorch_01.png"),
	preload("res://Assets/FX/Kenney/scorch_02.png"),
]
const RING_TEXTURE := preload("res://Assets/FX/Kenney/circle_02.png")
const SLASH_TEXTURES: Array[Texture2D] = [
	preload("res://Assets/FX/Kenney/slash_03.png"),
	preload("res://Assets/FX/Kenney/scratch_01.png"),
]

## Amarillo (el del oro) en el golpe normal y naranja en el crítico: se notan sobre la arena
## clara (el blanco y el amarillo pálido se perdían).
const NORMAL_COLOR := Color("ffc93c")
const CRIT_COLOR := Color("f28c1e")


## Crea el destello en "at" (posición global). "size" es la escala (el zoom de la cámara).
static func spawn(parent: Node, at: Vector3, size: float, is_crit: bool) -> void:
	var color := CRIT_COLOR if is_crit else NORMAL_COLOR
	if is_crit:
		_spawn_sprite(parent, at, FLASH_TEXTURES.pick_random(), 1.6 * size, 2.4 * size, 0.22, color)
		_spawn_sprite(parent, at, RING_TEXTURE, 0.5 * size, 1.8 * size, 0.3, color)
		_spawn_sprite(parent, at, SLASH_TEXTURES.pick_random(), 1.3 * size, 1.5 * size, 0.22,
			Color(1, 1, 1))
	else:
		_spawn_sprite(parent, at, FLASH_TEXTURES.pick_random(), 1.0 * size, 1.5 * size, 0.15, color)


## Una imagen que pasa de "start_meters" a "end_meters" de ancho mientras se desvanece,
## en "duration" segundos, y se borra sola.
static func _spawn_sprite(parent: Node, at: Vector3, image: Texture2D, start_meters: float,
		end_meters: float, duration: float, color: Color) -> void:
	var sprite := HitFlash.new()
	sprite.texture = image
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	sprite.shaded = false
	sprite.no_depth_test = true  # delante del enemigo, no adentro
	sprite.modulate = color
	sprite.flip_h = randf() < 0.5
	sprite.flip_v = randf() < 0.5
	var width := float(image.get_width())
	sprite.pixel_size = start_meters / width
	parent.add_child(sprite)
	sprite.global_position = at

	var tween := sprite.create_tween().set_parallel()
	tween.tween_property(sprite, "pixel_size", end_meters / width, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(sprite, "modulate:a", 0.0, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(sprite.queue_free)
