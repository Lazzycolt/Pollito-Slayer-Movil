class_name Hud
extends CanvasLayer
## HUD del combate: barra de pestañas abajo (Mejoras, Minijuegos, Prestigio) y el panel
## que se abre arriba de ella (variante B de la maqueta, decidido en NOTAS el 19/11).
##
## Arriba: la fase con puntitos de progreso (una por pelea y un cuadrado para el jefe), el
## oro, las gemas, la energía, el enemigo con su barra de vida y el temporizador del jefe.
## principal.gd le pasa los datos con set_gold(), set_stage(), set_enemy(), etc.
##
## Tocar una pestaña abre su panel; tocar la pestaña que ya está abierta cierra el panel
## (queda solo la barra y se ve más la pelea). La pestaña Prestigio no tiene panel: abre el
## menú de prestigio de siempre (no entra en el panel, tiene 5 mejoras).
##
## Pestañas bloqueadas (desbloqueo progresivo): se ven grises y al tocarlas el panel
## explica cómo se desbloquean. principal.gd decide cuándo, con set_tab_state().
##
## Como PrestigeMenu, el HUD no compra nada: avisa con señales y principal.gd decide.
## principal.gd le pasa los textos con set_building(), set_minigame() y set_tab_state().
## A la derecha, debajo de la barra de arriba: los botones redondos de video (violetas, para
## que se note que son anuncios opcionales), con el premio o la cuenta regresiva del cooldown.
##
## Arriba a la derecha, el botón de pausa con un engranaje (abre la pausa: Continuar,
## Opciones, Salir al menú). La barra de arriba le deja libre la esquina (PAUSE_BUTTON_SPACE).
##
## Punto rojo en una pestaña cerrada cuando hay algo para comprar ahí (set_tab_alert()).
##
## Intro del jefe: show_boss_banner() cruza la pantalla con un cartel con el nombre del jefe.
##
## Fase nueva: show_stage_banner() muestra "¡Fase N!" la primera vez que se llega a una fase.
## Prestigio: play_prestige() hace un destello, muestra las gemas ganadas y las hace volar.
##
## Monedas: drop_coins() deja monedas en la arena donde murió un enemigo y collect_coins()
## las hace volar al contador de oro, una atrás de otra (avisa cada llegada con coin_collected).
## Son solo visuales: principal.gd ya sumó el oro y va mostrando el contador a medida que llegan.
##
## El panel tiene un alto máximo para no tapar al pollito ni a los enemigos: en la
## resolución base (720 x 1280) la pelea ocupa más o menos de y = 590 a y = 800.

## Tocaron "comprar" en un edificio ("coop" = gallinero, "ring" = ring).
signal building_buy_requested(building: String)
## Tocaron "Jugar" en el combo de swipes.
signal minigame_requested
## Tocaron "Girar" en la ruleta diaria (pestaña Minijuegos).
signal wheel_requested
## Tocaron la pestaña Prestigio.
signal prestige_requested
## Tocaron un botón de video ("gold" u "energy").
signal ad_requested(placement: String)
## Tocaron el botón de pausa (engranaje).
signal pause_requested
## Se abrió el panel de una pestaña desbloqueada (lo usa el tutorial).
signal tab_opened(tab: String)
## Llegó una moneda al contador; "value" es la parte del oro que representa.
signal coin_collected(value: float)

## Íconos del HUD (SVG hechos a mano en Assets/UI/Icons/; Godot los importa como imagen).
## Para cambiar el dibujo alcanza con reemplazar el archivo.
const GEAR_ICON := preload("res://Assets/UI/Icons/gear.svg")
const COIN_ICON := preload("res://Assets/UI/Icons/coin.svg")
const GEM_ICON := preload("res://Assets/UI/Icons/gem.svg")
const ENERGY_ICON := preload("res://Assets/UI/Icons/energy.svg")
const LOCK_ICON := preload("res://Assets/UI/Icons/lock.svg")
const COOP_ICON := preload("res://Assets/UI/Icons/coop.svg")
const RING_ICON := preload("res://Assets/UI/Icons/ring.svg")
const PUNCHING_BAG_ICON := preload("res://Assets/UI/Icons/punching_bag.svg")
const WHEEL_ICON := preload("res://Assets/UI/Icons/wheel.svg")
const HAND_ICON := preload("res://Assets/UI/Icons/hand.svg")
const ARROW_DOWN_ICON := preload("res://Assets/UI/Icons/arrow_down.svg")

## Consejos del tutorial (show_tip): ancho del cartel y tamaño de la flecha y la manito.
const TIP_WIDTH := 560.0
const TIP_ARROW_SIZE := 56.0
const TIP_HAND_SIZE := 96.0

const TAB_UPGRADES := "upgrades"
const TAB_MINIGAMES := "minigames"
const TAB_PRESTIGE := "prestige"
## Página que explica cómo se desbloquea una pestaña bloqueada.
const PAGE_LOCKED := "locked"

## Alto de la barra de pestañas y del panel (resolución base 720 x 1280).
const TAB_BAR_HEIGHT := 110.0
const PANEL_HEIGHT := 330.0
## Alto de los botones de compra (unos 44 dp en el celular, el mínimo cómodo para el dedo).
const BUY_BUTTON_HEIGHT := 88.0

## Botones, paneles, textos y fuentes salen del Theme del proyecto (Assets/UI/game_theme.tres,
## por "theme_type_variation"). Acá quedan solo los colores que cambian por código (puntitos,
## temporizador, barra de vida, oro). Son los mismos de la maqueta (logo y playa).
const COLOR_DARK := Color("1e1a17")
const COLOR_ORANGE := Color("f28c1e")
const COLOR_WHITE := Color(1, 1, 1)
const COLOR_YELLOW := Color("ffc93c")
const COLOR_RED := Color("e5484d")
const COLOR_HEALTH_BG := Color("5a2b2b")
const COLOR_GEM := Color("2bb3b1")

