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

## Panel, botones y textos salen del Theme del proyecto (Assets/UI/game_theme.tres), con
## los mismos estilos que el HUD y el menú de inicio.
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
	panel.theme_type_variation = &"MenuPanel"
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 22)
	panel.add_child(box)

	box.add_child(_make_label("Pausa", 56, &"TitleLabel"))

	var resume_button := _make_button("Continuar", &"BuyButton", 40, 110)
	resume_button.name = "ResumeButton"
	resume_button.pressed.connect(func() -> void: resume_requested.emit())
	box.add_child(resume_button)

	var options_button := _make_button("Opciones", &"SecondaryButton", 34, 92)
	options_button.name = "OptionsButton"
	options_button.pressed.connect(_on_options_pressed)
	box.add_child(options_button)

	var exit_button := _make_button("Salir al menú", &"DarkButton", 32, 88)
	exit_button.name = "MainMenuButton"
	exit_button.pressed.connect(func() -> void: main_menu_requested.emit())
	box.add_child(exit_button)

	# Aviso para que el jugador sepa que no pierde nada al salir.
	box.add_child(_make_label("La partida se guarda al salir.", 22, &"MutedLabel"))


## Botón con el estilo de la variación del Theme ("variation"); el tamaño va acá.
func _make_button(text: String, variation: StringName, font_size: int,
		height: float) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(0, height)
	button.theme_type_variation = variation
	button.add_theme_font_size_override("font_size", font_size)
	return button


## Texto centrado; el color y la fuente salen de la variación del Theme.
func _make_label(text: String, font_size: int, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.theme_type_variation = variation
	label.add_theme_font_size_override("font_size", font_size)
	return label
