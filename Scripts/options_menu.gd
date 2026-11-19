class_name OptionsMenu
extends CanvasLayer
## Menú de opciones: dos barras para el volumen de la música y de los efectos, un botón
## Sí/No para la vibración (el GDD pide que la vibración sea configurable) y el botón
## "Saltar tutorial" (o "Mostrar tutorial" si ya se saltó; se guarda en settings.json).
##
## Cómo se usa (lo hace main_menu.gd):
##     var options := OptionsMenu.new()
##     add_child(options)
##     options.closed.connect(...)   # tocaron "Cerrar" (el menú ya guardó y se borra solo)
##
## Al mover una barra el volumen cambia en el momento, para que el jugador escuche cómo queda.
## Se guarda en el disco una sola vez, al cerrar (guardar en cada movimiento del dedo
## escribiría el archivo decenas de veces por segundo).
## Igual que los otros menús, la interfaz se arma por código.

## Tocaron "Cerrar". Cuando se emite, el volumen ya está guardado.
signal closed

const BUTTON_COLOR := Color(1.0, 0.6, 0.12)
const TEXT_DARK := Color(0.18, 0.1, 0.04)
const BORDER_COLOR := Color(0.2, 0.1, 0.04)
## Ancho del panel en la resolución base (720 de ancho).
const PANEL_WIDTH := 620.0
## Diámetro en píxeles de la bolita de las barras. Grande para poder agarrarla con el dedo.
const GRABBER_SIZE := 56
## Color del botón de vibración cuando está apagado.
const OFF_COLOR := Color(0.3, 0.22, 0.16)
const TEXT_LIGHT := Color(1.0, 0.92, 0.8)
## Milisegundos que vibra el celular al activar la vibración (para que se note el cambio).
const VIBRATION_PREVIEW_MS := 40

## Textos de cada barra al lado de su porcentaje, para actualizarlos al moverla.
var _percent_labels := {}
var _tutorial_button: Button


func _init() -> void:
	_build_ui()


## Cierra el menú: guarda el volumen y la vibración, avisa y se borra.
## (save_volumes escribe todo settings.json, así que también guarda la vibración.)
func close() -> void:
	AudioManager.save_volumes()
	closed.emit()
	queue_free()


func _on_slider_changed(value: float, bus_name: StringName) -> void:
	AudioManager.set_volume(bus_name, value / 100.0)
	(_percent_labels[bus_name] as Label).text = "%d %%" % roundi(value)
	# Con los efectos suena un "tic" para que se escuche el volumen nuevo.
	if bus_name == AudioManager.SFX_BUS:
		AudioManager.play_sfx("tick", 0.0)


func _on_vibration_toggled(enabled: bool, button: Button) -> void:
	Settings.set_vibration_enabled(enabled)
	_style_vibration_button(button, enabled)
	AudioManager.play_sfx("tick", 0.0)
	# Al activarla vibra una vez, así el jugador siente el cambio (en la PC no hace nada).
	if enabled:
		Input.vibrate_handheld(VIBRATION_PREVIEW_MS)


## Alterna el tutorial: lo salta (no aparecen más consejos) o lo vuelve a activar
## (aparecen los consejos que todavía no se vieron).
func _on_tutorial_pressed() -> void:
	Tutorial.set_enabled(not Tutorial.is_enabled())
	AudioManager.play_sfx("tick")
	_update_tutorial_button()


func _update_tutorial_button() -> void:
	_tutorial_button.text = "Saltar tutorial" if Tutorial.is_enabled() else "Mostrar tutorial"


# ---------------------------------------------------------------- interfaz

func _build_ui() -> void:
	layer = 3  # por encima de todo lo demás

	# Fondo oscuro que tapa la pantalla: así los toques no llegan a lo que está atrás.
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
	var style := _make_box(Color(0.12, 0.08, 0.05, 0.95), 18)
	style.set_border_width_all(5)
	style.border_color = BORDER_COLOR
	style.set_content_margin_all(36)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	panel.add_child(box)

	var title := _make_label("Opciones", 48, Color(1.0, 0.75, 0.3))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	box.add_child(_build_volume_row("Música", AudioManager.MUSIC_BUS))
	box.add_child(_build_volume_row("Efectos", AudioManager.SFX_BUS))
	box.add_child(_build_vibration_row())

	# Tutorial: botón más discreto que "Cerrar" (borde naranja, sin relleno).
	_tutorial_button = Button.new()
	_tutorial_button.name = "TutorialButton"
	_tutorial_button.focus_mode = Control.FOCUS_NONE
	_tutorial_button.custom_minimum_size = Vector2(0, 80)
	_tutorial_button.add_theme_font_size_override("font_size", 28)
	for state in ["normal", "hover", "pressed"]:
		var outline_box := _make_box(Color(1, 1, 1, 0.12 if state == "pressed" else 0.0), 18)
		outline_box.set_border_width_all(4)
		outline_box.border_color = BUTTON_COLOR
		_tutorial_button.add_theme_stylebox_override(state, outline_box)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		_tutorial_button.add_theme_color_override(color_name, BUTTON_COLOR)
	_tutorial_button.pressed.connect(_on_tutorial_pressed)
	box.add_child(_tutorial_button)
	_update_tutorial_button()

	var close_button := Button.new()
	close_button.name = "CloseButton"
	close_button.text = "Cerrar"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(280, 90)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.add_theme_font_size_override("font_size", 34)
	for state in ["normal", "hover", "pressed"]:
		var color := BUTTON_COLOR
		if state == "hover":
			color = color.lightened(0.15)
		elif state == "pressed":
			color = color.darkened(0.2)
		var button_box := _make_box(color, 18)
		button_box.set_border_width_all(5)
		button_box.border_color = BORDER_COLOR
		close_button.add_theme_stylebox_override(state, button_box)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		close_button.add_theme_color_override(color_name, TEXT_DARK)
	close_button.pressed.connect(close)
	box.add_child(close_button)


