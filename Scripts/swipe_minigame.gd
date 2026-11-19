class_name SwipeMinigame
extends CanvasLayer
## Minijuego "Combo de swipes" (GDD 7.1), inspirado en los Stratagems de Helldivers 2.
##
## Se muestra un combo (una fila de flechas) y el jugador lo copia deslizando el dedo en
## cada dirección. Cada swipe correcto hace que el pollito le pegue a la bolsa de
## entrenamiento; un swipe equivocado reinicia el combo actual.
## Completar un combo suma puntos (flechas × ronda) y un poco de tiempo a la barra.
## Cada "combos_per_round" combos se pasa de ronda: los combos tienen una flecha más y
## el tiempo extra por combo es menor. El minijuego termina cuando la barra llega a 0.
##
## Cómo se usa (lo hace principal.gd):
##     var minigame: SwipeMinigame = SWIPE_MINIGAME_SCENE.instantiate()
##     add_child(minigame)
##     minigame.ended.connect(...)   # se acabó el tiempo: llega el puntaje
##     minigame.closed.connect(...)  # el jugador tocó "Volver"
##     minigame.start(pollito, self, posicion_de_la_bolsa)
##
## El minijuego no sabe nada de oro ni de energía: solo mide el puntaje. Qué se gana con ese
## puntaje lo decide principal.gd y lo muestra con show_results(). Así se puede cambiar la
## recompensa (oro, buffs...) sin tocar este script.
##
## La interfaz se arma por código en _build_ui() (son pocos nodos y casi todo se dibuja).
## Los números del minijuego se cambian en el Inspector abriendo Escenas/Minigames/SwipeMinigame.tscn.
##
## Controles: deslizar el dedo (o arrastrar con el mouse) hacia arriba, abajo, izquierda o
## derecha. En la PC también sirven las flechas del teclado y WASD.
##
## Tutorial: la primera vez, principal.gd llama a show_swipe_hint() y una manito muestra el
## gesto en la dirección de la flecha actual, hasta el primer swipe correcto.

## Se acabó el tiempo. Quien escuche decide la recompensa y la muestra con show_results().
signal ended(score: int)
## El jugador tocó "Volver" en la pantalla de resultados.
signal closed

enum Direction { UP, RIGHT, DOWN, LEFT }
enum State { COUNTDOWN, PLAYING, RESULTS }

## Forma de una flecha que apunta hacia arriba, en un cuadrado de 1 × 1 centrado en (0, 0).
## Para las otras direcciones se gira de a 90°.
const ARROW_SHAPE := [
	Vector2(0.0, -0.5), Vector2(0.45, -0.02), Vector2(0.17, -0.02), Vector2(0.17, 0.5),
	Vector2(-0.17, 0.5), Vector2(-0.17, -0.02), Vector2(-0.45, -0.02),
]
## Manito del tutorial (show_swipe_hint): ícono, tamaño y cuánto se desliza.
const HAND_ICON := preload("res://Assets/UI/Icons/hand.svg")
const HINT_HAND_SIZE := 120.0
const HINT_SWIPE_DISTANCE := 110.0
## Tamaño de la bolsa de entrenamiento (cubo gris de testeo hasta que haya modelo).
const BAG_SIZE := Vector3(0.7, 1.3, 0.7)
## Ancho de las franjas de los bordes que marcan las 4 direcciones (píxeles).
const EDGE_WIDTH := 22.0

const DONE_COLOR := Color(0.45, 0.9, 0.45)
const CURRENT_COLOR := Color(1.0, 0.85, 0.2)
const PENDING_COLOR := Color(1.0, 1.0, 1.0)
const QUEUE_COLOR := Color(1.0, 1.0, 1.0, 0.55)
const EDGE_COLOR := Color(1.0, 0.85, 0.2)

@export_group("Tiempo")
## Segundos que tiene la barra al empezar.
@export var start_time := 10.0
## La barra nunca pasa de estos segundos (para que no se acumule tiempo de más).
@export var max_time := 15.0
## Segundos que suma completar un combo en la ronda 1.
@export var combo_time_bonus := 3.0
## Cuánto baja ese tiempo extra en cada ronda (así cada ronda es más exigente).
@export var time_bonus_decrease := 0.3
## El tiempo extra por combo nunca baja de esto.
@export var min_time_bonus := 1.0
## Debajo de estos segundos la barra se pone roja.
@export var time_warning := 3.0
## Segundos de la cuenta regresiva antes de empezar.
@export var countdown_time := 3.0

