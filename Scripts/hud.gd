class_name Hud
extends CanvasLayer
## HUD del combate: barra de pestañas abajo (Mejoras, Minijuegos, Prestigio) y el panel
## que se abre arriba de ella (variante B de la maqueta, decidido en NOTAS el 19/11).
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
## La barra de arriba (oro, vida, fase), los videos y la pausa todavía son nodos de
## Principal.tscn; se pasan acá en las partes siguientes.
##
## El panel tiene un alto máximo para no tapar al pollito ni a los enemigos: en la
## resolución base (720 x 1280) la pelea ocupa más o menos de y = 590 a y = 800.

## Tocaron "comprar" en un edificio ("coop" = gallinero, "ring" = ring).
signal building_buy_requested(building: String)
## Tocaron "Jugar" en el combo de swipes.
signal minigame_requested
## Tocaron la pestaña Prestigio.
signal prestige_requested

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
	_build_bottom_area()
	_show_tab(_open_tab)


# ---------------------------------------------------------------- datos (los pone principal.gd)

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


## True si la posición de pantalla cae sobre la barra o el panel abierto
## (para que tocar ahí no cuente como golpe).
func is_over_ui(screen_position: Vector2) -> bool:
	if not visible:
		return false
	if _tab_bar.get_global_rect().has_point(screen_position):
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


# ---------------------------------------------------------------- armado de la interfaz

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
