class_name PauseMenu
extends CanvasLayer
## Menú de pausa: se abre con el botón "Menú" de arriba a la derecha durante el combate
## (o con el botón "atrás" del celular).
##
## Tiene tres botones:
## - "Continuar": cierra la pausa y sigue la pelea donde estaba.
## - "Opciones": abre el mismo menú de volumen que el menú de inicio (OptionsMenu).
## - "Salir al menú": avisa a principal.gd, que guarda la partida y vuelve al menú de inicio.
##
## Cómo se usa (lo hace principal.gd):
##     var menu := PauseMenu.new()
##     add_child(menu)
##     menu.resume_requested.connect(...)
##     menu.main_menu_requested.connect(...)
##
## Como el menú de prestigio, no decide nada: solo avisa con señales.
## Mientras está abierto, principal.gd considera el combate en pausa (is_combat_paused).

## Tocaron "Continuar" (o el botón atrás con la pausa abierta).
signal resume_requested
## Tocaron "Salir al menú".
signal main_menu_requested

const RESUME_COLOR := Color(1.0, 0.6, 0.12)
const OPTIONS_COLOR := Color(1.0, 0.8, 0.4)
const EXIT_COLOR := Color(0.32, 0.2, 0.12)
const TEXT_DARK := Color(0.18, 0.1, 0.04)
const TEXT_LIGHT := Color(1.0, 0.92, 0.8)
const BORDER_COLOR := Color(0.2, 0.1, 0.04)
## Ancho del panel en la resolución base (720 de ancho).
const PANEL_WIDTH := 560.0

## Menú de opciones abierto encima de la pausa, o null.
var _options: OptionsMenu


func _init() -> void:
	_build_ui()


## Botón "atrás" del celular: si las opciones están abiertas las cierra; si no, sigue el juego.
## (Lo llama principal.gd, que es quien recibe la notificación.)
func go_back() -> void:
	if is_instance_valid(_options):
		_options.close()
	else:
		resume_requested.emit()


func _on_options_pressed() -> void:
	if is_instance_valid(_options):
		return
	AudioManager.play_sfx("tick")
	_options = OptionsMenu.new()
	add_child(_options)


# ---------------------------------------------------------------- interfaz

func _build_ui() -> void:
	layer = 2  # por encima del HUD (las opciones usan la capa 3, quedan encima de esto)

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
	var style := _make_box(Color(0.12, 0.08, 0.05, 0.95))
	style.set_content_margin_all(36)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	panel.add_child(box)

	var title := Label.new()
	title.text = "Pausa"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 48)
	title.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("outline_size", 8)
	box.add_child(title)

	var resume_button := _make_button("Continuar", RESUME_COLOR, TEXT_DARK, 40, 110)
	resume_button.name = "ResumeButton"
	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	box.add_child(resume_button)

	var options_button := _make_button("Opciones", OPTIONS_COLOR, TEXT_DARK, 34, 92)
	options_button.name = "OptionsButton"
	options_button.pressed.connect(_on_options_pressed)
	box.add_child(options_button)

	var exit_button := _make_button("Salir al menú", EXIT_COLOR, TEXT_LIGHT, 32, 88)
	exit_button.name = "MainMenuButton"
	exit_button.pressed.connect(func() -> void: main_menu_requested.emit())
	box.add_child(exit_button)

	# Aviso para que el jugador sepa que no pierde nada al salir.
	var note := Label.new()
	note.text = "La partida se guarda al salir."
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 20)
	note.add_theme_color_override("font_color", Color(1, 1, 1, 0.7))
	box.add_child(note)


func _make_button(text: String, color: Color, font_color: Color, font_size: int,
		height: float) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, height)
	button.add_theme_font_size_override("font_size", font_size)
	button.add_theme_stylebox_override("normal", _make_box(color))
	button.add_theme_stylebox_override("hover", _make_box(color.lightened(0.15)))
	button.add_theme_stylebox_override("pressed", _make_box(color.darkened(0.2)))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		button.add_theme_color_override(color_name, font_color)
	return button


## Caja redondeada con borde marrón oscuro, como el contorno del logo.
func _make_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(18)
	box.set_border_width_all(5)
	box.border_color = BORDER_COLOR
	return box
