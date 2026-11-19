class_name PrestigeMenu
extends CanvasLayer
## Menú de prestigio: muestra las gemas, las mejoras que se compran con gemas y el botón
## para volver a la fase 1.
##
## Cómo se usa (lo hace principal.gd):
##     var menu := PrestigeMenu.new()
##     add_child(menu)
##     menu.upgrade_requested.connect(...)   # tocaron "comprar" en una mejora
##     menu.prestige_requested.connect(...)  # confirmaron el prestigio
##     menu.closed.connect(...)              # tocaron "Cerrar"
##     menu.refresh(prestige, gemas_que_daria, se_puede)
##
## El menú no compra ni resetea nada: solo avisa con señales y principal.gd decide.
## Después de cada cambio, principal.gd vuelve a llamar a refresh() para actualizar los textos.
## Como el minijuego, la interfaz se arma por código (son pocos nodos).
##
## El botón de prestigio pide confirmación: el primer toque cambia el texto a "¿Seguro?"
## y recién el segundo hace el prestigio (es fácil tocarlo sin querer en el celular).

## Tocaron "comprar" en la mejora con ese id (ver Prestige.UPGRADES).
signal upgrade_requested(id: String)
## Confirmaron el prestigio (segundo toque del botón).
signal prestige_requested
## Tocaron "Cerrar".
signal closed

## Panel, tarjetas, botones y textos salen del Theme del proyecto (Assets/UI/game_theme.tres),
## con los mismos estilos que el HUD: las compras con gemas van en el color de la gema.
const GEM_ICON := preload("res://Assets/UI/Icons/gem.svg")
## Ancho del panel en la resolución base (720 de ancho).
const PANEL_WIDTH := 660.0

var _gems_label: Label
var _info_label: Label
var _prestige_button: Button
## Por cada mejora: {"level": Label, "button": Button}.
var _rows := {}
## True después del primer toque del botón de prestigio (esperando confirmación).
var _confirming := false
var _can_prestige := false
var _gems_on_prestige := 0


## La interfaz se arma al crear el menú (y no en _ready) para que refresh() funcione
## aunque se llame antes de agregarlo a la escena.
func _init() -> void:
	_build_ui()


## Actualiza todos los textos y botones con los datos actuales.
## "gems_on_prestige" son las gemas que se ganarían haciendo prestigio ahora.
func refresh(prestige: Prestige, gems_on_prestige: int, can_prestige: bool) -> void:
	_can_prestige = can_prestige
	_gems_on_prestige = gems_on_prestige
	_gems_label.text = "%d gema%s" % [prestige.gems, "" if prestige.gems == 1 else "s"]

	for id in _rows:
		var row: Dictionary = _rows[id]
		var level := prestige.get_level(id)
		var max_level := int(Prestige.UPGRADES[id].max_level)
		var level_text := "nv %d" % level if max_level == 0 else "nv %d/%d" % [level, max_level]
		(row.level as Label).text = "%s  -  %s" % [Prestige.UPGRADES[id].description, level_text]
		var button: Button = row.button
		if prestige.is_maxed(id):
			button.text = "Máximo"
			button.disabled = true
		else:
			var cost := prestige.get_cost(id)
			button.text = "%d gema%s" % [cost, "" if cost == 1 else "s"]
			button.disabled = not prestige.can_buy(id)

	if gems_on_prestige > 0:
		_info_label.text = "Volvés a la fase 1 y ganás %d gema%s. Perdés el oro, el gallinero y el ring; las gemas, sus mejoras y la energía se mantienen." \
			% [gems_on_prestige, "" if gems_on_prestige == 1 else "s"]
	else:
		_info_label.text = "Llegá a la fase %d para poder hacer prestigio. Cuanto más lejos llegues, más gemas ganás." \
			% prestige.min_stage
	_set_confirming(false)


func _on_prestige_pressed() -> void:
	if not _can_prestige:
		return
	if not _confirming:
		_set_confirming(true)
		return
	_set_confirming(false)
	prestige_requested.emit()


## Cambia el botón de prestigio entre el estado normal y el de "¿Seguro?".
func _set_confirming(value: bool) -> void:
	_confirming = value and _can_prestige
	_prestige_button.disabled = not _can_prestige
	if not _can_prestige:
		_prestige_button.text = "Prestigio bloqueado"
	elif _confirming:
		_prestige_button.text = "¿Seguro? Tocá de nuevo"
	else:
		_prestige_button.text = "Hacer prestigio  (+%d)" % _gems_on_prestige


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

	var title := _make_label("Prestigio", 52, &"TitleLabel")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)

	# Gemas: el ícono y la cantidad, centrados.
	var gems_row := HBoxContainer.new()
	gems_row.alignment = BoxContainer.ALIGNMENT_CENTER
	gems_row.add_theme_constant_override("separation", 10)
	box.add_child(gems_row)
	var gem_icon := TextureRect.new()
	gem_icon.texture = GEM_ICON
	gem_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gem_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	gem_icon.custom_minimum_size = Vector2(44, 44)
	gem_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gems_row.add_child(gem_icon)
	_gems_label = _make_label("0 gemas", 38, &"TitleLabel")
	gems_row.add_child(_gems_label)

	for id in Prestige.UPGRADES:
		box.add_child(_build_upgrade_row(id))

	_info_label = _make_label("", 22, &"MutedLabel")
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_info_label)

	_prestige_button = _make_button("Hacer prestigio", &"BuyButton", 30)
	_prestige_button.name = "PrestigeButton"
	_prestige_button.custom_minimum_size = Vector2(0, 96)
	_prestige_button.pressed.connect(_on_prestige_pressed)
	box.add_child(_prestige_button)

	var close_button := _make_button("Cerrar", &"SecondaryButton", 28)
	close_button.name = "CloseButton"
	close_button.custom_minimum_size = Vector2(260, 80)
	close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close_button.pressed.connect(func() -> void: closed.emit())
	box.add_child(close_button)


## Tarjeta de una mejora: nombre y descripción a la izquierda, botón de compra a la derecha.
func _build_upgrade_row(id: String) -> Control:
	var card := PanelContainer.new()
	card.name = "Upgrade_" + id
	card.theme_type_variation = &"CardPanel"

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	card.add_child(row)

	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	row.add_child(texts)
	texts.add_child(_make_label(Prestige.UPGRADES[id].name, 28, &"TitleLabel"))
	var level_label := _make_label("", 20, &"MutedLabel")
	level_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(level_label)

	var button := _make_button("", &"GemButton", 26)
	button.custom_minimum_size = Vector2(170, 76)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.pressed.connect(func() -> void: upgrade_requested.emit(id))
	row.add_child(button)

	_rows[id] = {"level": level_label, "button": button}
	return card


## Botón con el estilo de la variación del Theme ("variation"); el tamaño va acá.
func _make_button(text: String, variation: StringName, font_size: int) -> Button:
	var button := Button.new()
	button.text = text
	button.focus_mode = Control.FOCUS_NONE
	button.theme_type_variation = variation
	button.add_theme_font_size_override("font_size", font_size)
	return button


## Texto; el color y la fuente salen de la variación del Theme.
func _make_label(text: String, font_size: int, variation: StringName) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.theme_type_variation = variation
	label.add_theme_font_size_override("font_size", font_size)
	return label
