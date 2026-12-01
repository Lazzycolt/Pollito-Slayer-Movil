extends Node
## Único lugar del juego que habla con Talo (ver ANALYTICS.md).
## El resto del código llama a Analytics.track_event(...), add_stat(...) y set_player_prop(...).
## Si Talo falla o no hay internet, el juego sigue igual: nada de acá puede trabarlo.

## Se emite cuando Talo ya identificó al jugador (recién ahí se pueden mandar datos).
signal identified

const ID_PATH := "user://talo_player_id.txt"

var is_identified := false


func _ready() -> void:
	_identify()


func _identify() -> void:
	var id := OS.get_unique_id()
	if id.is_empty():
		id = _load_or_create_id()
	await Talo.players.identify("device", id)
	is_identified = Talo.has_identity()
	if is_identified:
		identified.emit()


## ID guardado en el celular, por si OS.get_unique_id() viene vacío (pasa en algunas PC).
func _load_or_create_id() -> String:
	if FileAccess.file_exists(ID_PATH):
		var saved := FileAccess.get_file_as_string(ID_PATH).strip_edges()
		if not saved.is_empty():
			return saved
	var new_id := Talo.players.generate_identifier()
	var file := FileAccess.open(ID_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(new_id)
	return new_id


## Evento con props. Talo exige que todas las props sean texto.
func track_event(event_name: String, props: Dictionary = {}) -> void:
	if not is_identified:
		return
	var text_props: Dictionary[String, String] = {}
	for key in props:
		text_props[str(key)] = str(props[key])
	Talo.events.track(event_name, text_props)


## Suma a un contador (stat). Solo sumas positivas: las stats no se "pisan" con el total.
func add_stat(stat_name: String, amount := 1.0) -> void:
	if is_identified and amount > 0.0:
		Talo.stats.track(stat_name, amount)


## Valor del jugador que se reemplaza (fase máxima, cantidad de prestigios...).
func set_player_prop(key: String, value: Variant) -> void:
	if is_identified:
		Talo.current_player.set_prop(key, str(value))
