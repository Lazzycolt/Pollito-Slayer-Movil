extends Node
## Autoload "AdManager": muestra los videos con recompensa (monetización, NOTAS 10/10 y 11/10).
##
## Todo el juego pide los videos acá, igual que los sonidos se piden a AudioManager:
##     var rewarded: bool = await AdManager.show_rewarded("gold")
##     if rewarded:
##         ...dar el premio...
## show_rewarded() espera a que el video termine y devuelve true si el jugador lo vio
## completo (le corresponde el premio) o false si lo cerró antes o no se pudo mostrar.
##
## Este script no sabe qué premio da cada video ni cuándo se puede volver a ver (cooldown):
## eso lo decide quien lo llama (principal.gd). Así, cuando se integre el plugin de AdMob,
## solo cambia el interior de este archivo y el resto del juego queda igual.
##
## Por ahora no hay plugin: se muestra un "anuncio de prueba" (pantalla oscura con una
## cuenta regresiva) que sirve para probar todo el flujo en la PC y en el celular.
## Se puede cerrar antes de tiempo con "Cerrar", y en ese caso no hay premio (igual que un
## video real de AdMob que se cierra sin terminar).
##
## Monetización ética (NOTAS 11/10): los videos son siempre opcionales, solo se muestran
## cuando el jugador toca un botón y nunca aparecen solos.

## Segundos que dura el anuncio de prueba.
const MOCK_AD_SECONDS := 3.0
const BORDER_COLOR := Color(0.2, 0.1, 0.04)
const CLOSE_COLOR := Color(0.32, 0.2, 0.12)
const TEXT_LIGHT := Color(1.0, 0.92, 0.8)

## True mientras se está mostrando un video (el combate queda en pausa).
var _showing := false
## True si el jugador tocó "Cerrar" en el anuncio de prueba antes de que terminara.
var _mock_closed_early := false


## True mientras hay un video en pantalla. principal.gd lo usa para pausar el combate.
func is_showing() -> bool:
	return _showing


## Muestra un video con recompensa. "placement" dice para qué es ("gold", "energy"...):
## hoy solo se muestra en el anuncio de prueba, y con AdMob sirve para las estadísticas.
## Devuelve true si el jugador vio el video completo.
func show_rewarded(placement: String) -> bool:
	if _showing:
		return false  # ya hay un video abierto: no se abre otro encima
	_showing = true
	var rewarded: bool = await _show_mock_ad(placement)
	_showing = false
	return rewarded


# ---------------------------------------------------------------- anuncio de prueba

## Pantalla de "anuncio" provisoria: tapa todo, cuenta MOCK_AD_SECONDS y se cierra sola.
func _show_mock_ad(placement: String) -> bool:
	_mock_closed_early = false
	var overlay := CanvasLayer.new()
	overlay.layer = 10  # por encima del HUD, de la pausa y de las opciones
	add_child(overlay)

	# Fondo que tapa toda la pantalla: así los toques no llegan al combate.
	var background := ColorRect.new()
	background.color = Color(0.05, 0.03, 0.02, 0.96)
	background.set_anchors_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	background.add_child(center)

	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(560, 0)
	box.add_theme_constant_override("separation", 28)
	center.add_child(box)

	var title := _make_label("Anuncio de prueba", 48, Color(1.0, 0.75, 0.3))
	box.add_child(title)
	box.add_child(_make_label("Acá va a ir el video de AdMob\n(premio: %s)" % placement,
		26, Color(1, 1, 1, 0.8)))
	var countdown := _make_label("", 64, TEXT_LIGHT)
	box.add_child(countdown)

	var close_button := Button.new()
	close_button.text = "Cerrar (sin premio)"
	close_button.focus_mode = Control.FOCUS_NONE
	close_button.custom_minimum_size = Vector2(0, 88)
	close_button.add_theme_font_size_override("font_size", 30)
	close_button.add_theme_stylebox_override("normal", _make_box(CLOSE_COLOR))
	close_button.add_theme_stylebox_override("hover", _make_box(CLOSE_COLOR.lightened(0.15)))
	close_button.add_theme_stylebox_override("pressed", _make_box(CLOSE_COLOR.darkened(0.2)))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		close_button.add_theme_color_override(color_name, TEXT_LIGHT)
	close_button.pressed.connect(func() -> void: _mock_closed_early = true)
	box.add_child(close_button)

	# Cuenta regresiva frame a frame (se corta si tocan "Cerrar").
	var time_left := MOCK_AD_SECONDS
	while time_left > 0.0 and not _mock_closed_early:
		countdown.text = str(ceili(time_left))
		await get_tree().process_frame
		time_left -= get_process_delta_time()

	overlay.queue_free()
	return not _mock_closed_early


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 8)
	return label


## Caja redondeada con borde marrón oscuro (mismo estilo que los menús).
func _make_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(18)
	box.set_border_width_all(5)
	box.border_color = BORDER_COLOR
	return box
