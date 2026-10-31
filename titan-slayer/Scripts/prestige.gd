class_name Prestige
extends RefCounted
## Prestigio: volver a la fase 1 a cambio de gemas, que compran mejoras permanentes.
##
## Al hacer prestigio se pierden el oro, la fase y los edificios (gallinero y ring), pero se
## ganan gemas según la fase en la que se hizo. Las gemas y las mejoras de prestigio no se
## pierden nunca. Las gemas solo se consiguen así (decidido en NOTAS, 11/10).
##
## Este script solo guarda los datos y hace las cuentas; no sabe nada de la interfaz ni del
## combate. principal.gd le pregunta los multiplicadores (get_damage_multiplier, etc.) y
## PrestigeMenu (Scripts/prestige_menu.gd) lo usa para mostrar las mejoras.
## Igual que Energy, se guarda con to_dict() y se carga con load_dict().
##
## Para agregar una mejora nueva: sumarla a UPGRADES y usar get_bonus("id") donde haga falta.

## Mejoras que se compran con gemas.
## - per_level: cuánto suma cada nivel (0,25 = +25 %; en "boss_time" son segundos).
## - base_cost y cost_step: el nivel N cuesta base_cost + cost_step × N gemas.
## - max_level: nivel máximo (0 = sin tope).
const UPGRADES := {
	"damage": {
		"name": "Puños de T-rex",
		"description": "+25 % de daño por tap",
		"per_level": 0.25, "base_cost": 1, "cost_step": 1, "max_level": 0,
	},
	"gold": {
		"name": "Pico de oro",
		"description": "+25 % de oro de los enemigos",
		"per_level": 0.25, "base_cost": 1, "cost_step": 1, "max_level": 0,
	},
	"crit": {
		"name": "Golpe crítico",
		"description": "+5 % de chance de pegar x3",
		"per_level": 0.05, "base_cost": 2, "cost_step": 1, "max_level": 10,
	},
	"boss_time": {
		"name": "Reloj de arena",
		"description": "+5 s para derrotar al jefe",
		"per_level": 5.0, "base_cost": 2, "cost_step": 2, "max_level": 6,
	},
	"energy": {
		"name": "Nido grande",
		"description": "+1 de energía máxima",
		"per_level": 1.0, "base_cost": 3, "cost_step": 2, "max_level": 5,
	},
}

## Fase mínima para poder hacer prestigio.
var min_stage := 5
## Gemas por cada fase a partir de min_stage (con 1: fase 5 = 1 gema, fase 10 = 6 gemas).
var gems_per_stage := 1

## Gemas sin gastar.
var gems := 0
## Nivel de cada mejora ("damage" -> 2, ...). Las que no están valen 0.
var levels := {}
## Cuántas veces se hizo prestigio (dato para estadísticas, no cambia nada del juego).
var count := 0


func _init(minimum_stage: int = 5, gems_each_stage: int = 1) -> void:
	min_stage = maxi(minimum_stage, 1)
	gems_per_stage = maxi(gems_each_stage, 1)


# ---------------------------------------------------------------- gemas

## Gemas que se ganan haciendo prestigio en esa fase (0 si todavía no llegó a min_stage).
func get_gems_for_stage(stage: int) -> int:
	if stage < min_stage:
		return 0
	return (stage - min_stage + 1) * gems_per_stage


func can_prestige(stage: int) -> bool:
	return get_gems_for_stage(stage) > 0


## Suma las gemas de la fase y cuenta el prestigio. Devuelve las gemas ganadas.
## Resetear la fase, el oro y los edificios lo hace principal.gd.
func do_prestige(stage: int) -> int:
	var reward := get_gems_for_stage(stage)
	if reward <= 0:
		return 0
	gems += reward
	count += 1
	return reward


# ---------------------------------------------------------------- mejoras

func get_level(id: String) -> int:
	return int(levels.get(id, 0))


## Costo en gemas del próximo nivel de la mejora.
func get_cost(id: String) -> int:
	var upgrade: Dictionary = UPGRADES[id]
	return int(upgrade.base_cost) + int(upgrade.cost_step) * get_level(id)


func is_maxed(id: String) -> bool:
	var max_level := int(UPGRADES[id].max_level)
	return max_level > 0 and get_level(id) >= max_level


func can_buy(id: String) -> bool:
	return not is_maxed(id) and gems >= get_cost(id)


## Compra un nivel de la mejora. Devuelve false (y no gasta nada) si no se puede.
func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	gems -= get_cost(id)
	levels[id] = get_level(id) + 1
	return true


## Lo que suma la mejora en el nivel actual (nivel × per_level).
func get_bonus(id: String) -> float:
	return get_level(id) * float(UPGRADES[id].per_level)


## Multiplicador de daño por tap (nivel 2 = ×1,5).
func get_damage_multiplier() -> float:
	return 1.0 + get_bonus("damage")


## Multiplicador de oro (se multiplica con el del ring).
func get_gold_multiplier() -> float:
	return 1.0 + get_bonus("gold")


## Probabilidad de golpe crítico, de 0 a 1.
func get_crit_chance() -> float:
	return clampf(get_bonus("crit"), 0.0, 1.0)


## Segundos extra para el jefe.
func get_extra_boss_time() -> float:
	return get_bonus("boss_time")


## Puntos extra de energía máxima.
func get_extra_energy() -> int:
	return roundi(get_bonus("energy"))


# ---------------------------------------------------------------- guardado

## Datos para el guardado (principal.gd los mete en el JSON junto con el resto).
func to_dict() -> Dictionary:
	return {
		"gems": gems,
		"prestige_levels": levels.duplicate(),
		"prestige_count": count,
	}


## Carga los datos del guardado. Un guardado viejo sin prestigio arranca con todo en 0.
## (JSON guarda los números como decimales: por eso los int() al leer.)
func load_dict(data: Dictionary) -> void:
	gems = maxi(int(data.get("gems", 0)), 0)
	count = maxi(int(data.get("prestige_count", 0)), 0)
	levels.clear()
	var saved: Variant = data.get("prestige_levels", {})
	if saved is Dictionary:
		for id in saved:
			if UPGRADES.has(id):  # se ignoran mejoras que ya no existen
				levels[id] = maxi(int(saved[id]), 0)
