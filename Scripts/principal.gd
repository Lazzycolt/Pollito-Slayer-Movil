extends Node3D
## Bucle de combate: tocar la pantalla hace que el pollito golpee al enemigo de turno.
##
## Cada fase tiene "sardines_per_stage" peleas contra sardinas y al final un jefe.
## En la pelea N aparecen N sardinas juntas (1, 2, 3... hasta 10) que comparten una sola
## barra de vida: cada sardina es una parte igual de la vida total, y cuando la barra baja de
## esa parte, una sardina sale volando. Al matar a todo el grupo se cobra el oro.
## Al matar al jefe se pasa a la fase siguiente: la vida y el oro crecen, y los jefes rotan
## Foca -> Manatí -> Lobo marino -> Orca -> Foca... (igual que en la planilla de balance).
## Los valores por defecto salen de Balance_Pollito_Slayer_Movil.xlsx (hoja Parámetros);
## se pueden cambiar desde el Inspector seleccionando el nodo Main.
##
## El jefe tiene "boss_time_limit" segundos: si no se lo mata a tiempo, se vuelve a la
## primera sardina de la fase (decidido en NOTAS, 10/10).
## Cada golpe muestra el daño flotando sobre el enemigo y hace vibrar el celular.
## Los sonidos y la música se piden al Autoload AudioManager (Scripts/audio_manager.gd):
## tema "battle" con las sardinas y "boss" con el jefe.
##
## Mejoras (pestaña Mejoras del HUD, Scripts/hud.gd): Gallinero = más daño por tap,
## Ring = más oro por enemigo. El HUD solo avisa con señales; acá se cobra y se sube de nivel.
## Energía (Scripts/energy.gd): se gasta para jugar minijuegos y se recarga sola con el tiempo,
## también con el juego cerrado. La pestaña Minijuegos abre el combo de swipes
## (Scripts/swipe_minigame.gd); mientras se juega, el combate queda en pausa.
## La partida se guarda sola (SaveGame, Scripts/save_game.gd) al terminar cada grupo, al
## comprar una mejora, al usar o ganar algo en un minijuego y al salir o minimizar la app;
## al abrir el juego se carga.
##
## Prestigio (Scripts/prestige.gd y Scripts/prestige_menu.gd): el botón "Prestigio" abre un
## menú para volver a la fase 1 a cambio de gemas (más gemas cuanto más lejos se llegó) y
## comprar mejoras permanentes con ellas. Mientras el menú está abierto, el combate queda en pausa.
##
## Pausa (Scripts/pause_menu.gd): el botón "Menú" de arriba a la derecha (o el botón "atrás"
## del celular) abre la pausa, con Continuar, Opciones y Salir al menú. Salir guarda la partida
## y vuelve a Escenas/MainMenu.tscn.
##
## Videos con recompensa (monetización, Scripts/ad_manager.gd): los botones de arriba a la
## izquierda muestran un video y, si se ve completo, dan oro (el de una fase entera de
## sardinas) o rellenan la energía. Cada uno tiene su propio cooldown (5 min), que se guarda
## en la partida. Mientras se ve el video, el combate queda en pausa.
##
## Premios diarios (Scripts/daily_rewards.gd): la ruleta diaria (fila de la pestaña Minijuegos,
## pantalla en Scripts/daily_wheel.gd) da oro, energía o gemas una vez por día, y una tirada más
## con video. El premio por entrar cada día (Scripts/daily_login_menu.gd) sube con la racha
## (días 1 a 10, después vuelve al 1); si se corta, se puede recuperar con un video.
## Los videos son siempre opcionales. El oro de los dos se mide en sardinas de la fase actual.
##
## Controles: tap / clic izquierdo en cualquier parte que no sea un botón = golpe.
## Barra espaciadora = golpe (para probar en la PC).

const SARDINE_SCENE := preload("res://Escenas/Jefes/Sardina.tscn")
## Orden de los jefes; después de la orca vuelve a empezar.
const BOSS_SCENES := [
	preload("res://Escenas/Jefes/Foca.tscn"),
	preload("res://Escenas/Jefes/Manati.tscn"),
	preload("res://Escenas/Jefes/Lobo.tscn"),
	preload("res://Escenas/Jefes/Orca.tscn"),
]
## Nombres de los jefes, en el orden de BOSS_SCENES (foca, manatí, lobo marino y orca).
const BOSS_NAMES := ["Foca Retriever", "Queen Mermati", "Oficial Javier Miguel", "Orca Nostra"]
const SWIPE_MINIGAME_SCENE := preload("res://Escenas/Minigames/SwipeMinigame.tscn")
## Escena a la que se vuelve con "Salir al menú" en la pausa.
const MAIN_MENU_SCENE := "res://Escenas/MainMenu.tscn"

@export_group("Enemigos")
## Vida de una sardina en la fase 1.
@export var sardine_base_health := 10.0
## Multiplicador de vida por fase (1,55 = +55 % por fase).
@export var health_growth := 1.55
## Vida del jefe = vida de UNA sardina de esa fase × este número.
## Ojo: la pelea 10 tiene 10 sardinas (10 × la vida), así que con 8 el jefe es más fácil.
@export var boss_health_multiplier := 8.0
## Peleas contra sardinas antes del jefe.
@export var sardines_per_stage := 10
## Segundos de espera entre que el último enemigo sale volando y aparece el siguiente grupo.
@export var respawn_delay := 0.8
## Monedas que caen en la arena por grupo de sardinas (se reparten entre las sardinas, al
## menos 1 cada una) y las que caen al morir un jefe. Son solo visuales: el oro es el mismo.
@export var coins_per_wave := 10
@export var boss_coins := 24
## Separación entre sardinas cuando aparecen varias juntas (metros).
@export var sardine_spacing := 0.7
## Velocidad con la que salen volando los enemigos al morir (metros por segundo).
@export var launch_speed := 9.0

## Segundos para matar al jefe antes de volver a la primera sardina de la fase.
@export var boss_time_limit := 30.0
## Debajo de estos segundos el temporizador se pone rojo.
@export var boss_time_warning := 10.0

@export_group("Cámara")
## Zoom para cada jefe, en el mismo orden que BOSS_SCENES (Foca, Manatí, Lobo marino, Orca).
## 1 = como está en la escena. Con 2, la cámara y el pollito quedan al doble de distancia
## del centro de la arena (los jefes grandes entran en pantalla y el pollito no queda adentro).
@export var boss_camera_zoom: Array[float] = [1.0, 1.1, 1.25, 2.8]
## Segundos que tarda la cámara en alejarse o volver.
@export var camera_zoom_time := 0.8
## Sacudida de la cámara cuando cae el jefe (intro): cuánto se mueve (metros, con zoom 1),
## cuánto dura y cuánto espera a que el jefe termine de aparecer.
@export var boss_shake_strength := 0.12
@export var boss_shake_time := 0.35
@export var boss_shake_delay := 0.25
## Radio del anillo de polvo de la intro del jefe (metros, con zoom 1; se escala con el zoom).
@export var boss_dust_radius := 1.3

@export_group("Oro")
## Oro que da una sardina en la fase 1.
@export var sardine_base_gold := 5.0
## Multiplicador de oro por fase.
@export var gold_growth := 1.45
## Oro del jefe = oro de la sardina de esa fase × este número.
@export var boss_gold_multiplier := 5.0

@export_group("Mejora de daño")
## Daño por tap con la mejora en nivel 0.
@export var base_damage := 1.0
## Cada nivel multiplica el daño por este número.
@export var damage_growth := 1.12
## Costo para pasar del nivel 0 al 1.
@export var upgrade_base_cost := 10.0
## Cada nivel multiplica el costo por este número.
@export var upgrade_cost_growth := 1.15

@export_group("Ring (oro)")
## Costo para pasar el ring del nivel 0 al 1.
@export var ring_base_cost := 15.0
## Cada nivel multiplica el costo por este número.
@export var ring_cost_growth := 1.18
## Oro extra por nivel (0,1 = cada nivel suma un 10 % al oro de los enemigos).
@export var ring_gold_bonus := 0.1

@export_group("Energía")
## Energía máxima (GDD 4.7).
@export var max_energy := 5
## Minutos para recargar 1 punto de energía. Para probar rápido, poné algo como 0.1 (6 s).
@export var energy_minutes_per_point := 20.0

@export_group("Minijuego de swipes")
## Energía que cuesta jugarlo.
@export var minigame_energy_cost := 1
## Recompensa: oro = puntaje × oro de una sardina de la fase actual × este número.
## Así el premio crece con el juego (en la fase 20 vale lo mismo que en la 1, en proporción).
@export var minigame_gold_per_point := 1.0

@export_group("Videos con recompensa")
## Minutos de espera para volver a ver cada video (NOTAS 10/10: 5 minutos).
## Para probar rápido, poné algo como 0.1 (6 s).
@export var ad_cooldown_minutes := 5.0
## Premio del video por oro = oro de una sardina de la fase actual × este número.
## 55 = todas las sardinas de una fase (1 + 2 + ... + 10), así el premio crece con el juego.
@export var ad_gold_sardines := 55.0