@export_group("Combos")
## Flechas del primer combo.
@export var first_combo_length := 3
## Flechas máximas de un combo.
@export var max_combo_length := 8
## Combos que hay que completar para pasar de ronda (cada ronda suma 1 flecha).
@export var combos_per_round := 3
## Cuántos de los combos siguientes se muestran en cola, debajo del actual.
@export var queue_size := 2

@export_group("Swipe")
## Píxeles que hay que deslizar el dedo para que cuente como swipe (en la resolución
## base de 720 × 1280, así es igual en todos los celulares). Menos que esto se ignora.
@export var swipe_min_distance := 60.0

@export_group("Sensaciones")
## Milisegundos de vibración en cada swipe correcto (0 = sin vibración).
@export var hit_vibration_ms := 15
## Milisegundos de vibración al equivocarse.
@export var error_vibration_ms := 120

var state := State.COUNTDOWN
var round_number := 1
var score := 0
var time_left := 0.0
var combos_completed := 0

## Combo actual y cuántas flechas ya acertó el jugador.
var _combo: Array[int] = []
var _progress := 0
## Combos que vienen después (cada uno es un Array[int]).
var _queue: Array[Array] = []
## Cuántos combos se generaron en total (para saber de qué ronda es cada uno).
var _combos_generated := 0
var _countdown_left := 0.0
var _last_countdown_number := -1
## 1 justo después de un error y baja a 0: pinta de rojo y sacude el combo.
var _error_flash := 0.0

# Dedo (o mouse) apoyado: dónde empezó y si ya se contó un swipe con él.
var _pressing := false
var _press_position := Vector2.ZERO
var _swipe_used := false

var _pollito: Node3D
var _bag: MeshInstance3D
var _bag_tween: Tween

# Interfaz (se crea en _build_ui)
var _root: Control
var _round_label: Label
var _score_label: Label
var _time_bar: ProgressBar
var _time_fill: StyleBoxFlat
var _combo_view: Control
var _combo_background: StyleBoxFlat
var _queue_view: Control
var _center_label: Label
var _results_panel: Control
var _results_score_label: Label
var _results_reward_label: Label
## Franjas de los bordes, en el mismo orden que Direction.
var _edges: Array[ColorRect] = []
## Manito del tutorial (null si no se muestra) y su animación.
var _hint_hand: TextureRect = null
var _hint_tween: Tween


func _ready() -> void:
	_build_ui()


func _exit_tree() -> void:
	if is_instance_valid(_bag):
		_bag.queue_free()


## Arranca el minijuego. "bag_parent" es el nodo 3D donde se agrega la bolsa de
## entrenamiento y "bag_position" el punto del piso donde va (el centro de la arena).
func start(pollito: Node3D, bag_parent: Node3D, bag_position: Vector3) -> void:
	_pollito = pollito
	_bag = _create_bag()
	bag_parent.add_child(_bag)
	_bag.global_position = bag_position + Vector3.UP * BAG_SIZE.y * 0.5

	state = State.COUNTDOWN
	round_number = 1
	score = 0
	combos_completed = 0
	time_left = start_time
	_countdown_left = countdown_time
	_queue.clear()
	_combos_generated = 0
	for i in queue_size + 1:
		_queue.append(_new_combo())
	_next_combo()
	_refresh_labels()


## Tutorial: una manito que hace el swipe de la flecha actual, una y otra vez, hasta que el
## jugador acierta el primero. Se llama después de start().
func show_swipe_hint() -> void:
	_hint_hand = TextureRect.new()
	_hint_hand.name = "SwipeHint"
	_hint_hand.texture = HAND_ICON
	_hint_hand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hint_hand.size = Vector2(HINT_HAND_SIZE, HINT_HAND_SIZE)
	_hint_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_hint_hand)
	_animate_swipe_hint()


