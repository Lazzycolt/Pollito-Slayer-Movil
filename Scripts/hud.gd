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
## El panel tiene un alto máximo para no tapar al pollito ni a los enemigos: en la
## resolución base (720 x 1280) la pelea ocupa más o menos de y = 590 a y = 800.

## Tocaron "comprar" en un edificio ("coop" = gallinero, "ring" = ring).
signal building_buy_requested(building: String)
## Tocaron "Jugar" en el combo de swipes.
signal minigame_requested
## Tocaron la pestaña Prestigio.
signal prestige_requested
## Tocaron un botón de video ("gold" u "energy").
signal ad_requested(placement: String)
## Tocaron el botón de pausa (engranaje).
signal pause_requested

const GEAR_ICON := preload("res://Assets/UI/Icons/gear.svg")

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

## Colores de la maqueta (los del logo y la playa). Más adelante pasan a un Theme.
const COLOR_DARK := Color("1e1a17")
const COLOR_DARK_SOFT := Color("3a332d")
const COLOR_ORANGE := Color("f28c1e")
const COLOR_TEAL := Color("2bb3b1")
const COLOR_SAND := Color("f6e7c8")
const COLOR_DISABLED := Color("b8afa4")
const COLOR_WHITE := Color(1, 1, 1)
const COLOR_YELLOW := Color("ffc93c")
const COLOR_RED := Color("e5484d")
const COLOR_HEALTH_BG := Color("5a2b2b")
## Violeta de los videos: distinto de todo lo demás, así se reconoce que es un anuncio.
const COLOR_AD := Color("6e45c9")

## Botones redondos de video: diámetro y dónde empieza la columna (debajo de la barra de
## arriba y por encima de la pelea, que arranca más o menos en y = 590).
const AD_BUTTON_SIZE := 104.0
const AD_COLUMN_TOP := 262.0

## Botón de pausa (cuadrado) y ancho que la primera fila de arriba le deja libre a la derecha.
const PAUSE_BUTTON_SIZE := 76.0
const PAUSE_BUTTON_SPACE := PAUSE_BUTTON_SIZE + 16.0
## Punto rojo de "hay algo para comprar" en las pestañas.
const ALERT_DOT_SIZE := 22.0
## Puntitos de progreso de la fase: tamaño de una pelea y del jefe (el último, cuadrado).
const DOT_SIZE := 16.0
const BOSS_DOT_SIZE := 24.0

var _stage_label: Label
var _dots_box: HBoxContainer
var _gold_label: Label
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
## Por cada pestaña bloqueada: el texto que explica cómo se desbloquea.
var _locked_messages := {}
var _locked_title: Label
var _locked_message: Label


func _ready() -> void:
	_build_top_area()
	_build_pause_button()
	_build_ad_column()
	_build_bottom_area()
	_show_tab(_open_tab)
	_set_timer_warning(false)


# ---------------------------------------------------------------- datos (los pone principal.gd)

func set_gold(text: String) -> void:
	_gold_label.text = text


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


## Prende o apaga el punto rojo de una pestaña ("hay algo para comprar").
## Solo se ve con la pestaña cerrada: abierta, ya se ven los botones de compra.
func set_tab_alert(tab: String, alert: bool) -> void:
	if _tab_alerts.get(tab, false) == alert:
		return
	_tab_alerts[tab] = alert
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
	AudioManager.play_sfx("tick")
	if tab == TAB_PRESTIGE and not is_tab_locked(tab):
		prestige_requested.emit()
		return
	# La pestaña abierta se cierra; cualquier otra se abre.
	_show_tab("" if tab == _open_tab else tab)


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
	for button_tab in _tab_buttons:
		var color := COLOR_DARK_SOFT
		var font_color := COLOR_WHITE
		if button_tab == tab:
			color = COLOR_ORANGE
			font_color = COLOR_DARK
		elif is_tab_locked(button_tab):
			color = COLOR_DISABLED
			font_color = COLOR_DARK_SOFT
		_style_button(_tab_buttons[button_tab], color, font_color, 16)
	_refresh_alert_dots()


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

	# Moneda: por ahora un círculo amarillo (hasta que haya íconos).
	var coin := Panel.new()
	coin.custom_minimum_size = Vector2(36, 36)
	coin.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	coin.add_theme_stylebox_override("panel", _make_box(COLOR_YELLOW, 18, 0, true))
	first_row.add_child(coin)
	_gold_label = _make_outlined_label("0", 46, COLOR_YELLOW)
	first_row.add_child(_gold_label)

	var pause_space := Control.new()
	pause_space.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_space.custom_minimum_size.x = PAUSE_BUTTON_SPACE - 12.0
	first_row.add_child(pause_space)

	# Fila 2: gemas y energía.
	var resources := _make_row(top, 10)
	_gems_label = _add_pill(resources)
	_energy_label = _add_pill(resources)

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
	_style_button(_pause_button, COLOR_WHITE, COLOR_DARK, 16)
	_pause_button.pressed.connect(func() -> void: pause_requested.emit())
	add_child(_pause_button)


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
		_style_button(button, COLOR_AD, COLOR_WHITE, int(AD_BUTTON_SIZE / 2.0))
		button.add_theme_font_size_override("font_size", 20)
		button.pressed.connect(func() -> void: ad_requested.emit(placement))
		_ad_column.add_child(button)
		_ad_buttons[placement] = button


