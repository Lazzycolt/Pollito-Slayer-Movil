class_name DailyWheel
extends CanvasLayer
## Pantalla de la ruleta diaria (pestaña Minijuegos): la rueda con los premios, una flecha
## arriba que marca el premio, y los botones "Girar gratis", "Girar otra vez" (con video,
## opcional) y "Cerrar".
##
## Cómo se usa (lo hace principal.gd):
##     var wheel := DailyWheel.new()
##     add_child(wheel)
##     wheel.spin_requested.connect(...)   # tocaron girar (with_ad = true si es la del video)
##     wheel.closed.connect(...)           # tocaron "Cerrar"
##     wheel.set_prizes(textos)            # el texto de cada porción ("+1.5K", "+1"...)
##     wheel.refresh(gratis, con_video, video_cargado)
##     await wheel.spin_to(indice)         # gira y frena en esa porción
##
## Como el menú de prestigio, no decide nada: el premio lo elige y lo da principal.gd con
## DailyRewards (Scripts/daily_rewards.gd); esta pantalla solo lo muestra girando.
## La interfaz se arma por código, con los estilos del Theme del proyecto
## (Assets/UI/game_theme.tres) y los colores de la paleta del juego.

## Tocaron "Girar". "with_ad" es true en la tirada extra (la del video).
signal spin_requested(with_ad: bool)
## Tocaron "Cerrar" (o el botón atrás del celular).
signal closed

const COIN_ICON := preload("res://Assets/UI/Icons/coin.svg")
const GEM_ICON := preload("res://Assets/UI/Icons/gem.svg")
const ENERGY_ICON := preload("res://Assets/UI/Icons/energy.svg")
const PLAY_ICON := preload("res://Assets/UI/Icons/play.svg")

## Colores de la paleta del juego (los mismos del HUD y de los íconos).
const COLOR_DARK := Color("1e1a17")
const COLOR_ORANGE := Color("f28c1e")
const COLOR_YELLOW := Color("ffc93c")
const COLOR_SAND := Color("f6e7c8")
const COLOR_GEM := Color("2bb3b1")
const COLOR_RED := Color("e5484d")
const COLOR_WHITE := Color(1, 1, 1)

## Ancho del panel y diámetro de la rueda (resolución base 720 x 1280).
const PANEL_WIDTH := 660.0
const WHEEL_SIZE := 480.0
## Segundos que tarda en frenar y vueltas completas que da antes.
const SPIN_TIME := 4.0
const SPIN_TURNS := 5

var _disc: WheelDisc
var _result_label: Label
var _info_label: Label
var _spin_button: Button
var _ad_button: Button
var _close_button: Button
var _spinning := false
## Porción que está debajo de la flecha (para el "tic" al pasar de una a otra).
var _last_slot := 0


## La interfaz se arma al crear la pantalla (y no en _ready) para que refresh() funcione
## aunque se llame antes de agregarla a la escena.
func _init() -> void:
	_build_ui()


func _process(_delta: float) -> void:
	if not _spinning:
		return
	# "Tic" cada vez que pasa una porción por debajo de la flecha (como una ruleta de verdad).
	var slot := _slot_under_pointer()
	if slot != _last_slot:
		_last_slot = slot
		AudioManager.play_sfx("tick", 0.05, -6.0)


## Textos de cada porción (en el orden de DailyRewards.WHEEL_PRIZES). principal.gd los arma
## con el oro de la fase actual, así la rueda muestra lo que se gana de verdad.
func set_prizes(texts: Array) -> void:
	_disc.texts = texts
	_disc.queue_redraw()


## Estado de los botones. "can_free": hay tirada gratis hoy. "can_ad": ya se usó la gratis y
## queda la del video. "ad_ready": hay un video cargado (en el celular puede tardar).
func refresh(can_free: bool, can_ad: bool, ad_ready: bool) -> void:
	_spin_button.visible = can_free or not can_ad
	_spin_button.disabled = not can_free or _spinning
	_spin_button.text = "Girar gratis" if can_free else "Mañana hay otra tirada"
	_ad_button.visible = can_ad
	_ad_button.disabled = not ad_ready or _spinning
	_ad_button.text = "Girar otra vez (video)" if ad_ready else "Cargando video..."
	_close_button.disabled = _spinning
	if _spinning:
		return
	if can_free:
		_info_label.text = "Una tirada gratis por día. El oro crece con la fase."
	elif can_ad:
		_info_label.text = "Opcional: mirá un video para girar una vez más."
	else:
		var seconds := ceili(DailyRewards.seconds_to_tomorrow())
		_info_label.text = "Próxima tirada gratis en %d:%02d:%02d" \
			% [floori(seconds / 3600.0), floori(seconds / 60.0) % 60, seconds % 60]