@export_group("Prestigio")
## Fase mínima para poder hacer prestigio.
@export var prestige_min_stage := 5
## Gemas por cada fase a partir de la mínima (con 1: fase 5 = 1 gema, fase 10 = 6 gemas).
@export var gems_per_stage := 1
## Multiplicador de daño del golpe crítico (mejora "Golpe crítico").
@export var crit_damage_multiplier := 3.0

@export_group("Guardado")
## Marcalo para empezar de cero la próxima vez que se ejecute (borra el guardado).
## Acordate de desmarcarlo después, si no nunca se va a cargar la partida.
@export var reset_save_on_start := false

@export_group("Sensaciones")
## Milisegundos de vibración en cada golpe (0 = sin vibración).
@export var hit_vibration_ms := 15
## Milisegundos de vibración al matar a un enemigo.
@export var kill_vibration_ms := 60

@onready var camera: Camera3D = $Camera
@onready var enemy_spawn: Node3D = $Showcase
@onready var pollito: Node3D = $Pollito
@onready var hud: Hud = $HUD

## Fase actual (empieza en 1).
var stage := 1
## Pelea dentro de la fase: de 1 a sardines_per_stage son sardinas; la siguiente es el jefe.
var fight := 1
var gold := 0.0
## Fase más alta a la que se llegó alguna vez (no vuelve a 1 con el prestigio). Sirve para
## mostrar el cartel de fase nueva solo la primera vez que se llega a cada fase.
var best_stage := 1
## Oro ya sumado a "gold" que todavía viene volando en monedas: el contador muestra
## gold - _pending_gold y sube a medida que llegan (ver _on_coin_collected).
var _pending_gold := 0.0
## Nivel del gallinero (mejora de daño por tap).
var damage_level := 0
## Nivel del ring (mejora de oro).
var ring_level := 0
## Energía para los minijuegos (se crea en _ready con los valores del Inspector).
var energy: Energy
## Minijuego abierto en este momento (null si no se está jugando ninguno).
var minigame: SwipeMinigame = null
var _minigame_score := 0
var _minigame_completed := false
## Gemas y mejoras de prestigio (se crea en _ready con los valores del Inspector).
var prestige: Prestige
## Menú de prestigio abierto en este momento (null si está cerrado).
var prestige_menu: PrestigeMenu = null
## Menú de pausa abierto en este momento (null si está cerrado).
var pause_menu: PauseMenu = null
## Hora (Unix) desde la que se puede volver a ver cada video. 0 = ya se puede.
## Se guarda en la partida, así cerrar y abrir la app no saltea el cooldown.
var ad_ready_at := {"gold": 0.0, "energy": 0.0}
## Ruleta diaria y premio por racha de días (qué se usó y qué toca hoy).
var daily := DailyRewards.new()
## Pantalla de la ruleta abierta (null si está cerrada).
var daily_wheel: DailyWheel = null
## Cartel del premio diario abierto (null si está cerrado).
var login_menu: DailyLoginMenu = null
## Si había un video cargado la última vez que se actualizó el cartel del premio diario.
var _login_ad_ready := false

## Contadores de la sesión actual para analíticas (se mandan y resetean al cerrar sesión).
var _session_taps := 0
var _session_start_msec := 0
var _total_minutes_played := 0.0
var _last_prestige_minutes := 0.0
## True mientras el juego está en segundo plano por un video (no cuenta como fin de sesión).
var _paused_for_ad := false

## Enemigos de turno que siguen vivos (vacío mientras aparece el grupo siguiente).
var enemies: Array[Node3D] = []
## Cuántos enemigos tenía el grupo al aparecer (1 en la pelea del jefe).
var wave_size := 1
## Vida del grupo entero (todas las sardinas juntas, o el jefe).
var enemy_health := 0.0
var enemy_max_health := 1.0
## Zoom actual de la cámara (1 = posición original de la escena).
var current_zoom := 1.0
var _camera_base_position := Vector3.ZERO
var _pollito_base_position := Vector3.ZERO
var _zoom_tween: Tween
## Segundos que le quedan al jugador para matar al jefe (solo cuenta en la pelea del jefe).
var boss_time_left := 0.0
## Segundos que le quedan a la intro del jefe (el cartel "¡JEFE!"): mientras tanto el
## temporizador no corre, así no se pierde tiempo leyendo.
var _boss_intro_left := 0.0
var _shake_tween: Tween
## Si ya arrancó la alarma de los últimos segundos del jefe en esta pelea.
var _boss_alert_started := false

## Tutorial (Scripts/tutorial.gd): qué consejos ya se vieron. Cuándo aparece cada uno lo
## decide _update_tutorial(); el globo lo dibuja el HUD.
var tutorial := Tutorial.new()
## Golpes dados desde que apareció el consejo "tocá para pegar" (se va a los 3).
var _tutorial_taps := 0
## Golpes que hay que dar para que se vaya el consejo de pegar.
const TUTORIAL_TAPS_NEEDED := 3
## Segundos que se ven los consejos que no esperan una acción (jefe, timeout).
const TUTORIAL_INFO_SECONDS := 6.0


func _ready() -> void:
	hud.building_buy_requested.connect(_on_building_buy_requested)
	hud.minigame_requested.connect(_on_minigame_pressed)
	hud.wheel_requested.connect(_on_wheel_pressed)
	hud.prestige_requested.connect(_on_prestige_button_pressed)
	hud.pause_requested.connect(_on_pause_pressed)
	hud.ad_requested.connect(_on_ad_requested)
	hud.tab_opened.connect(_on_tab_opened)
	hud.coin_collected.connect(_on_coin_collected)
	energy = Energy.new(max_energy, energy_minutes_per_point * 60.0)
	prestige = Prestige.new(prestige_min_stage, gems_per_stage)
	if reset_save_on_start:
		SaveGame.delete()
	_load_game()
	_session_start_msec = Time.get_ticks_msec()
	_camera_base_position = camera.position
	_pollito_base_position = pollito.position
	_spawn_wave()
	_update_hud()
	_emit_session_start()


func _emit_session_start() -> void:
	if not Analytics.is_identified:
		await Analytics.identified
		if not is_inside_tree():
			return
	Analytics.track_event("session_start", {
		"stage": stage,
		"prestige_count": prestige.count,
	})


## Godot avisa con notificaciones cuando la app se cierra o pasa a segundo plano.
## En el celular casi nunca se "cierra" el juego: se minimiza y el sistema lo mata después,
## por eso se guarda también al pausar.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		# El video de AdMob se abre en otra pantalla y Android pausa el juego: eso no es
		# salir del juego, así que se guarda pero la sesión sigue (no se manda session_end).
		if what == NOTIFICATION_APPLICATION_PAUSED and AdManager.is_showing():
			_paused_for_ad = true
		else:
			_flush_session_analytics()
		_save_game()
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		if _paused_for_ad:
			_paused_for_ad = false  # volvió del video: sigue la misma sesión
		else:
			_session_start_msec = Time.get_ticks_msec()
			_emit_session_start()
	# Botón "atrás" de Android (en el proyecto está desactivado que cierre la app solo:
	# "Quit On Go Back"). Cierra lo que esté abierto o, si no hay nada, abre la pausa.
	elif what == NOTIFICATION_WM_GO_BACK_REQUEST:
		if is_pause_menu_open():
			pause_menu.go_back()
		elif daily_wheel != null:
			daily_wheel.go_back()
		elif login_menu != null:
			pass  # el premio diario se cierra cobrándolo (no se pierde por tocar "atrás")
		elif is_prestige_menu_open():
			_on_prestige_menu_closed()
		else:
			_on_pause_pressed()


func _process(delta: float) -> void:
	# La energía se recarga sola: se revisa todos los frames (es una cuenta muy barata)
	# y se actualiza el texto con la cuenta regresiva hasta el próximo punto.
	energy.update()
	_update_energy_ui()
	_update_daily()
	# Si desactivaron el tutorial desde Opciones (en la pausa), se saca el consejo que había.
	if tutorial.current != "" and not Tutorial.is_enabled():
		tutorial.current = ""
		hud.hide_tip()

	# Con el minijuego o el menú de prestigio abiertos el combate está en pausa
	# (el tiempo del jefe no corre, y la alarma de los últimos segundos tampoco).
	AudioManager.set_sfx_paused("boss_alert", is_combat_paused())
	if is_combat_paused():
		return
	if not is_boss_fight() or enemies.is_empty():
		return
	if _boss_intro_left > 0.0:
		_boss_intro_left -= delta
		return
	boss_time_left = maxf(boss_time_left - delta, 0.0)
	_update_timer_label()
	# Cuando el temporizador se pone rojo, suena la alarma (dura lo mismo que boss_time_warning).
	if boss_time_left <= boss_time_warning and boss_time_left > 0.0 and not _boss_alert_started:
		_boss_alert_started = true
		AudioManager.play_sfx("boss_alert", 0.0)
	if boss_time_left <= 0.0:
		_on_boss_timeout()


