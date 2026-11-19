class_name MainMenu
extends Control
## Menú de inicio: es la primera escena que se abre al lanzar el juego.
##
## Muestra el fondo de la playa, el logo y tres botones:
## - "Iniciar juego": hace un fundido a negro con el cartel "Cargando..." y carga
##   Principal.tscn en segundo plano (ver _on_play_pressed).
## - "Opciones": abre el menú de volumen (OptionsMenu, en options_menu.gd).
## - "Salir": cierra la app (se esconde en plataformas donde no tiene sentido, como la web).
##
## Igual que el menú de prestigio y el minijuego, la interfaz se arma por código
## (son pocos nodos y así se ve todo junto en un solo archivo).
## Los botones funcionan con touch porque Godot convierte cada toque en un clic
## (opción "Emulate Mouse From Touch", activada por defecto en el proyecto).

## Escena que se carga al tocar "Iniciar juego".
@export_file("*.tscn") var game_scene := "res://Escenas/Principal.tscn"
## Segundos del fundido a negro antes de cambiar de escena.
@export var fade_time := 0.4

const LOGO_TEXTURE := preload("res://Assets/UI/title_logo.png")
const BACKGROUND_TEXTURE := preload("res://Assets/UI/menu_background.png")

## Colores sacados del logo (naranja y marrón oscuro del borde).
const PLAY_COLOR := Color(1.0, 0.6, 0.12)
const OPTIONS_COLOR := Color(1.0, 0.8, 0.4)
const QUIT_COLOR := Color(0.32, 0.2, 0.12)
const TEXT_DARK := Color(0.18, 0.1, 0.04)
const TEXT_LIGHT := Color(1.0, 0.92, 0.8)
## Punto del fondo (de 0 a 1, de izquierda a derecha) que queda en el centro de la
## pantalla. fondo.png es horizontal y el celular está en vertical, así que solo entra
## una franja: 0,64 centra al pollito y sus guantes.
const BACKGROUND_FOCUS_X := 0.64

var _background: TextureRect
var _logo: TextureRect
var _fade: ColorRect
## Cartel "Cargando..." que aparece sobre el negro del fundido.
var _loading_box: VBoxContainer
var _loading_label: Label
## Menú de opciones abierto, o null si está cerrado.
var _options: OptionsMenu
## True mientras se hace el fundido, para que un doble toque no cargue dos veces.
var _leaving := false
## True mientras se espera que termine de cargar la escena del juego.
var _loading := false
## Segundos desde que empezó la carga (para animar los puntitos de "Cargando...").
var _loading_time := 0.0


func _ready() -> void:
	_build_ui()
	resized.connect(_fit_background)
	_fit_background()
	_animate_logo()
	AudioManager.play_music("battle")


## Android: el botón "atrás" del celular cierra las opciones si están abiertas;
## si no, cierra el juego.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_instance_valid(_options):
			_options.close()
		else:
			_on_quit_pressed()


## Empieza a cargar el juego en segundo plano (otro hilo) mientras la pantalla funde a
## negro y aparece "Cargando...". Cuando termina, _process cambia de escena.
## Por qué: la primera vez que se abre el juego Godot compila los shaders (los programas
## que dibujan cada material) y tarda unos segundos; sin el cartel parecía que se colgaba.
## Las veces siguientes los lee de una caché (user://shader_cache) y es mucho más rápido.
func _on_play_pressed() -> void:
	if _leaving:
		return
	_leaving = true
	AudioManager.play_sfx("tick")
	if ResourceLoader.load_threaded_request(game_scene) != OK:
		# Si no se pudo pedir la carga en segundo plano, se carga de la forma simple.
		push_warning("No se pudo cargar en segundo plano, se carga directo.")
		get_tree().change_scene_to_file(game_scene)
		return
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP  # ya no se pueden tocar los botones
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, fade_time)
	tween.tween_callback(_show_loading)


func _show_loading() -> void:
	_loading_box.visible = true
	_loading = true


## Mientras carga: anima los puntitos y, cuando la escena está lista, cambia a ella.
func _process(delta: float) -> void:
	if not _loading:
		return
	_loading_time += delta
	_loading_label.text = "Cargando" + ".".repeat(1 + int(_loading_time * 2.5) % 3)
	match ResourceLoader.load_threaded_get_status(game_scene):
		ResourceLoader.THREAD_LOAD_LOADED:
			_loading = false
			# Se espera un cuadro para que el cartel llegue a dibujarse con su texto final:
			# si los shaders tardan en compilarse, es lo que queda en pantalla mientras tanto.
			await get_tree().process_frame
			var scene := ResourceLoader.load_threaded_get(game_scene) as PackedScene
			get_tree().change_scene_to_packed(scene)
		ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
			_loading = false
			push_warning("Falló la carga en segundo plano, se carga directo.")
			get_tree().change_scene_to_file(game_scene)


func _on_options_pressed() -> void:
	if _leaving or is_instance_valid(_options):
		return
	AudioManager.play_sfx("tick")
	_options = OptionsMenu.new()
	add_child(_options)