func is_spinning() -> bool:
	return _spinning


## Gira la rueda y la frena con la porción "index" debajo de la flecha. Termina cuando la
## rueda se detiene (se espera con await).
func spin_to(index: int) -> void:
	_spinning = true
	_result_label.text = "¡Suerte!"
	_info_label.text = ""
	_spin_button.disabled = true
	_ad_button.disabled = true
	_close_button.disabled = true

	# La porción "i" está centrada a i × (360 / n) grados de la flecha, en el sentido de las
	# agujas del reloj: para traerla arriba se gira la rueda esa cantidad para atrás.
	# Un poco de desvío al azar para que no frene siempre justo en el medio.
	var slice := TAU / DailyRewards.WHEEL_PRIZES.size()
	var jitter := randf_range(-0.35, 0.35) * slice
	var base := ceilf(_disc.rotation / TAU) * TAU
	var target := base + SPIN_TURNS * TAU - index * slice + jitter
	var tween := create_tween()
	tween.tween_property(_disc, "rotation", target, SPIN_TIME) \
		.set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
	await tween.finished
	_disc.rotation = fposmod(_disc.rotation, TAU)  # para que el número no crezca sin fin
	_spinning = false


## Muestra lo que se ganó, con un "pop" del texto.
func show_result(text: String, color: Color) -> void:
	_result_label.text = text
	_result_label.add_theme_color_override("font_color", color)
	_result_label.pivot_offset = _result_label.size * 0.5
	var tween := _result_label.create_tween()
	_result_label.scale = Vector2(1.4, 1.4)
	tween.tween_property(_result_label, "scale", Vector2.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Botón "atrás" del celular: cierra, salvo mientras gira.
func go_back() -> void:
	if not _spinning:
		closed.emit()


func _slot_under_pointer() -> int:
	var count := DailyRewards.WHEEL_PRIZES.size()
	var slice := TAU / count
	return posmod(roundi(-_disc.rotation / slice), count)


# ---------------------------------------------------------------- interfaz

func _build_ui() -> void:
	layer = 2  # por encima del HUD del juego

	# Fondo oscuro que tapa toda la pantalla: así los toques no llegan al combate.
	var background := ColorRect.new()
	background.name = "Background"
	background.color = Color(0, 0, 0, 0.6)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_child(center)

	var panel := PanelContainer.new()
	panel.name = "Panel"
	panel.custom_minimum_size = Vector2(PANEL_WIDTH, 0)
	panel.theme_type_variation = &"MenuPanel"
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 14)
	panel.add_child(box)

	var title := _make_label("Ruleta diaria", 52, &"TitleLabel")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	# La rueda va en un Control común (no un contenedor) para poder girarla libremente.
	# La flecha queda fija arriba, un poco metida sobre el borde.
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(WHEEL_SIZE, WHEEL_SIZE + 24.0)
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(holder)

	_disc = WheelDisc.new()
	_disc.position = Vector2(0, 24.0)
	_disc.size = Vector2(WHEEL_SIZE, WHEEL_SIZE)
	_disc.pivot_offset = _disc.size * 0.5
	_disc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(_disc)

	var pointer := WheelPointer.new()
	pointer.position = Vector2(WHEEL_SIZE * 0.5 - 30.0, 0.0)
	pointer.size = Vector2(60.0, 64.0)
	pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(pointer)

	_result_label = _make_label("¡Probá tu suerte!", 38, &"TitleLabel")
	_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_result_label)

	_info_label = _make_label("", 22, &"MutedLabel")
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_info_label)

	_spin_button = _make_button("Girar gratis", &"BuyButton", 32)
	_spin_button.name = "SpinButton"
	_spin_button.custom_minimum_size = Vector2(0, 96)
	_spin_button.pressed.connect(func() -> void: spin_requested.emit(false))
	box.add_child(_spin_button)

	# Tirada extra con video: violeta y con el "play", como los otros videos del juego,
	# para que se note que es un anuncio y que es opcional.
	_ad_button = _make_button("Girar otra vez (video)", &"AdButton", 30)
	_ad_button.name = "AdSpinButton"
	_ad_button.custom_minimum_size = Vector2(0, 96)
	_ad_button.icon = PLAY_ICON
	_ad_button.expand_icon = true
	_ad_button.add_theme_constant_override("icon_max_width", 36)
	_ad_button.pressed.connect(func() -> void: spin_requested.emit(true))
	box.add_child(_ad_button)

	_close_button = _make_button("Cerrar", &"SecondaryButton", 28)
	_close_button.name = "CloseButton"
	_close_button.custom_minimum_size = Vector2(260, 80)
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_close_button.pressed.connect(func() -> void: closed.emit())
	box.add_child(_close_button)