## Botones redondos de video: diámetro y dónde empieza la columna (debajo de la barra de
## arriba y por encima de la pelea, que arranca más o menos en y = 590).
const AD_BUTTON_SIZE := 104.0
const AD_COLUMN_TOP := 262.0

## Botón de pausa (cuadrado) y ancho que la primera fila de arriba le deja libre a la derecha.
const PAUSE_BUTTON_SIZE := 76.0
const PAUSE_BUTTON_SPACE := PAUSE_BUTTON_SIZE + 16.0
## Punto rojo de "hay algo para comprar" en las pestañas.
const ALERT_DOT_SIZE := 22.0
## Cuánto crece el punto rojo en el "pop" al prenderse (después vuelve a su tamaño).
const ALERT_DOT_POP := 1.8
## Cartel de la intro del jefe: alto, altura del centro (fracción de la pantalla) y tiempos
## de entrada, de quieto y de salida en segundos.
const BOSS_BANNER_HEIGHT := 130.0
## Tamaño de la letra del nombre; si no entra en el ancho se achica hasta BOSS_NAME_MIN_SIZE.
const BOSS_NAME_MAX_SIZE := 72
const BOSS_NAME_MIN_SIZE := 40
const BOSS_BANNER_CENTER_Y := 0.3
const BOSS_BANNER_IN := 0.25
const BOSS_BANNER_HOLD := 0.6
const BOSS_BANNER_OUT := 0.2

## Cartel de fase nueva y del prestigio: altura del centro (fracción de la pantalla).
const CENTER_BANNER_Y := 0.33
## Cuántas gemas vuelan como máximo en el prestigio (son solo visuales).
const PRESTIGE_MAX_FLYING_GEMS := 12

## Monedas que caen y vuelan al contador (drop_coins y collect_coins).
const COIN_SIZE := 40.0
## Segundos que tarda una moneda en caer a la arena y en volar al contador.
const COIN_DROP_TIME := 0.35
const COIN_FLY_TIME := 0.5
## Espera antes de que salga la primera (para que se vean en la arena) y entre una y otra.
const COIN_COLLECT_DELAY := 0.3
const COIN_STAGGER := 0.05
## Lo que crece un ícono de arriba (moneda, gema) cuando le llega algo volando.
const ICON_PUNCH := 1.3

## Puntitos de progreso de la fase: tamaño de una pelea y del jefe (el último, cuadrado).
const DOT_SIZE := 16.0
const BOSS_DOT_SIZE := 24.0

var _stage_label: Label
var _dots_box: HBoxContainer
var _gold_label: Label
var _gold_icon: TextureRect
var _gems_icon: TextureRect
## Monedas en la arena que todavía no salieron volando.
var _ground_coins: Array[TextureRect] = []
var _gems_label: Label
var _energy_label: Label
var _enemy_label: Label
var _health_label: Label
var _health_bar: ProgressBar
var _timer_panel: PanelContainer
var _timer_label: Label
## Si el temporizador está en rojo (para no rehacer los estilos todos los frames).
var _timer_warning := false
var _ad_column: VBoxContainer
## Por cada video ("gold", "energy"): su botón.
var _ad_buttons := {}
var _pause_button: Button
## Por cada pestaña: su punto rojo y si hay algo para comprar ahí.
var _alert_dots := {}
var _tab_alerts := {}
## Por cada pestaña: si en la última revisión alcanzaba para comprar algo ahí.
var _tab_can_buy := {}
## Consejo del tutorial: cartel con texto, flecha que señala y manito (solo para "pegar").
var _tip: PanelContainer
var _tip_label: Label
var _tip_arrow: TextureRect
var _tip_hand: TextureRect
## A qué apunta el consejo (ver _get_tip_target_rect) y, para "point", el punto de pantalla.
var _tip_target := ""
var _tip_point := Vector2.ZERO

## Pestaña abierta ("" = panel cerrado). Arranca en Mejoras para que se vean los edificios.
var _open_tab := TAB_UPGRADES
var _tab_bar: PanelContainer
var _panel: PanelContainer
## Por cada pestaña con panel: su página (un VBoxContainer dentro del panel).
var _pages := {}
## Por cada pestaña: su botón y su nombre (el texto del botón puede cambiar, p. ej. las gemas).
var _tab_buttons := {}
var _tab_names := {}
## Por cada edificio: {"title": Label, "detail": Label, "button": Button}.
var _rows := {}
## Fila del combo de swipes: {"title": Label, "detail": Label, "button": Button}.
var _minigame_row := {}
## Fila de la ruleta diaria: {"title": Label, "detail": Label, "button": Button}.
var _wheel_row := {}
## Por cada pestaña bloqueada: el texto que explica cómo se desbloquea.
var _locked_messages := {}
var _locked_title: Label
var _locked_message: Label


func _ready() -> void:
	_build_top_area()
	_build_pause_button()
	_build_ad_column()
	_build_bottom_area()
	_build_tip()  # al final: queda dibujado arriba de todo lo demás
	_show_tab(_open_tab)
	_set_timer_warning(false)


func _process(_delta: float) -> void:
	# El consejo sigue a lo que señala (por ejemplo, si se abre o cierra el panel).
	if _tip.visible:
		_place_tip()


# ---------------------------------------------------------------- datos (los pone principal.gd)

func set_gold(text: String) -> void:
	_gold_label.text = text


