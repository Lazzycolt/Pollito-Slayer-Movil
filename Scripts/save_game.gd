class_name SaveGame
extends RefCounted
## Guardado local de la partida en un archivo JSON dentro de user://.
##
## user:// es una carpeta privada del juego que Godot elige según la plataforma:
## - Windows: %APPDATA%\Godot\app_userdata\Pollito Slayer Movil\save.json
## - Android: la carpeta interna de la app (se borra al desinstalar el juego).
##
## Este script no sabe QUÉ se guarda: recibe y devuelve un Dictionary. Qué datos van
## (fase, oro, niveles...) lo decide principal.gd. Así, si mañana se suman la energía
## o las gemas, este archivo no se toca.

const PATH := "user://save.json"
## Si algún día cambia el formato del guardado, se sube este número para poder
## reconocer (y convertir) los guardados viejos.
const VERSION := 1


## Escribe los datos al disco. Devuelve true si salió bien.
static func save(data: Dictionary) -> bool:
	var to_write := data.duplicate()
	to_write["version"] = VERSION
	# Hora del guardado en segundos (Unix). Sirve para el progreso offline más adelante.
	to_write["saved_at"] = Time.get_unix_time_from_system()

	# Se escribe primero en un archivo temporal y después se renombra: si el celular se
	# apaga justo a mitad de la escritura, el guardado anterior queda sano.
	var temp_path := PATH + ".tmp"
	var file := FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		push_warning("No se pudo guardar la partida: %s" % error_string(FileAccess.get_open_error()))
		return false
	file.store_string(JSON.stringify(to_write, "\t"))
	file.close()

	var err := DirAccess.rename_absolute(temp_path, PATH)
	if err != OK:
		# Algunos sistemas no dejan renombrar encima de un archivo que ya existe.
		DirAccess.remove_absolute(PATH)
		err = DirAccess.rename_absolute(temp_path, PATH)
	if err != OK:
		push_warning("No se pudo guardar la partida: %s" % error_string(err))
		return false
	return true


## Lee el guardado. Si no hay guardado (o está roto) devuelve un Dictionary vacío,
## y quien lo llame usa los valores de una partida nueva.
static func load_data() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		return parsed
	push_warning("El guardado está dañado, se empieza una partida nueva.")
	return {}


## Borra el guardado (para empezar de cero al probar).
static func delete() -> void:
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(PATH)