func _unhandled_input(event: InputEvent) -> void:
	# En el celular, Godot convierte cada toque también en un clic de mouse "emulado"
	# (y viceversa si se activa la opción contraria). Esos eventos copiados tienen
	# device = DEVICE_ID_EMULATION: se ignoran para no pegar dos veces por tap.
	if event.device == InputEvent.DEVICE_ID_EMULATION:
		return
	# Durante el minijuego los toques son swipes (los maneja SwipeMinigame) y con el menú
	# de prestigio abierto los toques son para sus botones.
	if is_combat_paused():
		return
	var is_tap := false
	# Dónde se tocó (para que las estrellitas salgan debajo del dedo); la barra espaciadora
	# no tiene posición, así que ahí salen de la sardina.
	var tap_position := Vector2.INF
	if event is InputEventScreenTouch and event.pressed:
		is_tap = not _is_over_ui(event.position)
		tap_position = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		is_tap = not _is_over_ui(event.position)
		tap_position = event.position
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		is_tap = true
	if is_tap:
		get_viewport().set_input_as_handled()
		_attack(tap_position)


# ---------------------------------------------------------------- combate

## "tap_position" es el punto de la pantalla que se tocó (Vector2.INF si fue con el teclado).
func _attack(tap_position := Vector2.INF) -> void:
	_session_taps += 1
	pollito.punch()
	if enemies.is_empty():
		return  # el golpe se ve igual, pero no hay a quién pegarle
	if tutorial.current == "tap":
		_tutorial_taps += 1
		if _tutorial_taps >= TUTORIAL_TAPS_NEEDED:
			_finish_tutorial("tap")
	var damage := get_damage()
	# Golpe crítico (mejora de prestigio): a veces el golpe pega varias veces más fuerte.
	var is_crit := randf() < prestige.get_crit_chance()
	if is_crit:
		damage *= crit_damage_multiplier
	enemy_health = maxf(enemy_health - damage, 0.0)
	var target: Node3D = enemies.back()  # siempre se le pega a la que va a salir volando
	target.hit(is_crit)
	_spawn_hit_sparks(target, is_crit, tap_position)
	AudioManager.play_sfx("crit_hit" if is_crit else "hit")
	_show_damage_number(damage, target, is_crit)
	_vibrate(hit_vibration_ms)

	# Cada sardina vale una parte igual de la vida del grupo: mientras la vida que queda
	# alcance para menos sardinas de las que hay, sale volando una.
	var share := enemy_max_health / wave_size
	while not enemies.is_empty() and enemy_health <= share * (enemies.size() - 1) + 0.0001:
		_launch_enemy(enemies.pop_back())
	if enemies.is_empty():
		_finish_wave()
	_update_hud()


## Estrellitas del golpe. Salen donde se tocó la pantalla, a la misma distancia de la cámara
## que el enemigo golpeado (se proyecta el toque sobre un plano que pasa por el enemigo y
## mira a la cámara): así cada golpe cae en otro lugar, pero se ven del tamaño de la pelea.
## Sin toque (barra espaciadora) salen del enemigo, del lado que mira al pollito.
## Se escalan con el zoom para que se vean igual de grandes con los jefes.
func _spawn_hit_sparks(target: Node3D, is_crit: bool, tap_position := Vector2.INF) -> void:
	var at := Vector3.ZERO
	var plane := Plane(-camera.global_transform.basis.z, target.global_position)
	var on_plane: Variant = null
	if tap_position.is_finite():
		on_plane = plane.intersects_ray(camera.project_ray_origin(tap_position),
			camera.project_ray_normal(tap_position))
	if on_plane != null:
		at = on_plane
	else:
		var toward_pollito := pollito.global_position - target.global_position
		toward_pollito.y = 0.0
		at = target.global_position + Vector3.UP * 0.3 * current_zoom
		at += toward_pollito.normalized() * 0.3 * current_zoom
	HitFlash.spawn(self, at, current_zoom, is_crit)
	HitSparks.spawn(self, at, current_zoom, is_crit)


## Manda a volar a un enemigo lejos del pollito y lo borra cuando termina el vuelo.
func _launch_enemy(dead_enemy: Node3D) -> void:
	var away := dead_enemy.global_position - pollito.global_position
	away.y = 0.0
	away = away.normalized()
	var side := away.cross(Vector3.UP) * randf_range(-0.6, 0.6)
	dead_enemy.died.connect(dead_enemy.queue_free)
	_drop_coins(dead_enemy)
	# Con la cámara alejada, el vuelo tiene que ser más largo para salir de pantalla.
	dead_enemy.launch(away + side + Vector3.UP * 0.9, launch_speed * current_zoom)
	AudioManager.play_sfx("launch")
	_vibrate(kill_vibration_ms)


## Deja monedas en la arena donde estaba el enemigo que murió (antes de que salga volando).
## Con el jefe cae un montón, más desparramado.
func _drop_coins(dead_enemy: Node3D) -> void:
	if camera.is_position_behind(dead_enemy.global_position):
		return
	var screen_position := camera.unproject_position(dead_enemy.global_position)
	if is_boss_fight():
		hud.drop_coins(screen_position, boss_coins, 160.0)
	else:
		hud.drop_coins(screen_position, maxi(1, roundi(coins_per_wave / float(wave_size))))
	# Un puñado de arena salta donde caen las monedas (más grande con el jefe).
	DustPuff.spawn_sand(self, dead_enemy.global_position,
		current_zoom * (2.0 if is_boss_fight() else 1.0))


## Llegó una moneda al contador: se muestra su parte del oro.
func _on_coin_collected(value: float) -> void:
	_pending_gold = maxf(_pending_gold - value, 0.0)
	if _pending_gold < 0.5:
		_pending_gold = 0.0
	hud.set_gold(format_number(gold - _pending_gold))


## Se terminó el grupo: se cobra el oro y, después de una pausa, aparece el siguiente.
func _finish_wave() -> void:
	var was_boss := is_boss_fight()
	if was_boss:
		Analytics.add_stat("bosses-defeated")
		Analytics.track_event("boss_defeated", {
			"boss_name": BOSS_NAMES[_boss_index()],
			"stage": stage,
			"time_left": snappedf(boss_time_left, 0.1),
		})
	_stop_boss_alert()
	if tutorial.current == "first_boss":
		_finish_tutorial("first_boss")  # le ganaron al jefe: ya no hace falta el consejo
	var reward := get_enemy_gold() * wave_size
	# El oro se suma ya (así no se pierde si se sale en medio de la animación), pero el
	# contador lo va mostrando a medida que llegan las monedas.
	gold += reward
	_pending_gold += reward
	if hud.collect_coins(reward) == 0:
		_pending_gold = 0.0
	AudioManager.play_sfx("gold", 0.0)
	_show_popup("+%s oro" % format_number(reward), Color(1.0, 0.85, 0.2), _screen_center())
	_update_hud()

	await get_tree().create_timer(respawn_delay).timeout
	var previous_stage := stage
	_advance_fight()
	if stage != previous_stage:
		_on_stage_changed()
	_spawn_wave()  # también guarda la partida (con best_stage ya actualizado)
	_update_hud()


## Se pasó a la fase siguiente (le ganaron al jefe): suena la fanfarria y, si es la primera
## vez que se llega, aparece el cartel "¡Fase N!".
func _on_stage_changed() -> void:
	var is_record := stage > best_stage
	best_stage = maxi(best_stage, stage)
	if is_record:
		Analytics.track_event("stage_reached", {"stage": stage, "best_stage": best_stage})
		Analytics.set_player_prop("best_stage", best_stage)
	hud.show_stage_banner(stage, is_record)
	AudioManager.play_sfx("stage_up", 0.0)


