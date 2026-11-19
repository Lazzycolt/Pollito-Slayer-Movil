class_name Tutorial
extends RefCounted
## FTUE (tutorial de la primera vez): consejos cortos que aparecen cuando hacen falta,
## de a uno, y que no pausan el juego (decidido en NOTAS el 19/11).
##
## Esta clase solo lleva la cuenta: qué pasos ya se vieron y cuál se está mostrando.
## Cuándo aparece cada paso y cuándo se da por cumplido lo decide principal.gd, y el globo
## con la flecha lo dibuja el HUD (hud.gd, show_tip / hide_tip).
##
## Los pasos vistos se guardan en la partida (save.json, "tutorial_seen"); el prestigio no
## los reinicia. "Saltar tutorial" (en Opciones) se guarda aparte, en settings.json: así
## funciona igual desde el menú de inicio y desde la pausa, y se puede volver a activar.

## Pasos del tutorial, en el orden en que suelen aparecer.
const STEPS := ["tap", "first_upgrade", "first_boss", "boss_timeout", "minigames", "swipe",
	"video", "prestige"]
## Clave en settings.json: false si el jugador tocó "Saltar tutorial".
const SETTING_KEY := "tutorial_enabled"

## Pasos ya vistos (paso -> true).
var seen := {}
## Paso que se está mostrando ahora ("" si ninguno).
var current := ""


static func is_enabled() -> bool:
	return bool(Settings.get_value(SETTING_KEY, true))


## Activa o desactiva el tutorial y lo guarda en settings.json.
static func set_enabled(enabled: bool) -> void:
	Settings.set_value(SETTING_KEY, enabled)
	Settings.save()


func is_seen(step: String) -> bool:
	return seen.has(step)


## True si ese paso se puede mostrar ahora: el tutorial está activado, el paso no se vio
## y no hay otro consejo en pantalla (van de a uno).
func can_show(step: String) -> bool:
	return is_enabled() and current == "" and not is_seen(step)


func start(step: String) -> void:
	current = step


## Da el paso por visto (y lo saca de pantalla si era el actual).
func finish(step: String) -> void:
	seen[step] = true
	if current == step:
		current = ""


func to_dict() -> Dictionary:
	return {"tutorial_seen": seen.keys()}


## "data" es la partida guardada. Una partida de antes del tutorial (sin "tutorial_seen")
## es de alguien que ya sabe jugar: se dan por vistos todos los pasos.
func load_dict(data: Dictionary) -> void:
	seen.clear()
	current = ""
	var saved: Variant = data.get("tutorial_seen", null)
	if saved is Array:
		for step in saved:
			seen[str(step)] = true
	else:
		for step in STEPS:
			seen[step] = true
