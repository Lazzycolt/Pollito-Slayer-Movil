class_name DailyLoginMenu
extends CanvasLayer
## Cartel del premio diario por racha: aparece al entrar a la partida (o al pasar la
## medianoche con el juego abierto) si hoy todavía no se cobró.
##
## Muestra los 10 días de la racha en dos filas: los ya cobrados con una tilde, el de hoy
## resaltado en naranja y el día 10 (el premio gordo) en rojo. Abajo, el botón "Cobrar".
## Si la racha se cortó (se salteó un día), avisa y ofrece recuperarla mirando un video
## (violeta, con el "play": opcional, como todos los videos del juego) o cobrar el día 1.
##
## Cómo se usa (lo hace principal.gd):
##     var menu := DailyLoginMenu.new()
##     add_child(menu)
##     menu.claim_requested.connect(...)   # recover = true si tocaron el del video
##     menu.refresh(dia_cobrado, dia_de_hoy, racha_cortada, dia_si_recupera, textos, video_cargado)
##
## No da nada: avisa con señales y principal.gd cobra con DailyRewards.

## Tocaron "Cobrar" (recover = false) o "Recuperar racha" con video (recover = true).
signal claim_requested(recover: bool)

const COIN_ICON := preload("res://Assets/UI/Icons/coin.svg")
const CHECK_ICON := preload("res://Assets/UI/Icons/check.svg")
const CALENDAR_ICON := preload("res://Assets/UI/Icons/calendar.svg")
const PLAY_ICON := preload("res://Assets/UI/Icons/play.svg")

const COLOR_DARK := Color("1e1a17")
const COLOR_ORANGE := Color("f28c1e")
const COLOR_RED := Color("e5484d")
const COLOR_WHITE := Color(1, 1, 1)

const PANEL_WIDTH := 680.0
const DAY_CARD_SIZE := Vector2(112, 150)

var _subtitle: Label
var _info_label: Label
var _claim_button: Button
var _recover_button: Button
## Por cada día (1 a 10): {"card": PanelContainer, "icon": TextureRect, "amount": Label}.
var _days := {}
## True mientras se cobra (el video está abierto o el cartel se está yendo).
var _busy := false


func _init() -> void:
	_build_ui()


## Actualiza el cartel.
## "streak": último día cobrado de la racha (0 = nunca); "today_day": el día que se cobra hoy;
## "broken": si la racha se cortó; "recover_day": el día que se cobraría recuperándola;
## "amounts": texto del oro de cada día (10 textos); "ad_ready": hay un video cargado.
func refresh(streak: int, today_day: int, broken: bool, recover_day: int, amounts: Array,
		ad_ready: bool) -> void:
	# Con la racha cortada se muestran los días que se tenían (para ver qué se recupera).
	var shown_streak := streak if broken else today_day - 1
	var highlighted := today_day
	for day in _days:
		var info: Dictionary = _days[day]
		var claimed: bool = day <= shown_streak
		var is_today: bool = day == highlighted and not broken
		(info.amount as Label).text = amounts[day - 1] if day - 1 < amounts.size() else ""
		(info.icon as TextureRect).texture = CHECK_ICON if claimed else COIN_ICON
		var color := COLOR_WHITE
		if is_today:
			color = COLOR_ORANGE
		elif day == DailyRewards.LOGIN_DAYS:
			color = COLOR_RED.lightened(0.55)
		(info.card as PanelContainer).add_theme_stylebox_override("panel",
			_make_card_box(color, is_today))
		(info.card as PanelContainer).modulate.a = 0.55 if claimed else 1.0

	if broken:
		_subtitle.text = "¡Se cortó tu racha!"
		_info_label.text = "Tenías %d día%s seguido%s. Podés recuperarla mirando un video (opcional) o empezar de nuevo desde el día 1." \
			% [streak, "" if streak == 1 else "s", "" if streak == 1 else "s"]
		_recover_button.visible = true
		_recover_button.disabled = not ad_ready or _busy
		_recover_button.text = "Recuperar racha: día %d (video)" % recover_day if ad_ready \
			else "Cargando video..."
		_claim_button.text = "Cobrar día 1  (%s oro)" % amounts[0]
		_claim_button.theme_type_variation = &"SecondaryButton"
	else:
		_subtitle.text = "Día %d de %d" % [today_day, DailyRewards.LOGIN_DAYS]
		_info_label.text = "Entrá todos los días: cuanto más larga la racha, más oro. Si salteás un día, volvés al día 1."
		_recover_button.visible = false
		_claim_button.text = "Cobrar  (%s oro)" % amounts[today_day - 1]
		_claim_button.theme_type_variation = &"BuyButton"
	_claim_button.disabled = _busy


func set_busy(value: bool) -> void:
	_busy = value
	_claim_button.disabled = value
	_recover_button.disabled = value


# ---------------------------------------------------------------- interfaz

func _build_ui() -> void:
	layer = 2  # por encima del HUD del juego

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
	box.add_theme_constant_override("separation", 16)
	panel.add_child(box)

	# Título con el ícono del calendario.
	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 12)
	box.add_child(title_row)
	title_row.add_child(_make_icon(CALENDAR_ICON, 64))
	title_row.add_child(_make_label("Premio diario", 52, &"TitleLabel"))

	_subtitle = _make_label("", 34, &"TitleLabel")
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_subtitle)

	var grid := GridContainer.new()
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	box.add_child(grid)
	for day in range(1, DailyRewards.LOGIN_DAYS + 1):
		grid.add_child(_build_day_card(day))

	_info_label = _make_label("", 22, &"MutedLabel")
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_info_label)

	# Recuperar la racha con video: violeta y con el "play", como los otros videos.
	_recover_button = _make_button("", &"AdButton", 28)
	_recover_button.name = "RecoverButton"
	_recover_button.custom_minimum_size = Vector2(0, 96)
	_recover_button.icon = PLAY_ICON
	_recover_button.expand_icon = true
	_recover_button.add_theme_constant_override("icon_max_width", 36)
	_recover_button.visible = false
	_recover_button.pressed.connect(func() -> void: claim_requested.emit(true))
	box.add_child(_recover_button)

	_claim_button = _make_button("Cobrar", &"BuyButton", 32)
	_claim_button.name = "ClaimButton"
	_claim_button.custom_minimum_size = Vector2(0, 96)
	_claim_button.pressed.connect(func() -> void: claim_requested.emit(false))
	box.add_child(_claim_button)


## Tarjeta de un día: "Día N", la moneda (o la tilde si ya se cobró) y el oro.
func _build_day_card(day: int) -> Control:
	var card := PanelContainer.new()
	card.name = "Day%d" % day
	card.custom_minimum_size = DAY_CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 2)
	card.add_child(column)

	var title := _make_label("Día %d" % day, 24, &"TitleLabel")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var icon := _make_icon(COIN_ICON, 52 if day < DailyRewards.LOGIN_DAYS else 60)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	column.add_child(icon)
	var amount := _make_label("", 22, &"DarkLabel")
	amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(amount)

	_days[day] = {"card": card, "icon": icon, "amount": amount}
	return card


## Caja de una tarjeta: blanca con borde oscuro como las del Theme (CardPanel); la de hoy,
## naranja y con el borde más grueso.
func _make_card_box(color: Color, thick: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(18)
	box.set_content_margin_all(6)
	box.set_border_width_all(5 if thick else 3)
	box.border_color = COLOR_DARK
	return box


func _make_icon(texture: Texture2D, icon_size: float) -> TextureRect:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(icon_size, icon_size)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return icon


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