func _make_row(parent: Control, separation: int) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", separation)
	parent.add_child(row)
	return row


## Cajita oscura con texto blanco (gemas, energía). Devuelve el Label para cambiarle el texto.
func _add_pill(parent: Control) -> Label:
	var pill := PanelContainer.new()
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := _make_box(Color(COLOR_DARK, 0.85), 20, 0)
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 4
	box.content_margin_bottom = 4
	pill.add_theme_stylebox_override("panel", box)
	parent.add_child(pill)
	var label := _make_label("", 22)
	label.add_theme_color_override("font_color", COLOR_WHITE)
	pill.add_child(label)
	return label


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
	_tab_bar.add_theme_stylebox_override("panel", _make_box(COLOR_DARK, 0, 12))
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
	var panel_box := _make_box(COLOR_SAND, 28, 16)
	panel_box.corner_radius_bottom_left = 0
	panel_box.corner_radius_bottom_right = 0
	panel_box.border_width_top = 4
	panel_box.border_color = COLOR_DARK
	_panel.add_theme_stylebox_override("panel", panel_box)
	add_child(_panel)

	var upgrades := _add_page(TAB_UPGRADES, "Edificios")
	_rows["coop"] = _add_row(upgrades, COLOR_ORANGE, func() -> void: building_buy_requested.emit("coop"))
	_rows["ring"] = _add_row(upgrades, COLOR_TEAL, func() -> void: building_buy_requested.emit("ring"))

	var minigames := _add_page(TAB_MINIGAMES, "Minijuegos")
	_minigame_row = _add_row(minigames, COLOR_DISABLED, func() -> void: minigame_requested.emit())
	_minigame_row.title.text = "Combo de swipes"
	_minigame_row.button.text = "Jugar"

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
	button.add_theme_font_size_override("font_size", 26)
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
	page.add_child(_make_label(title, 32))
	_panel.add_child(page)
	_pages[tab] = page
	return page


## Fila del panel: ícono (por ahora un cuadrado de color), título, detalle y botón.
func _add_row(parent: Control, icon_color: Color, on_pressed: Callable) -> Dictionary:
	var row := PanelContainer.new()
	var row_box := _make_box(COLOR_WHITE, 18, 10)
	row_box.set_border_width_all(3)
	row_box.border_color = COLOR_DARK
	row.add_theme_stylebox_override("panel", row_box)
	parent.add_child(row)

	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	row.add_child(line)

	var icon := Panel.new()
	icon.custom_minimum_size = Vector2(80, 80)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon_box := _make_box(icon_color, 14, 0)
	icon_box.set_border_width_all(2)
	icon_box.border_color = COLOR_DARK
	icon.add_theme_stylebox_override("panel", icon_box)
	line.add_child(icon)

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	line.add_child(texts)
	var title := _make_label("", 28)
	var detail := _make_label("", 22)
	texts.add_child(title)
	texts.add_child(detail)

	var button := Button.new()
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size = Vector2(190, BUY_BUTTON_HEIGHT)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_button(button, COLOR_ORANGE, COLOR_DARK, 14)
	button.pressed.connect(on_pressed)
	line.add_child(button)

	return {"title": title, "detail": detail, "button": button}


## Colores de un botón en sus estados (normal, apretado y apagado).
func _style_button(button: Button, color: Color, font_color: Color, radius: int) -> void:
	button.add_theme_font_size_override("font_size", 26)
	for state in ["normal", "hover"]:
		button.add_theme_stylebox_override(state, _make_box(color, radius, 8, true))
	button.add_theme_stylebox_override("pressed", _make_box(color.darkened(0.15), radius, 8, true))
	button.add_theme_stylebox_override("disabled", _make_box(COLOR_DISABLED, radius, 8, true))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, font_color)
	button.add_theme_color_override("font_disabled_color", COLOR_DARK_SOFT)


func _make_label(text: String, font_size: int) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", COLOR_DARK)
	return label


## Texto con borde oscuro, para que se lea sobre el cielo y la arena.
func _make_outlined_label(text: String, font_size: int, color: Color) -> Label:
	var label := _make_label(text, font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", COLOR_DARK)
	label.add_theme_constant_override("outline_size", 10)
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
