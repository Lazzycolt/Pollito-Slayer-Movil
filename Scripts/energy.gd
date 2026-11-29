class_name Energy
extends RefCounted
## Energía para jugar minijuegos (GDD 4.7): tiene un máximo y se recarga 1 punto cada
## cierto tiempo, también con el juego cerrado (recarga offline).
##
## No usa temporizadores: guarda la hora (Unix, en segundos) desde la que se está cargando
## el próximo punto. Cada vez que se llama a update() se calcula cuántos puntos se ganaron
## desde esa hora. Así da igual si el juego estuvo abierto, minimizado o cerrado: la cuenta
## es siempre la misma y la recarga offline sale "gratis".
##
## Este script no sabe nada de la interfaz ni del archivo de guardado: principal.gd le pide
## los datos con to_dict() y se los devuelve al cargar con load_dict().
##
## Ojo: como depende de la hora del celular, adelantando el reloj a mano se recarga antes.
## Para un juego sin compras ni ranking no vale la pena complicarlo más.

## Energía máxima (el GDD dice 5; se sube con la mejora "Nido grande" del prestigio).
var max_energy := 5
## Segundos para recargar 1 punto (20 minutos = 1200 segundos).
var seconds_per_point := 1200.0
## Energía actual. Puede pasarse del máximo por premios (ruleta diaria), hasta MAX_EXTRA más.
var current := 5
## Cuánta energía de más (por encima del máximo) se puede juntar con premios.
const MAX_EXTRA := 10

## Hora (Unix) desde la que se está cargando el próximo punto. Solo importa si no está llena.
var _charge_start := 0.0


func _init(max_value: int = 5, seconds: float = 1200.0) -> void:
	max_energy = maxi(max_value, 1)
	seconds_per_point = maxf(seconds, 1.0)
	current = max_energy
	_charge_start = _now()


## Suma los puntos que se recargaron desde la última vez. Devuelve true si cambió la energía.
## Se puede llamar todos los frames: si no pasó nada, no hace nada.
func update() -> bool:
	var now := _now()
	if is_full():
		_charge_start = now
		return false
	# Si el reloj del celular se atrasó (cambio de hora a mano), se empieza a contar de nuevo.
	if now < _charge_start:
		_charge_start = now
		return false
	var points := floori((now - _charge_start) / seconds_per_point)
	if points <= 0:
		return false
	current = mini(current + points, max_energy)
	if is_full():
		_charge_start = now
	else:
		# No se pierde lo que ya venía cargando el punto siguiente.
		_charge_start += points * seconds_per_point
	return true


## Gasta energía. Devuelve false (y no gasta nada) si no alcanza.
func spend(amount: int = 1) -> bool:
	update()
	if current < amount:
		return false
	if is_full():
		# Estaba llena, así que no estaba cargando: la recarga empieza recién ahora.
		_charge_start = _now()
	current -= amount
	return true


## Cambia la energía máxima (mejora "Nido grande" del prestigio). Si sube, los puntos
## nuevos se suman llenos, así la compra se nota enseguida.
func set_max_energy(value: int) -> void:
	value = maxi(value, 1)
	if value > max_energy:
		current += value - max_energy
	max_energy = value
	current = mini(current, max_energy + MAX_EXTRA)


## Suma energía de premio (ruleta diaria). Puede pasarse del máximo, hasta MAX_EXTRA más:
## así un premio nunca se pierde por tener la energía llena.
func add(amount: int) -> void:
	update()
	current = mini(current + maxi(amount, 0), max_energy + MAX_EXTRA)
	if is_full():
		_charge_start = _now()


## Llena la energía de golpe (para el video por energía).
func refill() -> void:
	current = maxi(current, max_energy)
	_charge_start = _now()


func is_full() -> bool:
	return current >= max_energy


## Segundos que faltan para el próximo punto (0 si está llena).
func seconds_to_next() -> float:
	if is_full():
		return 0.0
	return clampf(seconds_per_point - (_now() - _charge_start), 0.0, seconds_per_point)


## Datos para el guardado (principal.gd los mete en el JSON junto con el resto).
func to_dict() -> Dictionary:
	return {
		"energy": current,
		"energy_charge_start": _charge_start,
	}


## Carga los datos del guardado y suma lo que se recargó mientras el juego estuvo cerrado.
## Si el guardado es viejo y no tiene energía, se empieza con la energía llena.
func load_dict(data: Dictionary) -> void:
	current = clampi(int(data.get("energy", max_energy)), 0, max_energy + MAX_EXTRA)
	_charge_start = float(data.get("energy_charge_start", _now()))
	update()


func _now() -> float:
	return Time.get_unix_time_from_system()