## Se acabó el tiempo del jefe: se va de la arena y se vuelve a la primera sardina de la fase.
func _on_boss_timeout() -> void:
	var boss: Node3D = enemies.pop_back()
	Analytics.track_event("boss_failed", {
		"boss_name": BOSS_NAMES[_boss_index()],
		"stage": stage,
		"health_left": snappedf(enemy_health, 0.1),
	})
	_show_popup("¡Se acabó el tiempo!", Color(1.0, 0.35, 0.3), _screen_center())
	# Tutorial: la primera vez que se escapa un jefe se explica qué hacer (reemplaza al
	# consejo del jefe, si seguía en pantalla).
	_finish_tutorial("first_boss")
	if tutorial.can_show("boss_timeout"):
		_show_tutorial("boss_timeout",
			"Volvés al principio de la fase. Mejorá los edificios y volvé a intentarlo.",
			"buy_coop", TUTORIAL_INFO_SECONDS)
	_stop_boss_alert()
	AudioManager.play_sfx("timeout", 0.0)
	_vibrate(kill_vibration_ms)
	var tween := boss.create_tween()
	tween.tween_property(boss, "scale", boss.scale * 0.01, 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_callback(boss.queue_free)
	_update_hud()

	await get_tree().create_timer(0.6).timeout
	fight = 1
	_spawn_wave()
	_update_hud()


## Pasa a la pelea siguiente; después del jefe empieza una fase nueva.
func _advance_fight() -> void:
	fight += 1
	if fight > sardines_per_stage + 1:
		fight = 1
		stage += 1


## Hace aparecer el grupo de la pelea actual: N sardinas en la pelea N, o el jefe.
func _spawn_wave() -> void:
	var scene: PackedScene = BOSS_SCENES[_boss_index()] if is_boss_fight() else SARDINE_SCENE
	wave_size = 1 if is_boss_fight() else fight
	enemies.clear()
	_set_zoom(_get_fight_zoom())
	for i in wave_size:
		var new_enemy: Node3D = scene.instantiate()
		enemy_spawn.add_child(new_enemy)
		new_enemy.position = _wave_position(i)
		_face_pollito(new_enemy)
		new_enemy.appear()
		enemies.append(new_enemy)
	enemy_max_health = get_enemy_max_health() * wave_size
	enemy_health = enemy_max_health
	boss_time_left = get_boss_time_limit()
	_save_game()  # se guarda al empezar cada pelea (la vida a medias no se guarda)
	_stop_boss_alert()

	# Sonido de entrada y tema musical según quién aparece.
	if is_boss_fight():
		AudioManager.play_sfx("boss_appear", 0.0)
		_play_boss_intro()
	else:
		AudioManager.play_sfx("appear")
	_play_fight_music()


## Intro del jefe: cartel "¡JEFE!" con el nombre y, cuando termina de aparecer, una
## sacudida corta de la cámara, como si cayera con fuerza. Es corta (un segundo) porque
## después de cada prestigio se ven muchos jefes seguidos.
func _play_boss_intro() -> void:
	_boss_intro_left = hud.show_boss_banner(BOSS_NAMES[_boss_index()])
	await get_tree().create_timer(boss_shake_delay).timeout
	_shake_camera(boss_shake_strength * current_zoom, boss_shake_time)
	_vibrate(kill_vibration_ms)
	# Anillo de polvo a ras del piso alrededor del jefe, como si cayera pesado.
	if not enemies.is_empty():
		DustPuff.spawn_ring(self, enemies.back().global_position, boss_dust_radius * current_zoom)


## Sacude la cámara: saltos al azar que se van achicando hasta volver al centro.
## Usa h_offset y v_offset (corren la imagen sin mover la cámara), así no choca con el
## Tween del zoom, que mueve la posición.
func _shake_camera(strength: float, duration: float) -> void:
	if _shake_tween:
		_shake_tween.kill()
	_shake_tween = create_tween()
	var steps := 8
	for i in steps:
		var fade := 1.0 - float(i) / steps
		_shake_tween.tween_property(camera, "h_offset", randf_range(-1.0, 1.0) * strength * fade,
			duration / steps)
		_shake_tween.parallel().tween_property(camera, "v_offset",
			randf_range(-1.0, 1.0) * strength * fade, duration / steps)
	_shake_tween.tween_property(camera, "h_offset", 0.0, 0.05)
	_shake_tween.parallel().tween_property(camera, "v_offset", 0.0, 0.05)


## Tema musical de la pelea actual: "boss" con el jefe y "battle" con las sardinas.
func _play_fight_music() -> void:
	AudioManager.play_music("boss" if is_boss_fight() else "battle")


## Corta la alarma de los últimos segundos del jefe (murió, se escapó o empieza otra pelea).
func _stop_boss_alert() -> void:
	_boss_alert_started = false
	AudioManager.stop_sfx("boss_alert")


## Al salir de la escena (volver al menú) la alarma no tiene que seguir sonando: el
## AudioManager es un Autoload y sigue vivo.
func _exit_tree() -> void:
	AudioManager.stop_sfx("boss_alert")


## Zoom de cámara de la pelea actual (1 con las sardinas, el de la lista con cada jefe).
func _get_fight_zoom() -> float:
	if is_boss_fight() and _boss_index() < boss_camera_zoom.size():
		return boss_camera_zoom[_boss_index()]
	return 1.0


## Aleja (o acerca) la cámara y el pollito respecto del centro de la arena, donde está el
## enemigo. Se escala la posición original: la cámara mira para el mismo lado y el encuadre
## es el mismo, solo que más lejos.
func _set_zoom(zoom: float) -> void:
	if is_equal_approx(zoom, current_zoom):
		return
	current_zoom = zoom
	if _zoom_tween:
		_zoom_tween.kill()
	_zoom_tween = create_tween().set_parallel() \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_zoom_tween.tween_property(camera, "position", _camera_base_position * zoom, camera_zoom_time)
	_zoom_tween.tween_property(pollito, "position", _pollito_base_position * zoom, camera_zoom_time)


## Gira al enemigo (solo sobre el eje vertical) para que mire al pollito.
## Todos los modelos miran hacia +Z local; por eso se usa look_at con use_model_front = true.
## (El modelo de la sardina mira hacia -X, así que en Sardina.tscn el nodo Model está girado 90°.)
func _face_pollito(target: Node3D) -> void:
	var look_point := pollito.global_position
	look_point.y = target.global_position.y  # sin inclinarse hacia arriba o abajo
	if target.global_position.distance_to(look_point) > 0.01:
		target.look_at(look_point, Vector3.UP, true)


## Posición de la sardina número i dentro del grupo, en espiral (como las semillas de un
## girasol): la primera en el centro y las demás alrededor, sin pisarse.
func _wave_position(i: int) -> Vector3:
	const GOLDEN_ANGLE := 2.39996
	var radius := sardine_spacing * sqrt(float(i))
	return Vector3(cos(i * GOLDEN_ANGLE), 0.0, sin(i * GOLDEN_ANGLE)) * radius


## Segundos para matar al jefe (el del Inspector más la mejora "Reloj de arena").
func get_boss_time_limit() -> float:
	return boss_time_limit + prestige.get_extra_boss_time()


func is_boss_fight() -> bool:
	return fight > sardines_per_stage


func _boss_index() -> int:
	return (stage - 1) % BOSS_SCENES.size()


# ---------------------------------------------------------------- fórmulas (como en la planilla)

## Vida de una sardina de la fase actual (o la del jefe, si es la pelea del jefe).
func get_enemy_max_health() -> float:
	var health := sardine_base_health * pow(health_growth, stage - 1)
	return health * boss_health_multiplier if is_boss_fight() else health


## Oro de una sardina de la fase actual (o el del jefe).
func get_enemy_gold() -> float:
	var reward := sardine_base_gold * pow(gold_growth, stage - 1)
	if is_boss_fight():
		reward *= boss_gold_multiplier
	return roundf(reward * get_gold_multiplier())


## Oro de UNA sardina de la fase actual (con el bonus del ring), aunque se esté peleando
## con el jefe. Se usa como unidad para la recompensa de los minijuegos.
func get_sardine_gold() -> float:
	return roundf(sardine_base_gold * pow(gold_growth, stage - 1) * get_gold_multiplier())


## Multiplicador total del oro: el del ring por el de la mejora "Pico de oro" del prestigio.
func get_gold_multiplier() -> float:
	return get_ring_multiplier() * prestige.get_gold_multiplier()


## Multiplicador de oro del ring (nivel 0 = ×1, nivel 3 con 10 % = ×1,3).
func get_ring_multiplier(level: int = -1) -> float:
	if level < 0:
		level = ring_level
	return 1.0 + ring_gold_bonus * level


func get_ring_cost() -> float:
	return roundf(ring_base_cost * pow(ring_cost_growth, ring_level))


## Daño por tap en un nivel de mejora (sin argumento = el nivel actual).
## Incluye la mejora "Puños de T-rex" del prestigio (no incluye el golpe crítico).
func get_damage(level: int = -1) -> float:
	if level < 0:
		level = damage_level
	return base_damage * pow(damage_growth, level) * prestige.get_damage_multiplier()


func get_upgrade_cost() -> float:
	return roundf(upgrade_base_cost * pow(upgrade_cost_growth, damage_level))


# ---------------------------------------------------------------- mejora

## El HUD avisa qué edificio se quiere comprar ("coop" = gallinero, "ring" = ring).
func _on_building_buy_requested(building: String) -> void:
	if building == "coop":
		_on_upgrade_pressed()
	elif building == "ring":
		_on_ring_pressed()


func _on_upgrade_pressed() -> void:
	var cost := get_upgrade_cost()
	if gold < cost:
		return
	gold -= cost
	damage_level += 1
	Analytics.track_event("upgrade_bought", {
		"building": "henhouse",
		"level": damage_level,
		"stage": stage,
	})
	_finish_tutorial("first_upgrade")
	AudioManager.play_sfx("upgrade", 0.0)
	_save_game()
	_update_hud()


func _on_ring_pressed() -> void:
	var cost := get_ring_cost()
	if gold < cost:
		return
	gold -= cost
	ring_level += 1
	Analytics.track_event("upgrade_bought", {
		"building": "ring",
		"level": ring_level,
		"stage": stage,
	})
	AudioManager.play_sfx("upgrade", 0.0)
	_save_game()
	_update_hud()


# ---------------------------------------------------------------- minijuego

func is_minigame_active() -> bool:
	return minigame != null


## Los minijuegos se desbloquean al vencer al primer jefe (pasar a la fase 2) y quedan
## desbloqueados después de un prestigio. No se guarda aparte: sale de la fase y del prestigio.
func is_minigames_unlocked() -> bool:
	return stage > 1 or prestige.count > 0


## Se puede abrir el minijuego si alcanza la energía y hay una pelea en curso (no en la
## pausa entre un grupo y el siguiente, para que no aparezcan enemigos a mitad del minijuego).
func can_start_minigame() -> bool:
	return is_minigames_unlocked() and not is_minigame_active() and not enemies.is_empty() \
		and energy.current >= minigame_energy_cost


func _on_minigame_pressed() -> void:
	if not can_start_minigame() or not energy.spend(minigame_energy_cost):
		return
	_minigame_score = 0
	_minigame_completed = false
	Analytics.track_event("minigame_started", {
		"stage": stage,
		"energy_left": energy.current,
	})
	_save_game()  # la energía gastada queda guardada aunque se cierre la app en el minijuego

	# El combate queda en pausa: se esconden los enemigos y el HUD, y la cámara vuelve
	# al zoom normal (con la orca está muy lejos y la bolsa se vería chiquita).
	hud.visible = false
	enemy_spawn.visible = false
	_set_zoom(1.0)
	AudioManager.play_sfx("appear")
	AudioManager.play_music("minigame")

	minigame = SWIPE_MINIGAME_SCENE.instantiate()
	add_child(minigame)
	minigame.ended.connect(_on_minigame_ended)
	minigame.closed.connect(_on_minigame_closed)
	minigame.start(pollito, self, enemy_spawn.global_position)
	# Tutorial (paso 6): la primera vez, una manito muestra el gesto. No usa el globo del
	# HUD (que está escondido durante el minijuego), así que se da por visto enseguida.
	if Tutorial.is_enabled() and not tutorial.is_seen("swipe"):
		minigame.show_swipe_hint()
		_finish_tutorial("minigames")
		tutorial.finish("swipe")


## Se acabó el tiempo del minijuego: se cobra la recompensa enseguida (antes de tocar
## "Volver"), así no se pierde si el jugador cierra la app en la pantalla de resultados.
func _on_minigame_ended(score: int) -> void:
	_minigame_score = score
	_minigame_completed = true
	var reward := roundf(score * get_sardine_gold() * minigame_gold_per_point)
	gold += reward
	Analytics.add_stat("minigames-played")
	Analytics.track_event("minigame_ended", {
		"score": score,
		"reward": reward,
		"stage": stage,
		"completed": true,
	})
	if reward > 0.0:
		AudioManager.play_sfx("gold", 0.0)
	_save_game()
	minigame.show_results("+%s oro" % format_number(reward))


## El jugador tocó "Volver": se cierra el minijuego y sigue el combate donde estaba.
func _on_minigame_closed() -> void:
	if minigame != null and not _minigame_completed:
		Analytics.track_event("minigame_ended", {
			"score": _minigame_score,
			"reward": 0.0,
			"stage": stage,
			"completed": false,
		})
	minigame.queue_free()
	minigame = null
	hud.visible = true
	enemy_spawn.visible = true
	_set_zoom(_get_fight_zoom())
	_play_fight_music()
	_update_hud()


# ---------------------------------------------------------------- premios diarios

## Se llama todos los frames: abre el cartel del premio diario cuando toca (al entrar o al
## pasar la medianoche con el juego abierto) y mantiene al día los botones de lo que esté
## abierto (por ejemplo, cuando termina de cargar un video en el celular).
func _update_daily() -> void:
	if login_menu == null and daily.can_claim_login() and not is_combat_paused() \
			and not enemies.is_empty():
		_open_login_menu()
	elif login_menu != null and _login_ad_ready != AdManager.is_ready():
		_refresh_login_menu()
	if daily_wheel != null:
		daily_wheel.refresh(daily.can_spin_free(), daily.can_spin_with_ad(), AdManager.is_ready())


## Oro de un premio medido en sardinas de la fase actual (crece con la fase y con el ring).
func get_sardines_gold(sardines: float) -> float:
	return roundf(sardines * get_sardine_gold())


## Se puede abrir la ruleta si está desbloqueada la pestaña, queda alguna tirada hoy y hay una
## pelea en curso (como los videos: en la espera entre grupos guardar permitiría repetir oro).
func can_open_wheel() -> bool:
	return is_minigames_unlocked() and not is_combat_paused() and not enemies.is_empty() \
		and (daily.can_spin_free() or daily.can_spin_with_ad())


## Fila de la ruleta en la pestaña Minijuegos (se llama todos los frames, por la cuenta regresiva).
func _update_wheel_row() -> void:
	if daily.can_spin_free():
		hud.set_wheel("¡Tirada gratis lista!", "Girar", can_open_wheel())
	elif daily.can_spin_with_ad():
		hud.set_wheel("Otra tirada con video (opcional)", "Girar", can_open_wheel())
	else:
		var seconds := ceili(DailyRewards.seconds_to_tomorrow())
		hud.set_wheel("Nueva tirada en %d:%02d:%02d" % [floori(seconds / 3600.0),
			floori(seconds / 60.0) % 60, seconds % 60], "Mañana", false)


func _on_wheel_pressed() -> void:
	if not can_open_wheel():
		return
	AudioManager.play_sfx("appear")
	daily_wheel = DailyWheel.new()
	add_child(daily_wheel)
	daily_wheel.spin_requested.connect(_on_wheel_spin_requested)
	daily_wheel.closed.connect(_on_wheel_closed)
	daily_wheel.set_prizes(_get_wheel_texts())
	daily_wheel.refresh(daily.can_spin_free(), daily.can_spin_with_ad(), AdManager.is_ready())


## Texto de cada porción de la ruleta: el oro ya multiplicado por la fase actual.
func _get_wheel_texts() -> Array:
	var texts := []
	for prize in DailyRewards.WHEEL_PRIZES:
		if prize.type == "gold":
			texts.append("+" + format_number(get_sardines_gold(prize.amount)))
		else:
			texts.append("+%d" % int(prize.amount))
	return texts


## Tocaron girar. La tirada extra pide antes un video (opcional) y solo gira si se vio entero.
## El premio se elige y se cobra ANTES de la animación (y se guarda), así no se pierde ni se
## puede repetir si se cierra la app mientras la rueda gira.
func _on_wheel_spin_requested(with_ad: bool) -> void:
	if daily_wheel == null or daily_wheel.is_spinning():
		return
	if with_ad:
		if not daily.can_spin_with_ad() or not AdManager.is_ready():
			return
		var rewarded: bool = await AdManager.show_rewarded("wheel")
		Analytics.track_event("ad_result", {
			"placement": "wheel",
			"result": "completed" if rewarded else "closed",
		})
		if not rewarded or daily_wheel == null or not daily.can_spin_with_ad():
			return
	elif not daily.can_spin_free():
		return

	var index := DailyRewards.roll_prize()
	daily.use_spin(with_ad)
	var prize: Dictionary = DailyRewards.WHEEL_PRIZES[index]
	var amount := int(prize.amount)
	var result_text := ""
	var result_color := Color("c9781a")
	match prize.type:
		"gold":
			var reward := get_sardines_gold(amount)
			gold += reward
			result_text = "¡+%s oro!" % format_number(reward)
		"energy":
			energy.add(amount)
			Analytics.track_event("energy_gained", {
				"amount": amount,
				"current": energy.current,
				"source": "wheel",
			})
			result_text = "¡+%d de energía!" % amount
			result_color = Color("1e1a17")
		"gems":
			prestige.gems += amount
			result_text = "¡+%d gema%s!" % [amount, "" if amount == 1 else "s"]
			result_color = Color("1f8f8d")
	Analytics.track_event("daily_wheel_spun", {
		"with_ad": with_ad,
		"prize_type": str(prize.type),
		"amount": amount,
	})
	_save_game()

	await daily_wheel.spin_to(index)
	if daily_wheel == null:
		return
	AudioManager.play_sfx("gold" if prize.type == "gold" else "reward", 0.0)
	daily_wheel.show_result(result_text, result_color)
	_update_hud()


func _on_wheel_closed() -> void:
	if daily_wheel == null or daily_wheel.is_spinning():
		return
	daily_wheel.queue_free()
	daily_wheel = null
	_update_hud()


## Oro del día "day" de la racha (en sardinas de la fase actual).
func get_login_gold(day: int) -> float:
	return get_sardines_gold(DailyRewards.get_login_sardines(day))


func _open_login_menu() -> void:
	AudioManager.play_sfx("appear")
	login_menu = DailyLoginMenu.new()
	add_child(login_menu)
	login_menu.claim_requested.connect(_on_login_claim_requested)
	_refresh_login_menu()


func _refresh_login_menu() -> void:
	if login_menu == null:
		return
	_login_ad_ready = AdManager.is_ready()
	var amounts := []
	for day in range(1, DailyRewards.LOGIN_DAYS + 1):
		amounts.append(format_number(get_login_gold(day)))
	login_menu.refresh(daily.streak, daily.get_login_day(), daily.is_streak_broken(),
		daily.get_login_day(true), amounts, _login_ad_ready)


## Cobra el premio de hoy. Con "recover" (racha cortada) primero se mira el video opcional:
## si se cierra antes de terminar, no pasa nada y se puede elegir de nuevo.
func _on_login_claim_requested(recover: bool) -> void:
	if login_menu == null or not daily.can_claim_login():
		return
	if recover and not daily.is_streak_broken():
		return
	login_menu.set_busy(true)
	if recover:
		var rewarded: bool = await AdManager.show_rewarded("streak")
		Analytics.track_event("ad_result", {
			"placement": "streak",
			"result": "completed" if rewarded else "closed",
		})
		if login_menu == null:
			return
		if not rewarded:
			login_menu.set_busy(false)
			_refresh_login_menu()
			return

	var day := daily.claim_login(recover)
	var reward := get_login_gold(day)
	gold += reward
	Analytics.track_event("daily_login_claimed", {
		"day": day,
		"recovered": recover,
		"reward": reward,
	})
	_save_game()
	AudioManager.play_sfx("reward", 0.0)
	login_menu.queue_free()
	login_menu = null
	_show_popup("¡Día %d! +%s oro" % [day, format_number(reward)], Color(1.0, 0.85, 0.2),
		_screen_center(), 44, 1.6)
	_update_hud()


# ---------------------------------------------------------------- prestigio

func is_prestige_menu_open() -> bool:
	return prestige_menu != null


## True si el combate está en pausa (minijuego, menú de prestigio, pausa o video abiertos).
func is_combat_paused() -> bool:
	return is_minigame_active() or is_prestige_menu_open() or is_pause_menu_open() \
		or daily_wheel != null or login_menu != null or AdManager.is_showing()


## Se puede hacer prestigio si se llegó a la fase mínima y hay una pelea en curso (no en la
## pausa entre grupos ni mientras el jefe se va por tiempo: ahí hay un "await" pendiente
## que haría aparecer otro grupo encima del nuevo).
func can_prestige() -> bool:
	return prestige.can_prestige(stage) and not enemies.is_empty()


## La pestaña Prestigio se desbloquea al llegar a la fase mínima y queda desbloqueada después
## del primer prestigio (al volver a la fase 1 hay que poder gastar las gemas).
func is_prestige_unlocked() -> bool:
	return stage >= prestige.min_stage or prestige.count > 0


func _on_prestige_button_pressed() -> void:
	if is_combat_paused() or not is_prestige_unlocked():
		return
	_finish_tutorial("prestige")
	prestige_menu = PrestigeMenu.new()
	add_child(prestige_menu)
	prestige_menu.upgrade_requested.connect(_on_prestige_upgrade_requested)
	prestige_menu.prestige_requested.connect(_on_prestige_requested)
	prestige_menu.closed.connect(_on_prestige_menu_closed)
	_refresh_prestige_menu()
	AudioManager.play_sfx("appear")


func _refresh_prestige_menu() -> void:
	if is_prestige_menu_open():
		prestige_menu.refresh(prestige, prestige.get_gems_for_stage(stage), can_prestige())


func _on_prestige_upgrade_requested(id: String) -> void:
	if not prestige.buy(id):
		return
	if id == "energy":
		energy.set_max_energy(max_energy + prestige.get_extra_energy())
	AudioManager.play_sfx("upgrade", 0.0)
	_save_game()
	_refresh_prestige_menu()
	_update_hud()


func _minutes_range(minutes: float) -> String:
	if minutes < 1.0:
		return "<1m"
	elif minutes < 5.0:
		return "1-5m"
	elif minutes < 15.0:
		return "5-15m"
	elif minutes < 30.0:
		return "15-30m"
	return "30m+"


## Vuelve a la fase 1: se cobran las gemas y se pierden el oro, la fase y los edificios.
## Se mantienen las gemas, las mejoras de prestigio y la energía.
func _on_prestige_requested() -> void:
	if not can_prestige():
		return
	var minutes_now := _get_total_minutes()
	var elapsed_since_last := maxf(minutes_now - _last_prestige_minutes, 0.0)
	_last_prestige_minutes = minutes_now
	var prestige_stage := stage
	var reward := prestige.do_prestige(stage)
	Analytics.add_stat("prestiges")
	Analytics.set_player_prop("prestige_count", prestige.count)
	Analytics.track_event("prestige_done", {
		"stage": prestige_stage,
		"gems_earned": reward,
		"prestige_number": prestige.count,
		"minutes_since_last": snappedf(elapsed_since_last, 0.1),
		"minutes_range": _minutes_range(elapsed_since_last),
	})
	stage = 1
	fight = 1
	gold = 0.0
	_pending_gold = 0.0
	hud.clear_coins()
	damage_level = 0
	ring_level = 0
	# Los enemigos que quedaban se van achicándose (como cuando se acaba el tiempo del jefe).
	for old_enemy in enemies:
		var tween := old_enemy.create_tween()
		tween.tween_property(old_enemy, "scale", old_enemy.scale * 0.01, 0.3)
		tween.tween_callback(old_enemy.queue_free)
	enemies.clear()
	_spawn_wave()  # también guarda la partida

	_on_prestige_menu_closed()
	AudioManager.play_sfx("reward", 0.0)
	_vibrate(kill_vibration_ms)
	# Destello, cartel con las gemas ganadas y gemas que vuelan al contador (ver hud.gd).
	hud.play_prestige(reward)
	_shake_camera(boss_shake_strength * 1.5, 0.5)


func _on_prestige_menu_closed() -> void:
	if not is_prestige_menu_open():
		return
	prestige_menu.queue_free()
	prestige_menu = null
	_update_hud()


# ---------------------------------------------------------------- pausa

func is_pause_menu_open() -> bool:
	return pause_menu != null


## Abre la pausa. No se puede en la espera entre un grupo y el siguiente (los 0,8 s sin
## enemigos): el oro del grupo ya se cobró pero la pelea todavía no avanzó, así que salir
## al menú ahí guardaría la misma pelea con el oro cobrado (se podría repetir para farmear).
func _on_pause_pressed() -> void:
	if is_combat_paused() or enemies.is_empty():
		return
	pause_menu = PauseMenu.new()
	add_child(pause_menu)
	pause_menu.resume_requested.connect(_on_pause_resume_requested)
	pause_menu.main_menu_requested.connect(_on_pause_main_menu_requested)


func _on_pause_resume_requested() -> void:
	if not is_pause_menu_open():
		return
	pause_menu.queue_free()
	pause_menu = null


## Guarda y vuelve al menú de inicio. Se retoma desde el principio de la pelea actual
## (igual que al cerrar la app: la vida a medias del enemigo no se guarda).
func _on_pause_main_menu_requested() -> void:
	_flush_session_analytics()
	_save_game()
	get_tree().change_scene_to_file(MAIN_MENU_SCENE)


# ---------------------------------------------------------------- videos con recompensa

## Segundos que faltan para poder volver a ver el video "placement" (0 = ya se puede).
func get_ad_seconds_left(placement: String) -> float:
	var now := Time.get_unix_time_from_system()
	var cooldown := ad_cooldown_minutes * 60.0
	# Si el reloj del celular fue para atrás, la espera podría quedar enorme: se recorta.
	if ad_ready_at[placement] - now > cooldown:
		ad_ready_at[placement] = now + cooldown
	return maxf(ad_ready_at[placement] - now, 0.0)


## Se puede ver un video si terminó su cooldown y hay una pelea en curso (no en la espera
## entre grupos: el oro del grupo ya se cobró y guardar ahí permitiría repetirlo).
func can_watch_ad(placement: String) -> bool:
	if is_combat_paused() or enemies.is_empty() or get_ad_seconds_left(placement) > 0.0:
		return false
	if not AdManager.is_ready():
		return false  # en el celular, todavía no hay un video cargado (o no hay internet)
	# El de energía solo sirve si no está llena (si no, el video no daría nada).
	return placement != "energy" or not energy.is_full()


## Oro que da el video por oro en la fase actual (crece con la fase y con el ring).
func get_ad_gold_reward() -> float:
	return roundf(get_sardine_gold() * ad_gold_sardines)


## El HUD avisa qué video se quiere ver ("gold" u "energy").
func _on_ad_requested(placement: String) -> void:
	if placement == "gold":
		_on_gold_ad_pressed()
	elif placement == "energy":
		_on_energy_ad_pressed()


func _on_gold_ad_pressed() -> void:
	if not can_watch_ad("gold"):
		return
	_finish_tutorial("video")
	var rewarded: bool = await _watch_ad("gold")
	if not rewarded:
		return
	var reward := get_ad_gold_reward()
	gold += reward
	AudioManager.play_sfx("gold", 0.0)
	_show_popup("+%s oro" % format_number(reward), Color(1.0, 0.85, 0.2), _screen_center(), 44, 1.4)
	_save_game()
	_update_hud()


func _on_energy_ad_pressed() -> void:
	if not can_watch_ad("energy"):
		return
	var rewarded: bool = await _watch_ad("energy")
	if not rewarded:
		return
	energy.refill()
	Analytics.track_event("energy_gained", {
		"amount": energy.max_energy,
		"current": energy.current,
		"source": "ad",
	})
	AudioManager.play_sfx("reward", 0.0)
	_show_popup("¡Energía llena!", Color(0.55, 0.85, 1.0), _screen_center(), 44, 1.4)
	_save_game()
	_update_hud()


## Muestra el video y, si se vio completo, arranca su cooldown. Devuelve true si hay premio.
## Si se cierra antes de terminar no hay premio, pero tampoco cooldown: se puede reintentar.
func _watch_ad(placement: String) -> bool:
	var rewarded: bool = await AdManager.show_rewarded(placement)
	if rewarded:
		ad_ready_at[placement] = Time.get_unix_time_from_system() + ad_cooldown_minutes * 60.0
		Analytics.track_event("ad_result", {"placement": placement, "result": "completed"})
	else:
		Analytics.track_event("ad_result", {"placement": placement, "result": "closed"})
	return rewarded


# ---------------------------------------------------------------- analíticas y guardado

## Minutos jugados en total, contando la sesión actual (_total_minutes_played solo se
## actualiza al cerrar la sesión).
func _get_total_minutes() -> float:
	var session_minutes := 0.0
	if _session_start_msec > 0:
		session_minutes = maxf(float(Time.get_ticks_msec() - _session_start_msec) / 60000.0, 0.0)
	return _total_minutes_played + session_minutes


## Envía los contadores acumulados de la sesión una sola vez al cerrar, pausar o salir al menú.
func _flush_session_analytics() -> void:
	var taps_sent := _session_taps
	if _session_taps > 0:
		Analytics.add_stat("taps-total", float(_session_taps))
		_session_taps = 0
	var elapsed_minutes := 0.0
	if _session_start_msec > 0:
		elapsed_minutes = maxf(float(Time.get_ticks_msec() - _session_start_msec) / 60000.0, 0.0)
		_total_minutes_played += elapsed_minutes
		_session_start_msec = Time.get_ticks_msec()
		Analytics.set_player_prop("minutes_played", roundi(_total_minutes_played))
	Analytics.track_event("session_end", {
		"taps": taps_sent,
		"minutes": snappedf(elapsed_minutes, 0.1),
		"total_minutes": roundi(_total_minutes_played),
		"stage": stage,
	})


func _save_game() -> void:
	var data := {
		"stage": stage,
		"best_stage": best_stage,
		"fight": fight,
		"gold": gold,
		"damage_level": damage_level,
		"ring_level": ring_level,
		"ad_ready_at": ad_ready_at,
		"minutes_played": _total_minutes_played,
		"last_prestige_minutes": _last_prestige_minutes,
	}
	data.merge(energy.to_dict())  # "energy" y "energy_charge_start"
	data.merge(prestige.to_dict())  # "gems", "prestige_levels" y "prestige_count"
	data.merge(tutorial.to_dict())  # "tutorial_seen"
	data.merge(daily.to_dict())  # ruleta diaria y racha de login
	SaveGame.save(data)


## Carga la partida guardada. Lo que falte en el archivo queda con el valor de partida nueva.
## (JSON guarda todos los números como decimales: por eso los int() al leer.)
func _load_game() -> void:
	var data := SaveGame.load_data()
	if data.is_empty():
		return
	stage = maxi(int(data.get("stage", 1)), 1)
	fight = clampi(int(data.get("fight", 1)), 1, sardines_per_stage + 1)
	# Partidas de antes de guardar la fase más alta: se toma la fase actual.
	best_stage = maxi(int(data.get("best_stage", stage)), stage)
	gold = maxf(float(data.get("gold", 0.0)), 0.0)
	damage_level = maxi(int(data.get("damage_level", 0)), 0)
	ring_level = maxi(int(data.get("ring_level", 0)), 0)
	_total_minutes_played = maxf(float(data.get("minutes_played", 0.0)), 0.0)
	_last_prestige_minutes = maxf(float(data.get("last_prestige_minutes", 0.0)), 0.0)
	var saved_ads: Dictionary = data.get("ad_ready_at", {})
	for placement in ad_ready_at:
		ad_ready_at[placement] = float(saved_ads.get(placement, 0.0))
	prestige.load_dict(data)
	tutorial.load_dict(data)  # partida de antes del tutorial: se dan todos por vistos
	daily.load_dict(data)
	# El máximo de energía va antes de cargarla: si no, se recortaría a 5.
	energy.set_max_energy(max_energy + prestige.get_extra_energy())
	energy.load_dict(data)  # también suma lo que se recargó con el juego cerrado


# ---------------------------------------------------------------- interfaz

func _update_hud() -> void:
	hud.set_gold(format_number(gold - _pending_gold))
	hud.set_gems(str(prestige.gems))  # la píldora ya tiene el ícono de la gema
	hud.set_stage(stage, fight, sardines_per_stage)
	var enemy_name := "Jefe: %s" % BOSS_NAMES[_boss_index()] if is_boss_fight() \
		else "Sardinas x%d" % wave_size
	hud.set_enemy(enemy_name, enemy_health, enemy_max_health,
		"%s / %s" % [format_number(ceilf(enemy_health)), format_number(enemy_max_health)])

	var cost := get_upgrade_cost()
	hud.set_building("coop", "Gallinero  nv %d" % damage_level,
		"Daño %s > %s" % [format_number(get_damage()), format_number(get_damage(damage_level + 1))],
		"%s oro" % format_number(cost), gold >= cost)

	var ring_cost := get_ring_cost()
	hud.set_building("ring", "Ring  nv %d" % ring_level,
		"Oro +%d%% > +%d%%" % [roundi((get_ring_multiplier() - 1.0) * 100.0),
			roundi((get_ring_multiplier(ring_level + 1) - 1.0) * 100.0)],
		"%s oro" % format_number(ring_cost), gold >= ring_cost)

	# Punto rojo en las pestañas cerradas cuando hay algo para comprar ahí.
	hud.set_tab_alert("upgrades", gold >= cost or gold >= ring_cost)
	var can_buy_prestige_upgrade := false
	for id in Prestige.UPGRADES:
		can_buy_prestige_upgrade = can_buy_prestige_upgrade or prestige.can_buy(id)
	hud.set_tab_alert("prestige", can_buy_prestige_upgrade)
	# Punto rojo en Minijuegos cuando hay tirada gratis de la ruleta.
	hud.set_tab_alert("minigames", is_minigames_unlocked() and daily.can_spin_free())

	# Pestañas con desbloqueo progresivo: bloqueadas dicen cuándo se abren.
	if is_minigames_unlocked():
		# Recién desbloqueada (tutorial, paso 5): dice "¡Nuevo!" hasta que se abre.
		var is_new := Tutorial.is_enabled() and not tutorial.is_seen("minigames")
		hud.set_tab_state("minigames", "Minijuegos\n¡Nuevo!" if is_new else "Minijuegos", false)
	else:
		hud.set_tab_state("minigames", "Minijuegos\nTras el jefe", true,
			"Vencé al primer jefe para desbloquear los minijuegos. Dan oro a cambio de energía.")
	# Prestigio: si ya se puede hacer, cuántas gemas se ganarían (las que se tienen están arriba).
	if is_prestige_unlocked():
		var prestige_text := "Prestigio"
		var gems_on_prestige := prestige.get_gems_for_stage(stage)
		if gems_on_prestige > 0:
			prestige_text += "\n+%d gema%s" % [gems_on_prestige, "" if gems_on_prestige == 1 else "s"]
		hud.set_tab_state("prestige", prestige_text, false)
	else:
		hud.set_tab_state("prestige", "Prestigio\nFase %d" % prestige.min_stage, true,
			"Llegá a la fase %d para desbloquear el prestigio: volvés a la fase 1 a cambio de gemas para mejoras permanentes." % prestige.min_stage)
	_update_timer_label()
	_update_energy_ui()
	_update_tutorial()


# ---------------------------------------------------------------- tutorial

## Muestra el próximo consejo que corresponda, si no hay otro en pantalla. Se llama cada vez
## que cambia algo en el HUD (golpes, oro, peleas nuevas).
func _update_tutorial() -> void:
	if enemies.is_empty() or is_combat_paused():
		return  # entre grupos o con un menú abierto no aparecen consejos nuevos
	if tutorial.can_show("tap") and not is_boss_fight():
		_tutorial_taps = 0
		var point := camera.unproject_position(enemy_spawn.global_position + Vector3.UP * 0.5)
		_show_tutorial("tap", "Tocá la pantalla para pegarle a las sardinas.", "point", 0.0, point)
	elif tutorial.can_show("first_upgrade") and tutorial.is_seen("tap") \
			and gold >= get_upgrade_cost():
		_show_tutorial("first_upgrade",
			"¡Ya te alcanza el oro! Mejorá el Gallinero para pegar más fuerte.", "buy_coop")
	elif tutorial.can_show("first_boss") and is_boss_fight():
		_show_tutorial("first_boss",
			"¡Un jefe! Ganale antes de que se acabe el tiempo.", "boss_timer", TUTORIAL_INFO_SECONDS)
	elif tutorial.can_show("minigames") and is_minigames_unlocked():
		_show_tutorial("minigames",
			"¡Desbloqueaste los minijuegos! Dan oro a cambio de energía, que se recarga sola.",
			"tab_minigames")
	elif tutorial.can_show("video") and tutorial.is_seen("minigames") and can_watch_ad("gold"):
		# Monetización ética: se avisa una sola vez y se aclara que es opcional.
		_show_tutorial("video", "Opcional: mirá un video para ganar oro extra.", "ad_gold",
			TUTORIAL_INFO_SECONDS)
	elif tutorial.can_show("prestige") and is_prestige_unlocked():
		_show_tutorial("prestige",
			"¡Prestigio desbloqueado! Volvé a la fase 1 a cambio de gemas para mejoras permanentes.",
			"tab_prestige", TUTORIAL_INFO_SECONDS + 2.0)


## El HUD avisa que se abrió una pestaña (tutorial: el paso de minijuegos se cumple al abrirla).
func _on_tab_opened(tab: String) -> void:
	if tab == "minigames":
		_finish_tutorial("minigames")


## Muestra un consejo. Si "seconds" es mayor que 0, se va solo después de ese tiempo
## (para los que no esperan una acción del jugador).
func _show_tutorial(step: String, text: String, target: String, seconds := 0.0,
		point := Vector2.ZERO) -> void:
	tutorial.start(step)
	hud.show_tip(text, target, point)
	if seconds > 0.0:
		await get_tree().create_timer(seconds).timeout
		if tutorial.current == step:
			_finish_tutorial(step)


## Da un paso por visto y saca el consejo si era el que estaba en pantalla.
func _finish_tutorial(step: String) -> void:
	var was_showing := tutorial.current == step
	tutorial.finish(step)
	if was_showing:
		hud.hide_tip()
		_save_game()  # así un consejo visto no vuelve a aparecer si se cierra la app
		_update_tutorial()  # puede tocarle al siguiente


## Texto de la energía (con la cuenta regresiva hasta el próximo punto) y estado del botón
## del minijuego. Se llama todos los frames desde _process.
func _update_energy_ui() -> void:
	# La píldora ya tiene el ícono del rayo: solo va el número.
	var text := "%d/%d" % [energy.current, energy.max_energy]
	if energy.is_full():
		text += " (llena)"
	else:
		var seconds := ceili(energy.seconds_to_next())
		text += " · +1 en %d:%02d" % [floori(seconds / 60.0), seconds % 60]
	hud.set_energy(text)
	hud.set_minigame("Cuesta %d de energía, da oro" % minigame_energy_cost, can_start_minigame())
	_update_ad_button("gold", "+%s" % format_number(get_ad_gold_reward()))
	_update_ad_button("energy", "Energía")
	_update_wheel_row()


## Texto y estado de un botón de video (redondo, en el HUD): el premio, o la cuenta regresiva
## si está en cooldown. Arriba tiene el triángulo de "play", para que se sepa que es un video.
func _update_ad_button(placement: String, ready_text: String) -> void:
	var seconds := ceili(get_ad_seconds_left(placement))
	var text := ready_text
	if seconds > 0:
		text = "%d:%02d" % [floori(seconds / 60.0), seconds % 60]
	elif not AdManager.is_ready():
		text = "Cargando"
	hud.set_ad(placement, text, can_watch_ad(placement))


## El temporizador solo se ve en la pelea del jefe; se pone rojo cuando queda poco.
func _update_timer_label() -> void:
	hud.set_boss_timer(is_boss_fight(), boss_time_left, boss_time_left <= boss_time_warning)


## True si la posición de pantalla cae sobre un botón (para no golpear al tocarlo).
func _is_over_ui(screen_position: Vector2) -> bool:
	return hud.is_over_ui(screen_position)


## Número de daño que sale de arriba del enemigo, con un poco de desvío al azar
## para que no se apilen todos en el mismo lugar cuando se toca rápido.
## Los golpes críticos salen más grandes, amarillos y con "!".
func _show_damage_number(damage: float, target: Node3D, is_crit: bool = false) -> void:
	var above_enemy := target.global_position + Vector3.UP * 1.2 * current_zoom
	if camera.is_position_behind(above_enemy):
		return
	var screen_position := camera.unproject_position(above_enemy)
	screen_position += Vector2(randf_range(-60.0, 60.0), randf_range(-20.0, 20.0))
	if is_crit:
		_show_popup("%s!" % format_number(damage), Color(1.0, 0.85, 0.2), screen_position, 46, 0.8)
	else:
		_show_popup(format_number(damage), Color(1, 1, 1), screen_position, 32, 0.6)


## Vibración corta (solo hace algo en el celular; en la PC se ignora).
## No vibra si el jugador la apagó en Opciones.
func _vibrate(milliseconds: int) -> void:
	if milliseconds > 0 and Settings.is_vibration_enabled():
		Input.vibrate_handheld(milliseconds)


func _screen_center() -> Vector2:
	var screen := get_viewport().get_visible_rect().size
	return Vector2(screen.x * 0.5, screen.y * 0.4)


## Texto flotante que sube y se desvanece (por ejemplo "+5 oro" o el daño de un golpe).
## "center" es el punto de pantalla donde aparece el centro del texto.
func _show_popup(text: String, color: Color, center: Vector2, font_size: int = 40,
		duration: float = 0.9) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	label.add_theme_constant_override("outline_size", 8)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(label)

	label.size = Vector2(400, font_size * 1.5)
	label.position = center - label.size * 0.5

	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y - 120, duration) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, duration * 0.6).set_delay(duration * 0.4)
	tween.chain().tween_callback(label.queue_free)