func _make_button(text: String, variation: StringName, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.theme_type_variation = variation
	button.add_theme_font_size_override("font_size", font_size)
	return button


func _make_label(text: String, font_size: int, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.theme_type_variation = variation
	label.add_theme_font_size_override("font_size", font_size)
	return label


# ---------------------------------------------------------------- dibujo

## La rueda: porciones de colores con el ícono y la cantidad de cada premio, separadas por
## líneas oscuras, con borde grueso y un botón blanco en el medio (como el ícono wheel.svg).
## Colores: oro naranja (el premio gordo de oro, rojo), energía arena y gemas en su color.
class WheelDisc extends Control:
	var texts: Array = []

	func _draw() -> void:
		var prizes := DailyRewards.WHEEL_PRIZES
		var count := prizes.size()
		var slice := TAU / count
		var center := size * 0.5
		var radius := size.x * 0.5 - 6.0
		var font := get_theme_font(&"font", &"OutlinedLabel")

		for i in count:
			# La porción "i" está centrada en i × slice desde arriba, en el sentido del reloj.
			var mid := -PI / 2.0 + i * slice
			var points := PackedVector2Array([center])
			for step in 17:
				var angle := mid - slice / 2.0 + slice * step / 16.0
				points.append(center + Vector2(cos(angle), sin(angle)) * radius)
			draw_colored_polygon(points, _slice_color(prizes[i]))

		# Líneas entre porciones y borde.
		for i in count:
			var angle := -PI / 2.0 + (i - 0.5) * slice
			draw_line(center, center + Vector2(cos(angle), sin(angle)) * radius, DailyWheel.COLOR_DARK, 4.0)
		draw_arc(center, radius, 0.0, TAU, 96, DailyWheel.COLOR_DARK, 10.0, true)

		# Ícono y cantidad de cada premio, "parados" mirando hacia el borde.
		for i in count:
			var angle := i * slice
			draw_set_transform(center, angle, Vector2.ONE)
			var icon := _slice_icon(prizes[i])
			var icon_size := 62.0
			draw_texture_rect(icon, Rect2(-icon_size / 2.0, -radius * 0.86, icon_size, icon_size), false)
			var text: String = texts[i] if i < texts.size() else ""
			var font_size := 30 if text.length() <= 5 else 24
			var text_pos := Vector2(-80.0, -radius * 0.38)
			draw_string_outline(font, text_pos, text, HORIZONTAL_ALIGNMENT_CENTER, 160.0, font_size,
				8, DailyWheel.COLOR_DARK)
			draw_string(font, text_pos, text, HORIZONTAL_ALIGNMENT_CENTER, 160.0, font_size,
				DailyWheel.COLOR_WHITE)
		draw_set_transform(Vector2.ZERO)

		# Centro: botón blanco con borde oscuro.
		draw_circle(center, 34.0, DailyWheel.COLOR_DARK)
		draw_circle(center, 28.0, DailyWheel.COLOR_WHITE)
		draw_circle(center, 10.0, DailyWheel.COLOR_YELLOW)

	func _slice_color(prize: Dictionary) -> Color:
		match prize.type:
			"gems":
				return DailyWheel.COLOR_GEM
			"energy":
				return DailyWheel.COLOR_SAND
		# El premio de oro más grande va en rojo, para que se vea que es "el gordo".
		return DailyWheel.COLOR_RED if int(prize.amount) >= 150 else DailyWheel.COLOR_ORANGE

	func _slice_icon(prize: Dictionary) -> Texture2D:
		match prize.type:
			"gems":
				return DailyWheel.GEM_ICON
			"energy":
				return DailyWheel.ENERGY_ICON
		return DailyWheel.COIN_ICON


## Flecha fija arriba de la rueda: triángulo blanco con borde oscuro que apunta hacia abajo.
class WheelPointer extends Control:
	func _draw() -> void:
		var outer := PackedVector2Array([Vector2(0, 0), Vector2(size.x, 0), Vector2(size.x * 0.5, size.y)])
		draw_colored_polygon(outer, DailyWheel.COLOR_DARK)
		var inner := PackedVector2Array([Vector2(7, 5), Vector2(size.x - 7, 5), Vector2(size.x * 0.5, size.y - 12)])
		draw_colored_polygon(inner, DailyWheel.COLOR_WHITE)
