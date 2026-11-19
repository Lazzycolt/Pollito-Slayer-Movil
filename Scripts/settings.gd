class_name Settings
extends RefCounted
## Opciones del jugador (volumen de la música y de los efectos, y si vibra el celular),
## guardadas en user://settings.json.
##
## Van en un archivo aparte de la partida (save.json) a propósito: así borrar la partida
## o hacer prestigio no cambia el volumen que eligió el jugador.
##
## Se usa así, desde cualquier script (todo es "static", no hace falta crear nada):
##     var volume := float(Settings.get_value("music_volume", 0.5))
##     Settings.set_value("music_volume", 0.8)
##     Settings.save()   # escribe el archivo
##
## El archivo se lee una sola vez (la primera vez que se pide un valor) y queda en memoria.

const PATH := "user://settings.json"
## Clave de la opción de vibración (true = vibra, que es lo que viene por defecto).
const VIBRATION_KEY := "vibration"

## Valores en memoria. Vacío hasta la primera lectura.
static var _data := {}
static var _loaded := false


## Devuelve el valor guardado con esa clave, o "default" si no hay ninguno.
static func get_value(key: String, default: Variant) -> Variant:
	_ensure_loaded()
	return _data.get(key, default)


## Cambia un valor en memoria. Para que quede guardado hay que llamar a save().
static func set_value(key: String, value: Variant) -> void:
	_ensure_loaded()
	_data[key] = value


## True si el jugador quiere que el celular vibre (golpes, enemigos que salen volando,
## swipes). Lo consultan principal.gd y swipe_minigame.gd antes de vibrar.
static func is_vibration_enabled() -> bool:
	return bool(get_value(VIBRATION_KEY, true))


## Activa o desactiva la vibración (en memoria; se escribe al disco con save()).
static func set_vibration_enabled(enabled: bool) -> void:
	set_value(VIBRATION_KEY, enabled)


## Escribe las opciones al disco. Devuelve true si salió bien.
static func save() -> bool:
	_ensure_loaded()
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		push_warning("No se pudieron guardar las opciones: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(_data, "\t"))
	file.close()
	return true


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	if not FileAccess.file_exists(PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		_data = parsed
	else:
		push_warning("El archivo de opciones está dañado, se usan los valores por defecto.")
