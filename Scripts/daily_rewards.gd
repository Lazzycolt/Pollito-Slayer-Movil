class_name DailyRewards
extends RefCounted
## Premios diarios: la ruleta diaria (pestaña Minijuegos) y el premio por entrar cada día
## con racha (días 1 a 10).
##
## Como Energy, no usa temporizadores: guarda el NÚMERO DE DÍA (días desde 1970, con la hora
## local del celular) en que se usó cada cosa, y compara con el día de hoy. Así da igual si
## el juego estuvo abierto o cerrado: a la medianoche ya hay ruleta y premio nuevos.
##
## Este script solo lleva la cuenta y dice qué premio toca. Dar el premio (sumar el oro, la
## energía o las gemas), mostrar los videos y dibujar las pantallas lo hace principal.gd con
## DailyWheel (Scripts/daily_wheel.gd) y DailyLoginMenu (Scripts/daily_login_menu.gd).
##
## Ruleta: una tirada gratis por día. Después de usarla se puede tirar UNA vez más mirando
## un video (opcional). Los premios de oro se miden en "sardinas" (el oro de una sardina de
## la fase actual), así crecen con la fase igual que el video y el minijuego.
##
## Login: cada día que se entra se cobra el premio del día de la racha (1, 2, 3... 10 y
## vuelve a 1). Si se saltea un día entero, la racha se corta y se vuelve al día 1; ese día
## se puede recuperar la racha mirando un video (opcional).
##
## Ojo: como depende de la fecha del celular, adelantando el reloj se cobra antes (igual que
## la energía). Si el reloj va para atrás no se da nada dos veces: se espera al día siguiente
## al último cobro.

## Porciones de la ruleta, en el orden en que se dibujan (en el sentido de las agujas del
## reloj, empezando arriba). "amount": para el oro son sardinas de la fase actual; para la
## energía y las gemas, la cantidad. "weight": cuántas chances de cada 100 tiene.
## Los premios grandes salen poco (los de 150 sardinas y las 5 gemas, 8 y 3 de cada 100).
const WHEEL_PRIZES := [
	{"type": "gold", "amount": 10, "weight": 26},
	{"type": "energy", "amount": 1, "weight": 16},
	{"type": "gold", "amount": 25, "weight": 18},
	{"type": "gems", "amount": 1, "weight": 9},
	{"type": "gold", "amount": 60, "weight": 12},
	{"type": "energy", "amount": 3, "weight": 8},
	{"type": "gold", "amount": 150, "weight": 8},
	{"type": "gems", "amount": 5, "weight": 3},
]

## Oro de cada día de la racha, en sardinas de la fase actual (día 1 = 10 sardinas...).
## El día 10 es el premio gordo; al día siguiente se vuelve al día 1.
const LOGIN_SARDINES := [10, 15, 20, 30, 40, 55, 70, 90, 120, 200]
const LOGIN_DAYS := 10

## Día en que se usó la tirada gratis de la ruleta (-1 = nunca).
var spin_day := -1
## Día en que se usó la tirada extra con video (-1 = nunca).
var ad_spin_day := -1
## Día de la racha que se cobró la última vez (0 = nunca se cobró, 1 a 10).
var streak := 0
## Día en que se cobró el premio de login la última vez (-1 = nunca).
var login_day := -1


# ---------------------------------------------------------------- días

## Número de día de hoy con la hora local del celular (cambia a la medianoche de acá,
## no a la de Londres).
static func today() -> int:
	var bias_minutes := int(Time.get_time_zone_from_system().get("bias", 0))
	return floori((Time.get_unix_time_from_system() + bias_minutes * 60.0) / 86400.0)


## Segundos que faltan para la medianoche local (para la cuenta regresiva de la ruleta).
static func seconds_to_tomorrow() -> float:
	var bias_minutes := int(Time.get_time_zone_from_system().get("bias", 0))
	var local := Time.get_unix_time_from_system() + bias_minutes * 60.0
	return (floorf(local / 86400.0) + 1.0) * 86400.0 - local


# ---------------------------------------------------------------- ruleta

## True si hoy todavía no se usó la tirada gratis.
func can_spin_free() -> bool:
	return spin_day < today()


## True si hoy ya se usó la gratis pero todavía no la extra con video.
func can_spin_with_ad() -> bool:
	return not can_spin_free() and ad_spin_day < today()


## Elige una porción al azar según las chances ("weight"). Devuelve su índice.
static func roll_prize() -> int:
	var total := 0
	for prize in WHEEL_PRIZES:
		total += int(prize.weight)
	var pick := randi_range(1, total)
	for i in WHEEL_PRIZES.size():
		pick -= int(WHEEL_PRIZES[i].weight)
		if pick <= 0:
			return i
	return 0


## Anota que se usó una tirada (la gratis o la del video).
func use_spin(with_ad: bool) -> void:
	if with_ad:
		ad_spin_day = today()
	else:
		spin_day = today()


# ---------------------------------------------------------------- login con racha

## True si hoy todavía no se cobró el premio de login.
## Si el reloj fue para atrás (el último cobro quedó "en el futuro"), espera.
func can_claim_login() -> bool:
	return login_day < today()


## True si la racha se cortó: se cobró alguna vez, pero no ayer ni hoy.
## (Si el día 10 fue el último, igual se vuelve al día 1: no hay nada que recuperar.)
func is_streak_broken() -> bool:
	return can_claim_login() and login_day >= 0 and login_day < today() - 1 \
		and streak < LOGIN_DAYS


## Día de la racha que toca cobrar hoy (1 a 10). Con "recover" = true, el que tocaría si la
## racha no se hubiera cortado (lo que da el video de recuperar racha).
func get_login_day(recover := false) -> int:
	if is_streak_broken() and not recover:
		return 1
	return streak % LOGIN_DAYS + 1


## Oro del día "day" de la racha, en sardinas (lo multiplica principal.gd).
static func get_login_sardines(day: int) -> int:
	return LOGIN_SARDINES[clampi(day, 1, LOGIN_DAYS) - 1]


## Cobra el premio de hoy. Devuelve el día de la racha cobrado (1 a 10).
func claim_login(recover := false) -> int:
	var day := get_login_day(recover)
	streak = day
	login_day = today()
	return day


# ---------------------------------------------------------------- guardado

## Datos para el guardado (principal.gd los mete en el JSON junto con el resto).
func to_dict() -> Dictionary:
	return {
		"daily_spin_day": spin_day,
		"daily_ad_spin_day": ad_spin_day,
		"login_streak": streak,
		"login_day": login_day,
	}


## Carga los datos del guardado. Partidas de antes de los premios diarios: todo disponible.
func load_dict(data: Dictionary) -> void:
	spin_day = int(data.get("daily_spin_day", -1))
	ad_spin_day = int(data.get("daily_ad_spin_day", -1))
	streak = clampi(int(data.get("login_streak", 0)), 0, LOGIN_DAYS)
	login_day = int(data.get("login_day", -1))
