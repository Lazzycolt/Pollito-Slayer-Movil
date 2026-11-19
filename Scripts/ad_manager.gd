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
## eso lo decide quien lo llama (principal.gd).
##
## Dos modos, según dónde corre el juego:
## - En el celular (Android con el plugin de AdMob de Poing Studios, addons/admob): videos
##   reales de AdMob. Ciclo: inicializar el SDK una vez -> cargar un video de antemano (tarda
##   unos segundos y necesita internet) -> mostrarlo cuando el jugador toca el botón ->
##   AdMob avisa si se ganó el premio -> al cerrarse se libera (destroy) y se carga el próximo.
##   Si no hay video cargado (sin internet, o AdMob no tiene anuncios), is_ready() da false
##   y se reintenta la carga cada RETRY_SECONDS.
## - En la PC o el editor: un "anuncio de prueba" propio (pantalla oscura con cuenta
##   regresiva y botón "Cerrar (sin premio)") para probar todo sin celular.
##
## Por ahora se usan los IDs de prueba de Google (App ID en Configuración del proyecto >
## Admob, y REWARDED_UNIT_ID acá): muestran anuncios marcados "Test Ad" y no pagan nada.
## No hay que usar IDs reales mientras se desarrolla: tocar tus propios anuncios cuenta
## como fraude y Google puede suspender la cuenta.
##
## Monetización ética (NOTAS 11/10): los videos son siempre opcionales, solo se muestran
## cuando el jugador toca un botón y nunca aparecen solos.

## ID del bloque de anuncios (Ad Unit ID) de video con recompensa. Este es el de PRUEBA de
## Google para Android; para cobrar de verdad se reemplaza por el de tu cuenta de AdMob.
const REWARDED_UNIT_ID := "ca-app-pub-3940256099942544/5224354917"
## Segundos de espera para volver a intentar cargar un video si falló (por ejemplo, sin internet).
const RETRY_SECONDS := 30.0
## Segundos que dura el anuncio de prueba (solo en la PC).
const MOCK_AD_SECONDS := 3.0
const BORDER_COLOR := Color(0.2, 0.1, 0.04)
const CLOSE_COLOR := Color(0.32, 0.2, 0.12)
const TEXT_LIGHT := Color(1.0, 0.92, 0.8)

## Avisa que terminó el video real (se cerró o falló al mostrarse).
signal _admob_ad_closed

## True mientras se está mostrando un video (el combate queda en pausa).
var _showing := false
## True si el jugador tocó "Cerrar" en el anuncio de prueba antes de que terminara.
var _mock_closed_early := false

## Video de AdMob ya cargado y listo para mostrar (null si no hay).
var _rewarded_ad: RewardedAd = null
## True mientras se está pidiendo un video a AdMob (para no pedir dos a la vez).
var _loading := false
## True si AdMob avisó que el jugador se ganó el premio del video actual.
var _earned_reward := false


func _ready() -> void:
	if not _uses_admob():
		return
	# Se inicializa una sola vez al arrancar la app y, cuando termina, se carga el primer video.
	var on_init := OnInitializationCompleteListener.new()
	on_init.on_initialization_complete = func(_status: InitializationStatus) -> void:
		_load_rewarded_ad()
	MobileAds.initialize(on_init)


## True mientras hay un video en pantalla. principal.gd lo usa para pausar el combate.
func is_showing() -> bool:
	return _showing


## True si hay un video listo para mostrar. En la PC siempre (anuncio de prueba).
func is_ready() -> bool:
	if not _uses_admob():
		return true
	return _rewarded_ad != null


## Muestra un video con recompensa. "placement" dice para qué es ("gold", "energy"...):
## en la PC se muestra en el anuncio de prueba.
## Devuelve true si el jugador vio el video completo.
func show_rewarded(placement: String) -> bool:
	if _showing or not is_ready():
		return false  # ya hay un video abierto, o no hay ninguno cargado
	_showing = true
	var rewarded: bool
	if _uses_admob():
		rewarded = await _show_admob_ad()
	else:
		rewarded = await _show_mock_ad(placement)
	_showing = false
	return rewarded


## True si corre en Android y el plugin de AdMob está en el APK (necesita "Use Gradle Build").
func _uses_admob() -> bool:
	return OS.get_name() == "Android" and Engine.has_singleton("PoingGodotAdMob")


# ---------------------------------------------------------------- AdMob (celular)

## Pide un video a AdMob. Si falla, se reintenta solo después de RETRY_SECONDS.
func _load_rewarded_ad() -> void:
	if _loading or _rewarded_ad != null:
		return
	_loading = true
	var callback := RewardedAdLoadCallback.new()
	callback.on_ad_loaded = func(ad: RewardedAd) -> void:
		_loading = false
		_rewarded_ad = ad
		_rewarded_ad.full_screen_content_callback = _make_full_screen_callback()
	callback.on_ad_failed_to_load = func(error: LoadAdError) -> void:
		_loading = false
		push_warning("[AdManager] No se pudo cargar el video: %s" % error.message)
		await get_tree().create_timer(RETRY_SECONDS).timeout
		_load_rewarded_ad()
	RewardedAdLoader.new().load(REWARDED_UNIT_ID, AdRequest.new(), callback)


## Qué hacer cuando el video se cierra o no se puede mostrar: liberarlo y cargar el próximo.
func _make_full_screen_callback() -> FullScreenContentCallback:
	var callback := FullScreenContentCallback.new()
	callback.on_ad_dismissed_full_screen_content = func() -> void:
		_release_ad()
		_admob_ad_closed.emit()
	callback.on_ad_failed_to_show_full_screen_content = func(error: AdError) -> void:
		push_warning("[AdManager] No se pudo mostrar el video: %s" % error.message)
		_release_ad()
		_admob_ad_closed.emit()
	return callback


## Muestra el video cargado y espera a que se cierre. Devuelve true si se ganó el premio.
func _show_admob_ad() -> bool:
	_earned_reward = false
	var reward_listener := OnUserEarnedRewardListener.new()
	reward_listener.on_user_earned_reward = func(_item: RewardedItem) -> void:
		_earned_reward = true
	_rewarded_ad.show(reward_listener)
	await _admob_ad_closed
	# Los avisos de AdMob llegan "diferidos": se espera un frame por si el del premio llega
	# justo después del de cierre.
	await get_tree().process_frame
	return _earned_reward


## Libera la memoria del video (el plugin lo pide: si no, quedan restos en Android)
## y empieza a cargar el siguiente.
func _release_ad() -> void:
	if _rewarded_ad != null:
		_rewarded_ad.destroy()
		_rewarded_ad = null
	_load_rewarded_ad()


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