## La manito aparece, se desliza en la dirección de la flecha actual y se desvanece (en loop).
func _animate_swipe_hint() -> void:
	if _hint_tween:
		_hint_tween.kill()
	var screen := get_viewport().get_visible_rect().size
	# Más abajo que el número de la cuenta regresiva (que está en el centro de la pantalla).
	var center := Vector2(screen.x * 0.5, screen.y * 0.74)
	var direction := Vector2.UP.rotated(_combo[_progress] * PI * 0.5)
	# El dibujo apunta con el dedo arriba a la izquierda: se corre para que el dedo quede
	# sobre el recorrido.
	var finger := Vector2(HINT_HAND_SIZE * 0.4, HINT_HAND_SIZE * 0.12)
	var from := center - direction * HINT_SWIPE_DISTANCE - finger
	var to := center + direction * HINT_SWIPE_DISTANCE - finger
	_hint_tween = _hint_hand.create_tween().set_loops()
	_hint_tween.tween_callback(func() -> void:
		_hint_hand.position = from
		_hint_hand.modulate.a = 0.0)
	_hint_tween.tween_property(_hint_hand, "modulate:a", 1.0, 0.2)
	_hint_tween.tween_property(_hint_hand, "position", to, 0.6) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN_OUT)
	_hint_tween.tween_property(_hint_hand, "modulate:a", 0.0, 0.25)
	_hint_tween.tween_interval(0.3)


func _hide_swipe_hint() -> void:
	if _hint_hand == null:
		return
	if _hint_tween:
		_hint_tween.kill()
	_hint_hand.queue_free()
	_hint_hand = null


## Muestra la recompensa en la pantalla de resultados (la calcula principal.gd).
func show_results(reward_text: String) -> void:
	_results_reward_label.text = reward_text


func _process(delta: float) -> void:
	match state:
		State.COUNTDOWN:
			_countdown_left -= delta
			var number := ceili(_countdown_left)
			if number > 0 and number != _last_countdown_number:
				_last_countdown_number = number
				_center_label.text = str(number)
				AudioManager.play_sfx("tick", 0.0)
			if _countdown_left <= 0.0:
				_begin_playing()
		State.PLAYING:
			time_left = maxf(time_left - delta, 0.0)
			if time_left <= 0.0:
				_finish()

	_time_bar.value = time_left
	_time_fill.bg_color = Color(0.9, 0.25, 0.2) if time_left <= time_warning else Color(0.3, 0.75, 1.0)
	if _error_flash > 0.0:
		_error_flash = maxf(_error_flash - delta * 3.0, 0.0)
		_combo_view.queue_redraw()


# ---------------------------------------------------------------- input

