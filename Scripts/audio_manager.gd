extends Node
## AudioManager: reproduce los efectos de sonido y la música de todo el juego.
##
## Está registrado como Autoload (Proyecto > Configuración del proyecto > Globales), así que
## existe siempre y se usa desde cualquier script sin buscar nodos:
##     AudioManager.play_sfx("hit")
##     AudioManager.play_music("boss")
##
## Los archivos están en res://Audio/SFX/ (efectos, en .wav) y res://Audio/Music/ (música, en .ogg).
## Los hizo Ignacio Gomez (27/11), salvo tick.wav, que sigue siendo el provisorio.
## Para cambiar un sonido alcanza con reemplazar el archivo por otro con el mismo nombre.
## Si falta un archivo, se avisa una vez en la consola y el juego sigue sin ese sonido.
##
## Un efecto puede tener variantes (por ejemplo, tres golpes distintos): cada vez se elige una
## al azar. Los efectos largos (más de LONG_SFX_SECONDS) suenan en un reproductor propio, para
## que los golpes rápidos no los corten, y se pueden frenar o pausar (stop_sfx, set_sfx_paused).
##
## Usa dos buses de audio, "Music" y "SFX" (definidos en default_bus_layout.tres), para poder
## bajar o silenciar la música y los efectos por separado desde un menú de opciones.

const MUSIC_BUS := &"Music"
const SFX_BUS := &"SFX"
const SFX_FOLDER := "res://Audio/SFX/"
const MUSIC_FOLDER := "res://Audio/Music/"

## Nombre del efecto -> archivo dentro de SFX_FOLDER (o lista de variantes, se elige una al azar).
const SFX_FILES := {
	"hit": ["hit.wav", "hit_2.wav", "hit_3.wav"],  # golpe del pollito y swipe correcto
	"crit_hit": "crit_hit.wav",          # golpe crítico
	"launch": "launch.wav",              # un enemigo sale volando
	"gold": "gold.wav",                  # cobrar oro (grupo, minijuego, video)
	"upgrade": "upgrade.wav",            # comprar una mejora
	"reward": "reward.wav",              # combo completo, prestigio, energía llena
	"appear": "appear.wav",              # aparece un grupo, se abre un menú
	"boss_appear": "boss_appear.wav",    # entra un jefe
	"boss_alert": "boss_alert.wav",      # al jefe le quedan los últimos segundos
	"timeout": "timeout.wav",            # se escapa el jefe
	"stage_up": "stage_up.wav",          # se pasa a la fase siguiente
	"minigame_end": "minigame_end.wav",  # se acaba el tiempo del minijuego
	"swipe_error": "swipe_error.wav",    # swipe equivocado
	"button": "button.wav",              # botones y pestañas
	"no_gold": "no_gold.wav",            # tocar un botón apagado (sin oro, sin energía...)
	"tick": "tick.wav",                  # cuenta 3-2-1, monedas que llegan, barras de volumen
}
## Nombre del tema -> archivo dentro de MUSIC_FOLDER.
const MUSIC_FILES := {
	"battle": "battle.ogg",
	"boss": "boss.ogg",
	"minigame": "minigame.ogg",
}
## Los efectos que duran más que esto (en segundos) tienen su propio reproductor.
const LONG_SFX_SECONDS := 1.0

## Cuántos efectos pueden sonar a la vez. Con taps muy rápidos, el más viejo se corta.
const SFX_VOICES := 12
## Si el mismo efecto se pide dos veces en menos de estos milisegundos, el segundo se ignora
## (por ejemplo, cuando salen volando varias sardinas en el mismo golpe).
const SFX_MIN_INTERVAL_MS := 40

## Volumen de cada bus (de 0 a 1) si el jugador nunca lo cambió. La música arranca a la
## mitad (unos -6 dB, como estaba en default_bus_layout.tres) para que no tape los golpes.
const DEFAULT_MUSIC_VOLUME := 0.5
const DEFAULT_SFX_VOLUME := 1.0