## Abrevia números grandes: 950 -> "950", 1500 -> "1.5K", 2300000 -> "2.3M".
## Después de K, M, B y T siguen las letras dobles, como en los incrementales:
## aa (10^15), ab (10^18)... az, ba, bb... Cada sufijo nuevo es × 1000.
## El float de Godot llega hasta 1,797 × 10^308, que con esta notación es "179.8dt"
## (más que eso es infinito y se muestra "∞").
## Debajo de 10 muestra un decimal (el daño empieza en 1 y sube de a 12 %).
static func format_number(value: float) -> String:
	if is_inf(value) or is_nan(value):
		return "∞"
	if value < 10.0:
		var text := "%.1f" % value
		return text.trim_suffix(".0")
	if value < 1000.0:
		return str(int(value))
	# "tier" = cuántas veces entra 1000 en el número (1 = miles, 2 = millones...).
	var tier := floori(log(value) / log(1000.0))
	var mantissa := value / pow(1000.0, tier)
	# Por el redondeo a un decimal, 999.960 daría "1000.0K": en ese caso se pasa al sufijo
	# siguiente ("1.0M"). También corrige los casos en que log() da un pelito de menos.
	if mantissa >= 999.95:
		tier += 1
		mantissa /= 1000.0
	return "%.1f%s" % [mantissa, _number_suffix(tier)]


## Sufijo de cada "tier": 1 = K, 2 = M, 3 = B, 4 = T, 5 = aa, 6 = ab... 30 = az, 31 = ba...
static func _number_suffix(tier: int) -> String:
	const SHORT_SUFFIXES := ["", "K", "M", "B", "T"]
	if tier < SHORT_SUFFIXES.size():
		return SHORT_SUFFIXES[tier]
	var index := tier - SHORT_SUFFIXES.size()  # 0 = aa, 1 = ab...
	var first := String.chr("a".unicode_at(0) + floori(index / 26.0))
	var second := String.chr("a".unicode_at(0) + index % 26)
	return first + second