func _input(event: InputEvent) -> void:
	# Igual que en principal.gd: en el celular cada toque llega también como clic de mouse
	# "emulado". Se ignora la copia para no contar dos swipes.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	if event is InputEventScreenTouch:
		if event.index == 0:  # solo el primer dedo
			_on_pointer(event.pressed, event.position)
	elif event is InputEventScreenDrag:
		if event.index == 0:
			_on_pointer_moved(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_on_pointer(event.pressed, event.position)
	elif event is InputEventMouseMotion:
		_on_pointer_moved(event.position)
	elif event is InputEventKey and event.pressed and not event.echo:
		var direction := _key_to_direction(event.keycode)
		if direction >= 0:
			get_viewport().set_input_as_handled()
			_on_swipe(direction)


## El dedo se apoyó o se levantó.
func _on_pointer(pressed: bool, screen_position: Vector2) -> void:
	if pressed:
		_pressing = true
		_swipe_used = false
		_press_position = screen_position
	else:
		# Un swipe muy rápido puede no mandar eventos de arrastre: se revisa también al soltar.
		if _pressing and not _swipe_used:
			_try_swipe(screen_position)
		_pressing = false


## El dedo se movió. El swipe se cuenta apenas pasa la distancia mínima (no hace falta
## esperar a que se levante el dedo), así se siente más rápido.
func _on_pointer_moved(screen_position: Vector2) -> void:
	if _pressing and not _swipe_used:
		_try_swipe(screen_position)


## Si el dedo ya se movió lo suficiente, cuenta un swipe en la dirección dominante.
## Un solo swipe por toque: para la flecha siguiente hay que levantar el dedo.
func _try_swipe(screen_position: Vector2) -> void:
	var movement := screen_position - _press_position
	if movement.length() < swipe_min_distance:
		return
	_swipe_used = true
	if absf(movement.x) > absf(movement.y):
		_on_swipe(Direction.RIGHT if movement.x > 0.0 else Direction.LEFT)
	else:
		# En pantalla la Y crece hacia abajo.
		_on_swipe(Direction.DOWN if movement.y > 0.0 else Direction.UP)


func _key_to_direction(keycode: Key) -> int:
	match keycode:
		KEY_UP, KEY_W:
			return Direction.UP
		KEY_RIGHT, KEY_D:
			return Direction.RIGHT
		KEY_DOWN, KEY_S:
			return Direction.DOWN
		KEY_LEFT, KEY_A:
			return Direction.LEFT
	return -1


# ---------------------------------------------------------------- juego

func _begin_playing() -> void:
	state = State.PLAYING
	_center_label.text = "¡Ya!"
	var tween := _center_label.create_tween()
	tween.tween_property(_center_label, "modulate:a", 0.0, 0.5).set_delay(0.3)


func _on_swipe(direction: int) -> void:
	_flash_edge(direction)
	if state != State.PLAYING:
		return
	if direction == _combo[_progress]:
		_hide_swipe_hint()  # ya entendió el gesto
		_progress += 1
		_pollito.punch()
		_hit_bag()
		AudioManager.play_sfx("hit")
		_vibrate(hit_vibration_ms)
		if _progress >= _combo.size():
			_complete_combo()
	else:
		# Error: el combo vuelve a empezar (GDD 7.1).
		_progress = 0
		_error_flash = 1.0
		AudioManager.play_sfx("tick", 0.0)
		_vibrate(error_vibration_ms)
	_combo_view.queue_redraw()


func _complete_combo() -> void:
	var points := _combo.size() * round_number
	score += points
	var bonus := get_time_bonus()
	time_left = minf(time_left + bonus, max_time)
	combos_completed += 1
	AudioManager.play_sfx("upgrade", 0.0)
	_show_popup("+%d  (+%.1f s)" % [points, bonus], CURRENT_COLOR, _combo_view_center())

	if combos_completed % combos_per_round == 0:
		round_number += 1
		_show_popup("Ronda %d" % round_number, Color(1, 1, 1), _combo_view_center() + Vector2(0, 120), 48)
	_next_combo()
	_refresh_labels()


func _finish() -> void:
	state = State.RESULTS
	_pressing = false
	_hide_swipe_hint()
	AudioManager.play_sfx("timeout", 0.0)
	_results_score_label.text = "Puntaje: %d   (ronda %d)" % [score, round_number]
	_results_reward_label.text = ""
	_results_panel.visible = true
	ended.emit(score)


## Segundos que suma completar un combo en la ronda actual.
func get_time_bonus() -> float:
	return maxf(combo_time_bonus - time_bonus_decrease * (round_number - 1), min_time_bonus)


## Flechas que tiene un combo de la ronda indicada.
func get_combo_length(for_round: int) -> int:
	return mini(first_combo_length + for_round - 1, max_combo_length)


## Crea un combo al azar. Su largo depende de la ronda en la que se va a jugar
## (no de la ronda actual), porque los combos se crean antes, para mostrarlos en cola.
func _new_combo() -> Array[int]:
	var for_round := floori(float(_combos_generated) / combos_per_round) + 1
	_combos_generated += 1
	var combo: Array[int] = []
	for i in get_combo_length(for_round):
		combo.append(randi() % 4)
	return combo


func _next_combo() -> void:
	_combo = _queue.pop_front()
	_queue.append(_new_combo())
	_progress = 0
	_combo_view.queue_redraw()
	_queue_view.queue_redraw()


# ---------------------------------------------------------------- bolsa de entrenamiento

## Cubo gris de testeo (regla de NOTAS: modelo que falta = cubo gris).
func _create_bag() -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = BAG_SIZE
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.55, 0.55, 0.55)
	mesh.material = material
	var bag := MeshInstance3D.new()
	bag.name = "TrainingBag"
	bag.mesh = mesh
	return bag


## Aplastar y estirar (squash and stretch) cuando el pollito le pega.
func _hit_bag() -> void:
	if not is_instance_valid(_bag):
		return
	if _bag_tween:
		_bag_tween.kill()
	_bag.scale = Vector3(1.18, 0.85, 1.18)
	_bag_tween = _bag.create_tween()
	_bag_tween.tween_property(_bag, "scale", Vector3.ONE, 0.25) \
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- interfaz