func _on_quit_pressed() -> void:
	if _leaving:
		return
	_leaving = true
	get_tree().quit()


# ---------------------------------------------------------------- interfaz

func _build_ui() -> void:
	# Fondo: la imagen de la playa, oscurecida un poco para que se lean los botones.
	var clip := Control.new()
	clip.name = "BackgroundClip"
	clip.clip_contents = true
	clip.set_anchors_preset(Control.PRESET_FULL_RECT)
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)

	_background = TextureRect.new()
	_background.name = "Background"
	_background.texture = BACKGROUND_TEXTURE
	_background.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_background.stretch_mode = TextureRect.STRETCH_SCALE
	_background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip.add_child(_background)

	var shade := ColorRect.new()
	shade.name = "Shade"
	shade.color = Color(0, 0, 0, 0.25)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(shade)

	# Columna con el logo arriba y los botones abajo.
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_right"]:
		margin.add_theme_constant_override(side, 60)
	margin.add_theme_constant_override("margin_top", 120)
	margin.add_theme_constant_override("margin_bottom", 70)
	add_child(margin)

	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation", 28)
	margin.add_child(column)

	_logo = TextureRect.new()
	_logo.name = "Logo"
	_logo.texture = LOGO_TEXTURE
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.custom_minimum_size = Vector2(0, 420)
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(_logo)

	# Espacio flexible: empuja los botones hacia abajo, donde llega el pulgar.
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(spacer)

	var play_button := _make_button("Iniciar juego", PLAY_COLOR, TEXT_DARK, 44)
	play_button.name = "PlayButton"
	play_button.custom_minimum_size = Vector2(0, 120)
	play_button.pressed.connect(_on_play_pressed)
	column.add_child(play_button)

	var options_button := _make_button("Opciones", OPTIONS_COLOR, TEXT_DARK, 36)
	options_button.name = "OptionsButton"
	options_button.custom_minimum_size = Vector2(0, 96)
	options_button.pressed.connect(_on_options_pressed)
	column.add_child(options_button)

	var quit_button := _make_button("Salir", QUIT_COLOR, TEXT_LIGHT, 34)
	quit_button.name = "QuitButton"
	quit_button.custom_minimum_size = Vector2(320, 90)
	quit_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	quit_button.pressed.connect(_on_quit_pressed)
	# En la web no se puede cerrar la pestaña desde el juego, así que no se muestra.
	quit_button.visible = not OS.has_feature("web")
	column.add_child(quit_button)

	# Rectángulo negro para el fundido al empezar; transparente y sin bloquear toques.
	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(0, 0, 0, 0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)

	# Cartel de carga: va encima del negro y solo se muestra después del fundido.
	_loading_box = VBoxContainer.new()
	_loading_box.name = "Loading"
	_loading_box.visible = false
	_loading_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_loading_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loading_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_loading_box.add_theme_constant_override("separation", 16)
	add_child(_loading_box)

	_loading_label = _make_loading_label("Cargando.", 52, PLAY_COLOR)
	_loading_box.add_child(_loading_label)
	_loading_box.add_child(_make_loading_label("La primera vez puede tardar unos segundos", 24,
		Color(TEXT_LIGHT, 0.7)))


## Escala el fondo para que cubra todo el alto y lo corre de lado para que se vea
## la parte de BACKGROUND_FOCUS_X. Se llama de nuevo si cambia el tamaño de la pantalla.
func _fit_background() -> void:
	var texture_size := BACKGROUND_TEXTURE.get_size()
	var scale_factor := maxf(size.y / texture_size.y, size.x / texture_size.x)
	var drawn_size := texture_size * scale_factor
	var x := size.x * 0.5 - drawn_size.x * BACKGROUND_FOCUS_X
	# Que nunca quede un borde vacío a los costados.
	x = clampf(x, size.x - drawn_size.x, 0.0)
	_background.position = Vector2(x, (size.y - drawn_size.y) * 0.5)
	_background.size = drawn_size


## El logo "respira" (crece y se achica un poco) para que el menú no se vea quieto.
func _animate_logo() -> void:
	# Se espera un cuadro para que el contenedor le dé su tamaño final al logo
	# y así el centro del escalado quede en el medio.
	await get_tree().process_frame
	_logo.pivot_offset = _logo.size * 0.5
	var tween := create_tween().set_loops()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_logo, "scale", Vector2(1.04, 1.04), 1.2)
	tween.tween_property(_logo, "scale", Vector2.ONE, 1.2)


func _make_button(text: String, color: Color, font_color: Color, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_stylebox_override("normal", _make_box(color))
	button.add_theme_stylebox_override("hover", _make_box(color.lightened(0.15)))
	button.add_theme_stylebox_override("pressed", _make_box(color.darkened(0.2)))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(color_name, font_color)
	return button


func _make_loading_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label


## Caja redondeada con un borde marrón oscuro, como el contorno del logo.
func _make_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(18)
	box.set_border_width_all(5)
	box.border_color = Color(0.2, 0.1, 0.04)
	return box