## Cartel de la intro del jefe: una franja oscura entra desde la izquierda con el nombre del
## jefe en grande, se queda un momento y sale por la derecha. No recibe toques (se puede pegar
## mientras pasa). Devuelve cuántos segundos dura, para no descontar el tiempo del jefe.
func show_boss_banner(boss_name: String) -> float:
	var screen := get_viewport().get_visible_rect().size
	var band := PanelContainer.new()
	band.name = "BossBanner"
	band.theme_type_variation = &"TabBarPanel"
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.custom_minimum_size = Vector2(screen.x, BOSS_BANNER_HEIGHT)
	band.size = band.custom_minimum_size
	band.position = Vector2(-screen.x, screen.y * BOSS_BANNER_CENTER_Y - BOSS_BANNER_HEIGHT * 0.5)
	add_child(band)
	move_child(band, _tip.get_index())  # debajo del consejo del tutorial

	var title := _make_outlined_label(boss_name, BOSS_NAME_MAX_SIZE, COLOR_ORANGE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	band.add_child(title)
	# Los nombres largos ("Oficial Javier Miguel") no entran a 72: se achica la letra de a
	# 2 puntos hasta que entre en el ancho, dejando un margen a los costados.
	var font := title.get_theme_font("font")
	var font_size := BOSS_NAME_MAX_SIZE
	var max_width := screen.x - 80.0
	while font_size > BOSS_NAME_MIN_SIZE \
			and font.get_string_size(boss_name, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > max_width:
		font_size -= 2
	title.add_theme_font_size_override("font_size", font_size)

	var tween := band.create_tween()
	tween.tween_property(band, "position:x", 0.0, BOSS_BANNER_IN) 		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(BOSS_BANNER_HOLD)
	tween.tween_property(band, "position:x", screen.x, BOSS_BANNER_OUT) 		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tween.tween_callback(band.queue_free)
	return BOSS_BANNER_IN + BOSS_BANNER_HOLD + BOSS_BANNER_OUT


## Fase nueva. El texto "Fase N" de arriba siempre late; si es la primera vez que se llega
## a esta fase ("is_record"), además aparece "¡Fase N!" grande en el centro con un rebote y
## "Nuevo récord" abajo. Las fases ya conocidas no muestran el cartel: después de un
## prestigio se pasan rápido y el cartel tardaría más que la fase.
func show_stage_banner(stage: int, is_record: bool) -> void:
	_punch_icon(_stage_label, 1.4)
	if not is_record:
		return
	var banner := _make_center_banner(140.0)
	var title := _make_outlined_label("¡Fase %d!" % stage, 84, COLOR_ORANGE)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(title)
	var subtitle := _make_outlined_label("Nuevo récord", 32, COLOR_WHITE)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(subtitle)
	_pop_banner(banner, 0.8)


## Prestigio: destello blanco en toda la pantalla, cartel "¡Prestigio!" con las gemas
## ganadas y gemas que vuelan del cartel al contador de gemas de arriba.
func play_prestige(gems_won: int) -> void:
	var screen := get_viewport().get_visible_rect().size
	var flash := ColorRect.new()
	flash.color = Color(1, 1, 1, 0.9)
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	var flash_tween := flash.create_tween()
	flash_tween.tween_property(flash, "color:a", 0.0, 0.6).set_ease(Tween.EASE_OUT)
	flash_tween.tween_callback(flash.queue_free)

	var banner := _make_center_banner(200.0)
	var title := _make_outlined_label("¡Prestigio!", 88, COLOR_GEM)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_child(title)
	var reward := HBoxContainer.new()
	reward.alignment = BoxContainer.ALIGNMENT_CENTER
	reward.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reward.add_theme_constant_override("separation", 10)
	banner.add_child(reward)
	reward.add_child(_make_icon(GEM_ICON, 56))
	reward.add_child(_make_outlined_label(
		"+%d gema%s" % [gems_won, "" if gems_won == 1 else "s"], 46, COLOR_WHITE))
	_pop_banner(banner, 1.3)

	# Gemas volando al contador, una atrás de otra, cuando el cartel ya se ve.
	var start := Vector2(screen.x * 0.5, screen.y * CENTER_BANNER_Y)
	var count := clampi(gems_won, 3, PRESTIGE_MAX_FLYING_GEMS)
	for i in count:
		get_tree().create_timer(0.5 + i * 0.08).timeout.connect(_fly_gem.bind(start))


func _fly_gem(start: Vector2) -> void:
	var gem := _make_icon(GEM_ICON, 44)
	gem.size = Vector2(44, 44)
	gem.position = start - gem.size * 0.5 + Vector2(randf_range(-80, 80), randf_range(-30, 30))
	add_child(gem)
	var arrive := func() -> void:
		_punch_icon(_gems_icon)
		AudioManager.play_sfx("tick", 0.15, -8.0)
	_fly_to(_icon_center(_gems_icon), gem, 0.6, arrive)


## Contenedor centrado a lo ancho de la pantalla para los carteles de fase y prestigio.
## No recibe toques. Queda debajo del consejo del tutorial.
func _make_center_banner(height: float) -> VBoxContainer:
	var screen := get_viewport().get_visible_rect().size
	var banner := VBoxContainer.new()
	banner.alignment = BoxContainer.ALIGNMENT_CENTER
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner.add_theme_constant_override("separation", -8)
	banner.size = Vector2(screen.x, height)
	banner.position = Vector2(0, screen.y * CENTER_BANNER_Y - height * 0.5)
	banner.pivot_offset = banner.size * 0.5
	add_child(banner)
	move_child(banner, _tip.get_index())
	return banner


## Entrada con rebote (crece desde chico), se queda "hold" segundos y se va subiendo y
## desvaneciéndose. Después se borra.
func _pop_banner(banner: Control, hold: float) -> void:
	banner.scale = Vector2(0.3, 0.3)
	var tween := banner.create_tween()
	tween.tween_property(banner, "scale", Vector2.ONE, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_interval(hold)
	tween.tween_property(banner, "modulate:a", 0.0, 0.35)
	tween.parallel().tween_property(banner, "position:y", banner.position.y - 60.0, 0.35)
	tween.tween_callback(banner.queue_free)


## Deja "count" monedas en la arena alrededor de "screen_position" (donde murió un enemigo):
## saltan un poco y caen desparramadas, hasta "spread" píxeles a los costados.
func drop_coins(screen_position: Vector2, count: int, spread := 60.0) -> void:
	for i in count:
		var coin := _make_icon(COIN_ICON, COIN_SIZE)
		coin.size = Vector2(COIN_SIZE, COIN_SIZE)
		coin.pivot_offset = coin.size * 0.5
		var start := screen_position - coin.size * 0.5
		var land := start + Vector2(randf_range(-spread, spread), randf_range(-spread, spread) * 0.3)
		var hop := randf_range(50.0, 110.0)
		coin.position = start
		coin.scale = Vector2(0.4, 0.4)
		add_child(coin)
		_ground_coins.append(coin)
		# Salto en arco (parábola) hasta donde cae, creciendo hasta su tamaño.
		var move_along_arc := func(t: float) -> void:
			coin.position = start.lerp(land, t) + Vector2(0, -hop * 4.0 * t * (1.0 - t))
		var tween := coin.create_tween().set_parallel()
		tween.tween_method(move_along_arc, 0.0, 1.0, COIN_DROP_TIME)
		tween.tween_property(coin, "scale", Vector2.ONE, COIN_DROP_TIME * 0.6)
		coin.set_meta("tween", tween)


## Hace volar al contador todas las monedas que hay en la arena, una atrás de otra.
## "total_value" es el oro que representan entre todas (se reparte en partes iguales y llega
## con coin_collected). Devuelve cuántas monedas salieron (0 si no había ninguna).
func collect_coins(total_value: float) -> int:
	var coins := _ground_coins
	_ground_coins = []
	for i in coins.size():
		var delay := COIN_COLLECT_DELAY + i * COIN_STAGGER
		get_tree().create_timer(delay).timeout.connect(
			_fly_coin.bind(coins[i], total_value / coins.size()))
	return coins.size()


## Borra las monedas de la arena y las que están volando (por ejemplo, al hacer prestigio).
func clear_coins() -> void:
	for coin in _ground_coins:
		coin.queue_free()
	_ground_coins.clear()
	for child in get_children():
		if child.has_meta("flying"):
			child.queue_free()


## Vuelo de una moneda hasta el ícono de oro de arriba.
func _fly_coin(coin: TextureRect, value: float) -> void:
	if not is_instance_valid(coin) or coin.is_queued_for_deletion():
		return  # se borró antes de salir (clear_coins)
	var landing: Tween = coin.get_meta("tween")
	if landing:
		landing.kill()  # si todavía estaba cayendo, sale desde donde esté
	coin.set_meta("flying", true)
	var arrive := func() -> void:
		_punch_icon(_gold_icon)
		AudioManager.play_sfx("tick", 0.15, -8.0)
		coin_collected.emit(value)
	_fly_to(_icon_center(_gold_icon), coin, COIN_FLY_TIME, arrive)


## Centro en pantalla de un ícono del HUD (adonde vuelan las monedas y las gemas).
func _icon_center(icon: Control) -> Vector2:
	return icon.get_global_rect().get_center()


## Hace volar "icon" en curva hasta "target" (centro en pantalla), lo borra y llama a
## "on_arrive". La curva se tira hacia un costado al azar, así no van todos en línea recta.
func _fly_to(target: Vector2, icon: Control, duration: float, on_arrive: Callable) -> void:
	icon.scale = Vector2.ONE
	var start := icon.position
	var end := target - icon.size * 0.5
	var control := start.lerp(end, 0.4) + Vector2(randf_range(-160.0, 160.0), 0.0)
	# Curva de Bézier cuadrática: de start a end, "tirada" hacia control.
	var move_along_curve := func(t: float) -> void:
		icon.position = start.lerp(control, t).lerp(control.lerp(end, t), t)
	var arrive := func() -> void:
		icon.queue_free()
		on_arrive.call()
	var tween := icon.create_tween()
	tween.tween_method(move_along_curve, 0.0, 1.0, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_callback(arrive)


## Un ícono o texto del HUD crece y vuelve, como si "tragara" lo que llegó.
func _punch_icon(icon: Control, amount := ICON_PUNCH) -> void:
	if icon.has_meta("punch_tween"):
		(icon.get_meta("punch_tween") as Tween).kill()
	icon.pivot_offset = icon.size * 0.5
	icon.scale = Vector2(amount, amount)
	var tween := icon.create_tween()
	tween.tween_property(icon, "scale", Vector2.ONE, 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	icon.set_meta("punch_tween", tween)


func set_gems(text: String) -> void:
	_gems_label.text = text


func set_energy(text: String) -> void:
	_energy_label.text = text


## Fase y puntitos de progreso: "fight" va de 1 a fights_per_stage (sardinas) y
## fights_per_stage + 1 es el jefe. Las peleas pasadas se pintan oscuras y la actual naranja
## (roja si es el jefe).
func set_stage(stage: int, fight: int, fights_per_stage: int) -> void:
	_stage_label.text = "Fase %d" % stage
	var dot_count := fights_per_stage + 1
	if _dots_box.get_child_count() != dot_count:
		_build_dots(dot_count)
	for i in dot_count:
		var is_boss := i == dot_count - 1
		var color := COLOR_WHITE
		if i < fight - 1:
			color = COLOR_DARK
		elif i == fight - 1:
			color = COLOR_RED if is_boss else COLOR_ORANGE
		var box := _make_box(color, 4 if is_boss else int(DOT_SIZE / 2.0), 0, true)
		box.set_border_width_all(2)
		_dots_box.get_child(i).add_theme_stylebox_override("panel", box)


## Nombre del enemigo de turno y su vida.
func set_enemy(enemy_name: String, health: float, max_health: float, health_text: String) -> void:
	_enemy_label.text = enemy_name
	_health_bar.max_value = max_health
	_health_bar.value = health
	_health_label.text = health_text


## Texto de un botón de video (el premio o la cuenta regresiva) y si se puede tocar.
func set_ad(placement: String, text: String, enabled: bool) -> void:
	var button: Button = _ad_buttons[placement]
	button.text = text
	button.disabled = not enabled


## Muestra un consejo del tutorial que señala algo de la pantalla. No bloquea los toques.
## "target" puede ser:
##   "point"        -> una manito en "point" (posición de pantalla), para "tocá para pegar";
##   "buy_coop"     -> el botón de comprar el gallinero (o la pestaña Mejoras si está cerrada);
##   "tab_upgrades", "tab_minigames", "tab_prestige" -> esa pestaña;
##   "boss_timer"   -> la barra de vida del jefe con su temporizador;
##   "ad_gold"      -> el botón del video de oro.
func show_tip(text: String, target: String, point := Vector2.ZERO) -> void:
	_tip_label.text = text
	_tip_target = target
	_tip_point = point
	_tip.visible = true
	_place_tip()


func hide_tip() -> void:
	_tip.visible = false
	_tip_arrow.visible = false
	_tip_hand.visible = false


## Temporizador del jefe (solo se ve en su pelea). "warning" lo pone en rojo.
func set_boss_timer(shown: bool, seconds_left: float, warning: bool) -> void:
	_timer_panel.visible = shown
	_timer_label.text = str(ceili(seconds_left))
	if warning != _timer_warning:
		_set_timer_warning(warning)

## Actualiza la fila de un edificio. "can_buy" apaga el botón si no alcanza el oro.
func set_building(building: String, title: String, detail: String, cost_text: String,
		can_buy: bool) -> void:
	var row: Dictionary = _rows[building]
	row.title.text = title
	row.detail.text = detail
	row.button.text = cost_text
	row.button.disabled = not can_buy


func set_minigame(detail: String, can_play: bool) -> void:
	_minigame_row.detail.text = detail
	_minigame_row.button.disabled = not can_play


## Fila de la ruleta diaria: detalle (tirada gratis lista, la del video o la cuenta regresiva),
## texto del botón y si se puede abrir.
func set_wheel(detail: String, button_text: String, can_open: bool) -> void:
	_wheel_row.detail.text = detail
	_wheel_row.button.text = button_text
	_wheel_row.button.disabled = not can_open


## Texto de una pestaña y si está bloqueada. "locked_message" explica cómo se desbloquea
## (se muestra en el panel al tocarla mientras está bloqueada).
func set_tab_state(tab: String, text: String, locked: bool, locked_message := "") -> void:
	_tab_buttons[tab].text = text
	var was_locked := _locked_messages.has(tab)
	if locked:
		_locked_messages[tab] = locked_message
	else:
		_locked_messages.erase(tab)
	if was_locked != locked:
		# Si estaba abierta, se cambia de la explicación a la página de verdad (o al revés).
		_show_tab(_open_tab)


func is_tab_locked(tab: String) -> bool:
	return _locked_messages.has(tab)


## Punto rojo de una pestaña: avisa solo de algo NUEVO para comprar. "can_buy" dice si hoy
## alcanza para algo de esa pestaña (principal.gd lo manda cada vez que cambia el oro).
## - Se prende cuando pasa a alcanzar (antes no alcanzaba) y la pestaña está cerrada,
##   con un "pop" una sola vez (no late todo el tiempo, para no distraer).
## - Se apaga al abrir la pestaña y queda apagado aunque siga alcanzando, hasta que deje de
##   alcanzar y vuelva a alcanzar. Así no queda prendido siempre (casi siempre alcanza
##   para algo, y un aviso que nunca se apaga deja de avisar).
## - También se apaga si deja de alcanzar (se gastó el oro en otra cosa).
func set_tab_alert(tab: String, can_buy: bool) -> void:
	var could_buy: bool = _tab_can_buy.get(tab, false)
	_tab_can_buy[tab] = can_buy
	if can_buy == could_buy:
		return
	var alert := can_buy and tab != _open_tab
	if _tab_alerts.get(tab, false) == alert:
		return
	_tab_alerts[tab] = alert
	_refresh_alert_dots()
	if alert and _alert_dots.has(tab) and _alert_dots[tab].visible:
		_punch_icon(_alert_dots[tab], ALERT_DOT_POP)


## Apaga el punto rojo de una pestaña (se llama al abrirla: el aviso ya se vio).
func _clear_tab_alert(tab: String) -> void:
	if _tab_alerts.get(tab, false):
		_tab_alerts[tab] = false
		_refresh_alert_dots()


func _refresh_alert_dots() -> void:
	for tab in _alert_dots:
		_alert_dots[tab].visible = _tab_alerts.get(tab, false) and tab != _open_tab \
			and not is_tab_locked(tab)


## True si la posición de pantalla cae sobre la barra o el panel abierto
## (para que tocar ahí no cuente como golpe).
func is_over_ui(screen_position: Vector2) -> bool:
	if not visible:
		return false
	if _tab_bar.get_global_rect().has_point(screen_position) \
			or _pause_button.get_global_rect().has_point(screen_position):
		return true
	for button in _ad_buttons.values():
		if button.get_global_rect().has_point(screen_position):
			return true
	return _panel.visible and _panel.get_global_rect().has_point(screen_position)


# ---------------------------------------------------------------- pestañas

func _on_tab_pressed(tab: String) -> void:
	_clear_tab_alert(tab)
	if tab == TAB_PRESTIGE and not is_tab_locked(tab):
		prestige_requested.emit()
		return
	# La pestaña abierta se cierra; cualquier otra se abre.
	var opening := tab != _open_tab
	_show_tab("" if tab == _open_tab else tab)
	if opening and not is_tab_locked(tab):
		tab_opened.emit(tab)


func _show_tab(tab: String) -> void:
	# Prestigio solo tiene página mientras está bloqueado (la explicación); desbloqueado, el
	# panel se cierra (pasa si se desbloquea justo con la explicación abierta).
	if tab == TAB_PRESTIGE and not is_tab_locked(tab):
		tab = ""
	_open_tab = tab
	_panel.visible = tab != ""
	var page := PAGE_LOCKED if is_tab_locked(tab) else tab
	if page == PAGE_LOCKED:
		_locked_title.text = _tab_names[tab]
		_locked_message.text = _locked_messages[tab]
	for page_name in _pages:
		_pages[page_name].visible = page_name == page
	# Estilos del Theme (Assets/UI/game_theme.tres): abierta naranja, bloqueada gris, resto oscura.
	for button_tab in _tab_buttons:
		var variation := &"TabButton"
		if button_tab == tab:
			variation = &"TabButtonActive"
		elif is_tab_locked(button_tab):
			variation = &"TabButtonLocked"
		_tab_buttons[button_tab].theme_type_variation = variation
		_tab_buttons[button_tab].icon = LOCK_ICON if is_tab_locked(button_tab) else null
	_tab_alerts[tab] = false  # abrir la pestaña apaga su aviso (aunque la abra el código)
	_refresh_alert_dots()


## Rectángulo de pantalla de lo que señala el consejo.
func _get_tip_target_rect() -> Rect2:
	match _tip_target:
		"point":
			return Rect2(_tip_point, Vector2.ZERO)
		"buy_coop":
			if _panel.visible and _open_tab == TAB_UPGRADES:
				return _rows["coop"].button.get_global_rect()
			return _tab_buttons[TAB_UPGRADES].get_global_rect()
		"tab_upgrades", "tab_minigames", "tab_prestige":
			return _tab_buttons[_tip_target.trim_prefix("tab_")].get_global_rect()
		"ad_gold":
			return _ad_buttons["gold"].get_global_rect()
		"boss_timer":
			# La barra de vida junto con el temporizador: así la flecha queda en el medio de la
			# pantalla y no encima de los botones de video (que están debajo del temporizador).
			return _health_bar.get_global_rect().merge(_timer_panel.get_global_rect())
	return Rect2()


## Ubica el cartel, la flecha (o la manito) según lo que se señala. Se llama todos los frames
## mientras hay un consejo, así la flecha "rebota" y sigue al objetivo.
func _place_tip() -> void:
	var screen := get_viewport().get_visible_rect().size
	var target := _get_tip_target_rect()
	var bob := sin(Time.get_ticks_msec() / 160.0) * 8.0
	var tip_size := _tip.get_combined_minimum_size()
	tip_size.x = TIP_WIDTH
	_tip.size = tip_size

	var tip_y := 0.0
	if _tip_target == "point":
		# Manito sobre el punto (bajando y subiendo como si tocara) y el cartel arriba.
		_tip_arrow.visible = false
		_tip_hand.visible = true
		_tip_hand.position = target.position + Vector2(-TIP_HAND_SIZE * 0.3, bob)
		tip_y = target.position.y - tip_size.y - 40.0
	else:
		# Flecha entre el cartel y el objetivo: si el objetivo está abajo, el cartel va arriba
		# y la flecha apunta para abajo; si está arriba, al revés.
		_tip_hand.visible = false
		_tip_arrow.visible = true
		var center_x := target.get_center().x - TIP_ARROW_SIZE * 0.5
		var target_is_low := target.get_center().y > screen.y * 0.5
		_tip_arrow.flip_v = not target_is_low
		if target_is_low:
			_tip_arrow.position = Vector2(center_x, target.position.y - TIP_ARROW_SIZE - 4.0 + bob)
			tip_y = target.position.y - TIP_ARROW_SIZE - tip_size.y - 8.0
		else:
			_tip_arrow.position = Vector2(center_x, target.end.y + 4.0 + bob)
			tip_y = target.end.y + TIP_ARROW_SIZE + 8.0
	var tip_x := clampf(target.get_center().x - TIP_WIDTH * 0.5, 16.0, screen.x - TIP_WIDTH - 16.0)
	_tip.position = Vector2(tip_x, tip_y)


func _set_timer_warning(warning: bool) -> void:
	_timer_warning = warning
	var box := _make_box(COLOR_RED if warning else COLOR_WHITE, 28, 0, true)
	_timer_panel.add_theme_stylebox_override("panel", box)
	_timer_label.add_theme_color_override("font_color", COLOR_WHITE if warning else COLOR_DARK)


# ---------------------------------------------------------------- armado de la interfaz

func _build_top_area() -> void:
	var top := VBoxContainer.new()
	top.name = "TopArea"
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 16.0
	top.offset_top = 16.0
	top.offset_right = -16.0
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 8)
	add_child(top)

	# Fila 1: fase con los puntitos a la izquierda, oro a la derecha y lugar para la pausa.
	var first_row := _make_row(top, 12)
	first_row.custom_minimum_size.y = 76.0
	var stage_box := VBoxContainer.new()
	stage_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_box.alignment = BoxContainer.ALIGNMENT_CENTER
	stage_box.add_theme_constant_override("separation", 4)
	first_row.add_child(stage_box)
	_stage_label = _make_outlined_label("Fase 1", 28, COLOR_WHITE)
	stage_box.add_child(_stage_label)
	_dots_box = HBoxContainer.new()
	_dots_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dots_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	_dots_box.add_theme_constant_override("separation", 4)
	stage_box.add_child(_dots_box)

	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	first_row.add_child(spacer)

	_gold_icon = _make_icon(COIN_ICON, 44)
	first_row.add_child(_gold_icon)
	_gold_label = _make_outlined_label("0", 46, COLOR_YELLOW)
	first_row.add_child(_gold_label)

	var pause_space := Control.new()
	pause_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_space.custom_minimum_size.x = PAUSE_BUTTON_SPACE - 12.0
	first_row.add_child(pause_space)

	# Fila 2: gemas y energía.
	var resources := _make_row(top, 10)
	_gems_label = _add_pill(resources, GEM_ICON)
	_gems_icon = _gems_label.get_parent().get_child(0)  # el ícono va antes del texto
	_energy_label = _add_pill(resources, ENERGY_ICON)

	# Fila 3: nombre del enemigo y su vida.
	var enemy_row := _make_row(top, 8)
	_enemy_label = _make_outlined_label("", 26, COLOR_WHITE)
	_enemy_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enemy_row.add_child(_enemy_label)
	_health_label = _make_outlined_label("", 24, COLOR_WHITE)
	enemy_row.add_child(_health_label)

	# Fila 4: barra de vida y, en la pelea del jefe, el temporizador redondo al lado.
	var health_row := _make_row(top, 10)
	health_row.custom_minimum_size.y = 56.0
	_health_bar = ProgressBar.new()
	_health_bar.show_percentage = false
	_health_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_health_bar.custom_minimum_size.y = 36.0
	_health_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_health_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_health_bar.add_theme_stylebox_override("background", _make_box(COLOR_HEALTH_BG, 18, 0, true))
	var fill := _make_box(COLOR_RED, 18, 0)
	fill.set_border_width_all(3)
	fill.border_color = Color(0, 0, 0, 0)  # mismo margen que el fondo, para que no lo tape
	_health_bar.add_theme_stylebox_override("fill", fill)
	health_row.add_child(_health_bar)

	_timer_panel = PanelContainer.new()
	_timer_panel.custom_minimum_size = Vector2(56, 56)
	_timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	health_row.add_child(_timer_panel)
	_timer_label = _make_label("30", 26)
	_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_timer_panel.add_child(_timer_label)
	_timer_panel.visible = false


## Botón de pausa: cuadrado blanco con el engranaje, arriba a la derecha.
func _build_pause_button() -> void:
	_pause_button = Button.new()
	_pause_button.name = "PauseButton"
	_pause_button.focus_mode = Control.FOCUS_NONE
	_pause_button.icon = GEAR_ICON
	_pause_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_button.tooltip_text = "Menú"
	_pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_pause_button.offset_left = -16.0 - PAUSE_BUTTON_SIZE
	_pause_button.offset_right = -16.0
	_pause_button.offset_top = 16.0
	_pause_button.offset_bottom = 16.0 + PAUSE_BUTTON_SIZE
	_pause_button.theme_type_variation = &"IconButton"
	_pause_button.pressed.connect(func() -> void: pause_requested.emit())
	add_child(_pause_button)


## Cartel, flecha y manito de los consejos del tutorial. Ninguno recibe toques: el juego
## sigue normal debajo (los consejos no pausan).
func _build_tip() -> void:
	_tip = PanelContainer.new()
	_tip.name = "TutorialTip"
	_tip.theme_type_variation = &"CardPanel"
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.custom_minimum_size.x = TIP_WIDTH
	add_child(_tip)
	_tip_label = _make_label("", 26)
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_tip.add_child(_tip_label)

	_tip_arrow = _make_icon(ARROW_DOWN_ICON, TIP_ARROW_SIZE)
	_tip_arrow.size = Vector2(TIP_ARROW_SIZE, TIP_ARROW_SIZE)
	add_child(_tip_arrow)
	_tip_hand = _make_icon(HAND_ICON, TIP_HAND_SIZE)
	_tip_hand.size = Vector2(TIP_HAND_SIZE, TIP_HAND_SIZE)
	add_child(_tip_hand)
	hide_tip()


## Columna de botones redondos de video, a la derecha.
func _build_ad_column() -> void:
	_ad_column = VBoxContainer.new()
	_ad_column.name = "AdColumn"
	_ad_column.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_ad_column.offset_left = -16.0 - AD_BUTTON_SIZE
	_ad_column.offset_right = -16.0
	_ad_column.offset_top = AD_COLUMN_TOP
	_ad_column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ad_column.add_theme_constant_override("separation", 14)
	add_child(_ad_column)
	for placement in ["gold", "energy"]:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(AD_BUTTON_SIZE, AD_BUTTON_SIZE)
		button.theme_type_variation = &"AdButton"
		# Ícono del premio arriba del texto (moneda o rayo); el violeta dice que es un video.
		button.icon = COIN_ICON if placement == "gold" else ENERGY_ICON
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", 40)
		button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		button.pressed.connect(func() -> void: ad_requested.emit(placement))
		_ad_column.add_child(button)
		_ad_buttons[placement] = button


func _make_row(parent: Control, separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", separation)
	parent.add_child(row)
	return row


## Cajita oscura con un ícono y texto blanco (gemas, energía). Devuelve el Label para
## cambiarle el texto.
func _add_pill(parent: Control, icon: Texture2D) -> Label:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pill.theme_type_variation = &"PillPanel"
	parent.add_child(pill)
	var line := _make_row(pill, 6)
	line.add_child(_make_icon(icon, 28))
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.theme_type_variation = &"PillLabel"
	line.add_child(label)
	return label


## Ícono cuadrado de "size" px que no recibe toques.
func _make_icon(texture: Texture2D, size: float) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(size, size)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


func _build_dots(count: int) -> void:
	for child in _dots_box.get_children():
		child.queue_free()
		_dots_box.remove_child(child)
	for i in count:
		var dot := Panel.new()
		var size := BOSS_DOT_SIZE if i == count - 1 else DOT_SIZE
		dot.custom_minimum_size = Vector2(size, size)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dots_box.add_child(dot)


func _build_bottom_area() -> void:
	# Barra de pestañas, pegada abajo de todo.
	_tab_bar = PanelContainer.new()
	_tab_bar.name = "TabBar"
	_tab_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_tab_bar.offset_top = -TAB_BAR_HEIGHT
	_tab_bar.offset_bottom = 0.0
	_tab_bar.theme_type_variation = &"TabBarPanel"
	add_child(_tab_bar)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	_tab_bar.add_child(tabs)
	_add_tab(tabs, TAB_UPGRADES, "Mejoras")
	_add_tab(tabs, TAB_MINIGAMES, "Minijuegos")
	_add_tab(tabs, TAB_PRESTIGE, "Prestigio")

	# Panel que se abre arriba de la barra.
	_panel = PanelContainer.new()
	_panel.name = "TabPanel"
	_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_panel.offset_top = -(TAB_BAR_HEIGHT + PANEL_HEIGHT)
	_panel.offset_bottom = -TAB_BAR_HEIGHT
	_panel.theme_type_variation = &"SandPanel"
	add_child(_panel)

	var upgrades := _add_page(TAB_UPGRADES, "Edificios")
	_rows["coop"] = _add_row(upgrades, COOP_ICON, func() -> void: building_buy_requested.emit("coop"))
	_rows["ring"] = _add_row(upgrades, RING_ICON, func() -> void: building_buy_requested.emit("ring"))

	var minigames := _add_page(TAB_MINIGAMES, "Minijuegos")
	_minigame_row = _add_row(minigames, PUNCHING_BAG_ICON, func() -> void: minigame_requested.emit())
	_minigame_row.title.text = "Combo de swipes"
	_minigame_row.button.text = "Jugar"
	_wheel_row = _add_row(minigames, WHEEL_ICON, func() -> void: wheel_requested.emit())
	_wheel_row.title.text = "Ruleta diaria"
	_wheel_row.button.text = "Girar"

	# Explicación de las pestañas bloqueadas (el título y el texto se cambian al abrirla).
	var locked := _add_page(PAGE_LOCKED, "")
	_locked_title = locked.get_child(0)
	_locked_message = _make_label("", 26)
	_locked_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	locked.add_child(_locked_message)


func _add_tab(parent: Control, tab: String, text: String) -> void:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.theme_type_variation = &"TabButton"
	button.pressed.connect(_on_tab_pressed.bind(tab))
	parent.add_child(button)
	_tab_buttons[tab] = button
	_tab_names[tab] = text

	# Punto rojo en la esquina de arriba a la derecha de la pestaña (empieza apagado).
	var dot := Panel.new()
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	dot.offset_left = -8.0 - ALERT_DOT_SIZE
	dot.offset_right = -8.0
	dot.offset_top = 6.0
	dot.offset_bottom = 6.0 + ALERT_DOT_SIZE
	dot.add_theme_stylebox_override("panel", _make_box(COLOR_RED, int(ALERT_DOT_SIZE / 2.0), 0, true))
	dot.visible = false
	button.add_child(dot)
	_alert_dots[tab] = dot


func _add_page(tab: String, title: String) -> VBoxContainer:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	page.add_child(_make_title_label(title, 34))
	_panel.add_child(page)
	_pages[tab] = page
	return page


## Fila del panel: ícono, título, detalle y botón.
func _add_row(parent: Control, icon: Texture2D, on_pressed: Callable) -> Dictionary:
	var row := PanelContainer.new()
	row.theme_type_variation = &"CardPanel"
	parent.add_child(row)

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	row.add_child(line)

	line.add_child(_make_icon(icon, 80))

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	line.add_child(texts)
	var title := _make_title_label("", 30)
	var detail := _make_label("", 22)
	texts.add_child(title)
	texts.add_child(detail)

	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(190, BUY_BUTTON_HEIGHT)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.theme_type_variation = &"BuyButton"
	button.pressed.connect(on_pressed)
	line.add_child(button)

	return {"title": title, "detail": detail, "button": button}


## Texto oscuro con la fuente común (Nunito), para los paneles claros.
func _make_label(text: String, font_size: int) -> Label:
	return _new_label(text, font_size, &"DarkLabel")


## Título oscuro con la fuente del logo (Lilita One).
func _make_title_label(text: String, font_size: int) -> Label:
	return _new_label(text, font_size, &"TitleLabel")


## Texto con borde oscuro y la fuente del logo, para que se lea sobre el cielo y la arena.
## Es blanco salvo que se pida otro color (el oro va amarillo).
func _make_outlined_label(text: String, font_size: int, color: Color) -> Label:
	var label := _new_label(text, font_size, &"OutlinedLabel")
	if color != COLOR_WHITE:
		label.add_theme_color_override("font_color", color)
	return label


## Los colores y las fuentes salen del Theme (Assets/UI/game_theme.tres), según "variation";
## el tamaño se pone acá porque cambia de un texto a otro.
func _new_label(text: String, font_size: int, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.theme_type_variation = variation
	label.add_theme_font_size_override("font_size", font_size)
	return label


## Caja de color con esquinas redondeadas y margen interno. "outlined" le pone el borde oscuro.
func _make_box(color: Color, radius: int, padding: int, outlined := false) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(radius)
	box.set_content_margin_all(padding)
	if outlined:
		box.set_border_width_all(3)
		box.border_color = COLOR_DARK
	return box