func _build_ui() -> void:
	layer = 2  # por encima del HUD del juego (que está en la capa 1)

	# Control que tapa toda la pantalla: así los toques no llegan a los botones de abajo.
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_root)

	_build_edges()

	var top := VBoxContainer.new()
	top.name = "TopPanel"
	top.anchor_right = 1.0
	top.offset_left = 16.0
	top.offset_top = EDGE_WIDTH + 16.0
	top.offset_right = -16.0
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_theme_constant_override("separation", 10)
	_root.add_child(top)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(header)
	_round_label = _make_label("Ronda 1", 32, Color(1, 1, 1))
	_round_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_round_label)
	_score_label = _make_label("Puntaje 0", 32, CURRENT_COLOR)
	_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_score_label)

	_time_bar = ProgressBar.new()
	_time_bar.custom_minimum_size = Vector2(0, 30)
	_time_bar.show_percentage = false
	_time_bar.max_value = max_time
	_time_bar.value = start_time
	_time_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_time_bar.add_theme_stylebox_override("background", _make_box(Color(0.1, 0.08, 0.08, 0.75)))
	_time_fill = _make_box(Color(0.3, 0.75, 1.0))
	_time_bar.add_theme_stylebox_override("fill", _time_fill)
	top.add_child(_time_bar)

	# El combo y la cola se dibujan a mano (ver _draw_combo y _draw_queue).
	_combo_background = _make_box(Color(0, 0, 0, 0.5))
	_combo_view = Control.new()
	_combo_view.name = "ComboView"
	_combo_view.custom_minimum_size = Vector2(0, 150)
	_combo_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_combo_view.draw.connect(_draw_combo)
	top.add_child(_combo_view)

	_queue_view = Control.new()
	_queue_view.name = "QueueView"
	_queue_view.custom_minimum_size = Vector2(0, 52 * queue_size)
	_queue_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_queue_view.draw.connect(_draw_queue)
	top.add_child(_queue_view)

	var hint := _make_label("Deslizá el dedo en la dirección de cada flecha", 24, Color(1, 1, 1, 0.85))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	top.add_child(hint)

	# Número grande de la cuenta regresiva.
	_center_label = _make_label("", 150, Color(1, 1, 1))
	_center_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_root.add_child(_center_label)

	_build_results_panel()


## Franjas en los 4 bordes de la pantalla: marcan las direcciones (GDD 7.1) y se
## iluminan con cada swipe, para que el jugador vea qué dirección se tomó.
func _build_edges() -> void:
	for direction in 4:
		var edge := ColorRect.new()
		edge.color = EDGE_COLOR
		edge.modulate.a = 0.15
		edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		match direction:
			Direction.UP:
				edge.anchor_right = 1.0
				edge.offset_bottom = EDGE_WIDTH
			Direction.RIGHT:
				edge.anchor_left = 1.0
				edge.anchor_right = 1.0
				edge.anchor_bottom = 1.0
				edge.offset_left = -EDGE_WIDTH
			Direction.DOWN:
				edge.anchor_top = 1.0
				edge.anchor_right = 1.0
				edge.anchor_bottom = 1.0
				edge.offset_top = -EDGE_WIDTH
			Direction.LEFT:
				edge.anchor_bottom = 1.0
				edge.offset_right = EDGE_WIDTH
		_root.add_child(edge)
		_edges.append(edge)


func _build_results_panel() -> void:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.visible = false
	_root.add_child(center)
	_results_panel = center

	var panel := PanelContainer.new()
	var style := _make_box(Color(0.08, 0.06, 0.12, 0.92))
	style.set_content_margin_all(36)
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	panel.add_child(box)

	var title := _make_label("¡Fin del entrenamiento!", 40, Color(1, 1, 1))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(title)
	_results_score_label = _make_label("", 32, Color(1, 1, 1))
	_results_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_results_score_label)
	_results_reward_label = _make_label("", 40, CURRENT_COLOR)
	_results_reward_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_results_reward_label)

	var back_button := Button.new()
	back_button.name = "BackButton"
	back_button.text = "Volver"
	back_button.focus_mode = Control.FOCUS_NONE
	back_button.custom_minimum_size = Vector2(300, 90)
	back_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	back_button.add_theme_font_size_override("font_size", 32)
	# Amarillo para que se note que es un botón (el gris por defecto se pierde en el panel).
	back_button.add_theme_stylebox_override("normal", _make_box(CURRENT_COLOR))
	back_button.add_theme_stylebox_override("hover", _make_box(CURRENT_COLOR.lightened(0.2)))
	back_button.add_theme_stylebox_override("pressed", _make_box(CURRENT_COLOR.darkened(0.2)))
	for color_name in ["font_color", "font_hover_color", "font_pressed_color"]:
		back_button.add_theme_color_override(color_name, Color(0.1, 0.08, 0.05))
	back_button.pressed.connect(func() -> void: closed.emit())
	box.add_child(back_button)