## Fila de un volumen: el nombre y el porcentaje arriba, la barra abajo.
func _build_volume_row(text: String, bus_name: StringName) -> Control:
	var row := VBoxContainer.new()
	row.name = "Volume_" + String(bus_name)
	row.add_theme_constant_override("separation", 6)

	var header := HBoxContainer.new()
	row.add_child(header)
	var name_label := _make_label(text, 32, Color(1, 1, 1))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)
	var percent_label := _make_label("", 30, Color(1, 1, 1, 0.85))
	header.add_child(percent_label)
	_percent_labels[bus_name] = percent_label

	var slider := HSlider.new()
	slider.name = "Slider"
	slider.min_value = 0
	slider.max_value = 100
	slider.step = 1
	slider.focus_mode = Control.FOCUS_NONE
	# Sin rueda del mouse: en la PC, al bajar con la rueda se movía la barra sin querer.
	slider.scrollable = false
	slider.custom_minimum_size = Vector2(0, GRABBER_SIZE + 8)
	_style_slider(slider)
	slider.value = roundf(AudioManager.get_volume(bus_name) * 100.0)
	percent_label.text = "%d %%" % roundi(slider.value)
	# Se conecta después de poner el valor inicial, para que no suene el "tic" al abrir.
	slider.value_changed.connect(_on_slider_changed.bind(bus_name))
	row.add_child(slider)
	return row


## Fila de la vibración: el nombre a la izquierda y un botón grande Sí/No a la derecha.
## Es un botón que queda apretado o suelto (toggle_mode): naranja = vibra, marrón = no vibra.
func _build_vibration_row() -> Control:
	var row := HBoxContainer.new()
	row.name = "Vibration"
	var name_label := _make_label("Vibración", 32, Color(1, 1, 1))
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name_label)

	var button := Button.new()
	button.name = "VibrationButton"
	button.toggle_mode = true
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(170, 76)
	button.add_theme_font_size_override("font_size", 30)
	var enabled := Settings.is_vibration_enabled()
	button.button_pressed = enabled
	_style_vibration_button(button, enabled)
	# Se conecta después de poner el estado inicial, para que no vibre ni suene al abrir.
	button.toggled.connect(_on_vibration_toggled.bind(button))
	row.add_child(button)
	return row


## Pinta el botón de vibración según si está activada ("Sí", naranja) o no ("No", marrón).
func _style_vibration_button(button: Button, enabled: bool) -> void:
	button.text = "Sí" if enabled else "No"
	var color := BUTTON_COLOR if enabled else OFF_COLOR
	var font_color := TEXT_DARK if enabled else TEXT_LIGHT
	# Con toggle_mode, el estado "pressed" es el que se ve mientras está activado.
	for state in ["normal", "hover", "pressed", "hover_pressed"]:
		var button_box := _make_box(color.lightened(0.1) if state.begins_with("hover") else color, 18)
		button_box.set_border_width_all(5)
		button_box.border_color = BORDER_COLOR
		button.add_theme_stylebox_override(state, button_box)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(color_name, font_color)


## Barra gruesa con la parte llena en naranja y una bolita grande, fácil de usar con el dedo.
func _style_slider(slider: HSlider) -> void:
	var track := _make_box(Color(0.3, 0.22, 0.16), 10)
	track.content_margin_top = 10
	track.content_margin_bottom = 10
	var filled := _make_box(BUTTON_COLOR, 10)
	filled.content_margin_top = 10
	filled.content_margin_bottom = 10
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", filled)
	slider.add_theme_stylebox_override("grabber_area_highlight", filled)
	var grabber := _make_circle_texture(GRABBER_SIZE, Color(1.0, 0.92, 0.8), BORDER_COLOR)
	slider.add_theme_icon_override("grabber", grabber)
	slider.add_theme_icon_override("grabber_highlight", grabber)


## Dibuja un círculo con borde en una imagen (así no hace falta un archivo para la bolita).
func _make_circle_texture(diameter: int, fill: Color, border: Color) -> ImageTexture:
	var image := Image.create(diameter, diameter, false, Image.FORMAT_RGBA8)
	var radius := diameter * 0.5
	var center := Vector2(radius, radius)
	for y in diameter:
		for x in diameter:
			var distance := Vector2(x + 0.5, y + 0.5).distance_to(center)
			if distance <= radius - 6.0:
				image.set_pixel(x, y, fill)
			elif distance <= radius:
				image.set_pixel(x, y, border)
			else:
				image.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(image)


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 8)
	return label


func _make_box(color: Color, radius: int) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	return box