## Segundos de fundido al cambiar de tema.
var music_fade_time := 0.8
## Variación de tono al azar de cada efecto (0,08 = +-8 %): así un golpe repetido no cansa.
var default_pitch_variation := 0.08

var current_music := ""

## Nombre del efecto -> lista de variantes (Array de AudioStream).
var _sfx_streams := {}
## Nombre de un efecto largo -> su reproductor propio.
var _long_players := {}
var _music_streams := {}
var _voices: Array[AudioStreamPlayer] = []
var _next_voice := 0
var _last_played_ms := {}
## Dos reproductores de música para poder fundir uno con el otro.
var _music_players: Array[AudioStreamPlayer] = []
var _active_music := 0
var _music_tween: Tween


func _ready() -> void:
	# Sigue sonando aunque en el futuro se pause el juego (por ejemplo, con un menú de pausa).
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_bus(MUSIC_BUS)
	_ensure_bus(SFX_BUS)

	for sfx_name: String in SFX_FILES:
		var files: Array = SFX_FILES[sfx_name] if SFX_FILES[sfx_name] is Array else [SFX_FILES[sfx_name]]
		var variants: Array[AudioStream] = []
		for file: String in files:
			var stream := _load_stream(SFX_FOLDER + file)
			if stream:
				variants.append(stream)
		if variants.is_empty():
			continue
		_sfx_streams[sfx_name] = variants
		if variants[0].get_length() > LONG_SFX_SECONDS:
			var player := AudioStreamPlayer.new()
			player.bus = SFX_BUS
			add_child(player)
			_long_players[sfx_name] = player
	for music_name: String in MUSIC_FILES:
		var stream := _load_stream(MUSIC_FOLDER + MUSIC_FILES[music_name])
		if stream:
			_set_loop(stream)
			_music_streams[music_name] = stream

	for i in SFX_VOICES:
		var voice := AudioStreamPlayer.new()
		voice.bus = SFX_BUS
		add_child(voice)
		_voices.append(voice)
	for i in 2:
		var player := AudioStreamPlayer.new()
		player.bus = MUSIC_BUS
		add_child(player)
		_music_players.append(player)

	# Volumen que eligió el jugador en el menú de opciones (o el de por defecto).
	set_volume(MUSIC_BUS, float(Settings.get_value("music_volume", DEFAULT_MUSIC_VOLUME)))
	set_volume(SFX_BUS, float(Settings.get_value("sfx_volume", DEFAULT_SFX_VOLUME)))


# ---------------------------------------------------------------- efectos

## Reproduce un efecto por su nombre (ver SFX_FILES).
## "pitch_variation" < 0 usa default_pitch_variation; 0 = siempre el mismo tono.
func play_sfx(sfx_name: String, pitch_variation: float = -1.0, volume_db: float = 0.0) -> void:
	var variants: Array = _sfx_streams.get(sfx_name, [])
	if variants.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played_ms.get(sfx_name, -100000)) < SFX_MIN_INTERVAL_MS:
		return
	_last_played_ms[sfx_name] = now

	if pitch_variation < 0.0:
		pitch_variation = default_pitch_variation
	var voice: AudioStreamPlayer = _long_players.get(sfx_name)
	if voice == null:
		voice = _voices[_next_voice]
		_next_voice = (_next_voice + 1) % _voices.size()
	voice.stream = variants.pick_random()
	voice.stream_paused = false
	voice.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	voice.volume_db = volume_db
	voice.play()


## Corta un efecto largo que esté sonando (por ejemplo, la alarma del jefe cuando muere).
func stop_sfx(sfx_name: String) -> void:
	var player: AudioStreamPlayer = _long_players.get(sfx_name)
	if player:
		player.stop()


## Pausa o reanuda un efecto largo donde estaba (por ejemplo, la alarma con el juego en pausa).
func set_sfx_paused(sfx_name: String, paused: bool) -> void:
	var player: AudioStreamPlayer = _long_players.get(sfx_name)
	if player and player.stream_paused != paused:
		player.stream_paused = paused