func _refresh_labels() -> void:
	_round_label.text = "Ronda %d" % round_number
	_score_label.text = "Puntaje %d" % score


## Combo actual: flechas grandes. Verdes las acertadas, amarilla la que sigue y
## blancas las que faltan. Al equivocarse el fondo se pone rojo y la fila se sacude.
func _draw_combo() -> void:
	var view := _combo_view
	_combo_background.bg_color = Color(0, 0, 0, 0.5).lerp(Color(0.75, 0.1, 0.1, 0.8), _error_flash)
	_combo_background.draw(view.get_canvas_item(), Rect2(Vector2.ZERO, view.size))
	var count := _combo.size()
	if count == 0:
		return
	var slot := minf(view.size.x / count, view.size.y)
	var arrow_size := minf(slot * 0.75, 110.0)
	var shake := sin(Time.get_ticks_msec() * 0.06) * 14.0 * _error_flash
	var first_x := (view.size.x - slot * count) * 0.5 + slot * 0.5 + shake
	for i in count:
		var color := PENDING_COLOR
		var arrow_scale := 1.0
		if i < _progress:
			color = DONE_COLOR
		elif i == _progress:
			color = CURRENT_COLOR
			arrow_scale = 1.15
		var center := Vector2(first_x + slot * i, view.size.y * 0.5)
		_draw_arrow(view, center, arrow_size * arrow_scale, _combo[i], color)


## Combos siguientes, más chicos y transparentes, uno por renglón.
func _draw_queue() -> void:
	var view := _queue_view
	var arrow_size := 34.0
	var gap := 44.0
	for row in mini(queue_size, _queue.size()):
		var combo: Array = _queue[row]
		var first_x := (view.size.x - gap * (combo.size() - 1)) * 0.5
		for i in combo.size():
			var center := Vector2(first_x + gap * i, 26.0 + 52.0 * row)
			_draw_arrow(view, center, arrow_size, combo[i], QUEUE_COLOR)


func _draw_arrow(canvas: CanvasItem, center: Vector2, arrow_size: float, direction: int,
		color: Color) -> void:
	var points := PackedVector2Array()
	for point: Vector2 in ARROW_SHAPE:
		points.append(center + (point * arrow_size).rotated(direction * PI * 0.5))
	canvas.draw_colored_polygon(points, color)
	var outline := points.duplicate()
	outline.append(points[0])
	canvas.draw_polyline(outline, Color(0, 0, 0, 0.8), maxf(arrow_size * 0.05, 2.0), true)


## Ilumina el borde de la pantalla de la dirección del swipe.
func _flash_edge(direction: int) -> void:
	var edge := _edges[direction]
	edge.modulate.a = 0.85
	var tween := edge.create_tween()
	tween.tween_property(edge, "modulate:a", 0.15, 0.3)


func _combo_view_center() -> Vector2:
	return _combo_view.get_global_rect().get_center()


## Texto flotante que sube y se desvanece (igual que el de principal.gd).
func _show_popup(text: String, color: Color, center: Vector2, font_size: int = 36) -> void:
	var label := _make_label(text, font_size, color)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_root.add_child(label)
	label.size = Vector2(500, font_size * 1.5)
	label.position = center - label.size * 0.5 + Vector2(0, 90)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y + 80, 0.8) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.4).set_delay(0.4)
	tween.chain().tween_callback(label.queue_free)


func _make_label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 8)
	return label


func _make_box(color: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.set_corner_radius_all(10)
	return box


## No vibra si el jugador la apagó en Opciones.
func _vibrate(milliseconds: int) -> void:
	if milliseconds > 0 and Settings.is_vibration_enabled():
		Input.vibrate_handheld(milliseconds)