# ---------------------------------------------------------------- música

## Cambia al tema "music_name" (ver MUSIC_FILES) con un fundido. Si ya está sonando, no hace nada.
func play_music(music_name: String) -> void:
	if music_name == current_music:
		return
	var stream: AudioStream = _music_streams.get(music_name)
	if stream == null:
		return
	current_music = music_name

	var old_player := _music_players[_active_music]
	_active_music = 1 - _active_music
	var new_player := _music_players[_active_music]
	new_player.stream = stream
	new_player.volume_db = -40.0
	new_player.play()

	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween().set_parallel()
	_music_tween.tween_property(new_player, "volume_db", 0.0, music_fade_time)
	if old_player.playing:
		_music_tween.tween_property(old_player, "volume_db", -40.0, music_fade_time)
		_music_tween.chain().tween_callback(old_player.stop)


## Apaga la música con un fundido.
func stop_music() -> void:
	current_music = ""
	var player := _music_players[_active_music]
	if not player.playing:
		return
	if _music_tween:
		_music_tween.kill()
	_music_tween = create_tween()
	_music_tween.tween_property(player, "volume_db", -40.0, music_fade_time)
	_music_tween.tween_callback(player.stop)


# ---------------------------------------------------------------- volumen (para un menú de opciones)

## Volumen de un bus de 0 (silencio) a 1 (normal). Ejemplo: set_volume(AudioManager.MUSIC_BUS, 0.5)
func set_volume(bus_name: StringName, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, linear_to_db(clampf(linear, 0.0, 1.0)))


## Volumen actual de un bus, de 0 a 1 (lo usa el menú de opciones para ubicar las barras).
func get_volume(bus_name: StringName) -> float:
	var index := AudioServer.get_bus_index(bus_name)
	if index < 0:
		return 1.0
	return clampf(db_to_linear(AudioServer.get_bus_volume_db(index)), 0.0, 1.0)


## Guarda el volumen actual de la música y los efectos en user://settings.json,
## para que al abrir el juego la próxima vez siga igual.
func save_volumes() -> void:
	Settings.set_value("music_volume", get_volume(MUSIC_BUS))
	Settings.set_value("sfx_volume", get_volume(SFX_BUS))
	Settings.save()


func set_muted(bus_name: StringName, muted: bool) -> void:
	var index := AudioServer.get_bus_index(bus_name)
	if index >= 0:
		AudioServer.set_bus_mute(index, muted)


func is_muted(bus_name: StringName) -> bool:
	var index := AudioServer.get_bus_index(bus_name)
	return index >= 0 and AudioServer.is_bus_mute(index)


# ---------------------------------------------------------------- celular

## Cuando el jugador sale de la app (botón de inicio, llamada, etc.) la música se pausa,
## y sigue donde estaba al volver.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_RESUMED:
		var paused := what == NOTIFICATION_APPLICATION_PAUSED
		for player in _music_players:
			player.stream_paused = paused


# ---------------------------------------------------------------- auxiliares

func _load_stream(path: String) -> AudioStream:
	if not ResourceLoader.exists(path):
		push_warning("AudioManager: no se encontró %s (se juega sin ese sonido)" % path)
		return null
	return load(path) as AudioStream


## Hace que el tema se repita sin cortes. Cada formato guarda el loop en un lugar distinto.
func _set_loop(stream: AudioStream) -> void:
	if stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = true
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = true
	elif stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_end = int(wav.get_length() * wav.mix_rate)


## Crea el bus si no existe (por si falta default_bus_layout.tres), mandando su salida a Master.
func _ensure_bus(bus_name: StringName) -> void:
	if AudioServer.get_bus_index(bus_name) != -1:
		return
	AudioServer.add_bus()
	var index := AudioServer.bus_count - 1
	AudioServer.set_bus_name(index, bus_name)
	AudioServer.set_bus_send(index, &"Master")
