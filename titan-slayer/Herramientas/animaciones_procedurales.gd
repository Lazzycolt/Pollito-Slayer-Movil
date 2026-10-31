class_name ProceduralAnimations
extends RefCounted
## Genera las animaciones "idle" y "death" (muerte) de cada personaje portando las formulas
## procedurales del proyecto de s&box (MarineSkinRig.cs y PollitoRig.cs) a Animation de Godot.
##
## Se corre desde el editor: abrir Herramientas/generar_animaciones.gd y Archivo > Ejecutar
## (Ctrl+Shift+X). Escribe una AnimationLibrary por personaje en res://Animaciones/.
##
## Convencion: todos los numeros estan en el marco de s&box (X adelante, Y izquierda, Z arriba,
## pitch positivo = nariz abajo) y en sus unidades, igual que en el codigo original, y se
## convierten a Godot al final. Asi se pueden comparar uno a uno con el C#.

const FPS := 30.0

## Unidades de s&box a metros de Godot, medido comparando el alto de cada malla con su HullSize.
const UNIT := 0.0415

## Tabla de los jefes, sacada de MarineSkin.cs.
## seal = foca, sea_lion = lobo marino, manatee = manatí, orca = orca.
const BOSSES := {
	"seal":     {"collapse": 0.25, "hull_z": 43.0,  "fidget_hz": 2.5, "fidget": 1.2},
	"sea_lion": {"collapse": 0.40, "hull_z": 83.0,  "fidget_hz": 0.0, "fidget": 0.0},
	"manatee":  {"collapse": 0.35, "hull_z": 62.0,  "fidget_hz": 0.0, "fidget": 0.0},
	"orca":     {"collapse": 0.50, "hull_z": 168.0, "fidget_hz": 0.0, "fidget": 0.0},
}

## Modelo de origen y archivo de salida de cada personaje.
## Ojo: si renombrás estos archivos o carpetas desde Godot, actualizá estas rutas a mano,
## porque el editor no cambia los textos que están dentro de los scripts.
const CHARACTERS := {
	"seal":     {"model": "res://Assets/Jefes/foca.fbx",     "output": "res://Animaciones/foca.res"},
	"sea_lion": {"model": "res://Assets/Jefes/lobo.fbx",     "output": "res://Animaciones/lobo.res"},
	"manatee":  {"model": "res://Assets/Jefes/manati.fbx",   "output": "res://Animaciones/manati.res"},
	"orca":     {"model": "res://Assets/Jefes/orca.fbx",     "output": "res://Animaciones/orca.res"},
	"sardine":  {"model": "res://Assets/Jefes/sardina.fbx",  "output": "res://Animaciones/sardina.res"},
	"pollito":  {"model": "res://Assets/Pollito/pollito.fbx", "output": "res://Animaciones/pollito.res"},
}

## La respiracion original es de 0,8 grados: en pantalla de celular no se ve. Se multiplica.
const BREATH_BOOST := 2.5


# ---------------------------------------------------------------- marco de s&box -> Godot

static func v(s: Vector3) -> Vector3:
	return Vector3(s.y, s.z, s.x)

static func q(s: Quaternion) -> Quaternion:
	return Quaternion(s.y, s.z, s.x, s.w)

static func pitch(d: float) -> Quaternion:
	return Quaternion(Vector3(0, 1, 0), deg_to_rad(d))

static func yaw(d: float) -> Quaternion:
	return Quaternion(Vector3(0, 0, 1), deg_to_rad(d))

static func roll(d: float) -> Quaternion:
	return Quaternion(Vector3(1, 0, 0), deg_to_rad(d))

static func axis_turn(axis: Vector3, d: float) -> Quaternion:
	return Quaternion(axis.normalized(), deg_to_rad(d))

static func forward(r: Quaternion) -> Vector3:
	return r * Vector3(1, 0, 0)

## Mirror() de PollitoRig: la misma vuelta para el otro brazo (espejo en Y).
static func mirror(r: Quaternion) -> Quaternion:
	return Quaternion(-r.x, r.y, -r.z, r.w)

## Vuelta mas corta que lleva la direccion "from" hacia "to".
static func rotation_between(from: Vector3, to: Vector3) -> Quaternion:
	var axis := from.cross(to)
	if axis.length() < 0.0001:
		return Quaternion.IDENTITY
	var c := clampf(from.normalized().dot(to.normalized()), -1.0, 1.0)
	return Quaternion(axis.normalized(), acos(c))

## Curva suave de 0 a 1 (smoothstep).
static func smooth(t: float) -> float:
	return t * t * (3.0 - 2.0 * t)


# ---------------------------------------------------------------- Joint.Pose de s&box

## Aplica las poses (vuelta y desplazamiento en el marco del personaje, como Joint.Pose) y
## devuelve las rotaciones/posiciones locales de cada hueso tocado.
static func apply_poses(sk: Skeleton3D, poses: Dictionary) -> Dictionary:
	var n := sk.get_bone_count()
	var global_rot: Array[Quaternion] = []
	global_rot.resize(n)
	var out := {}
	for i in n:  # Godot guarda los padres antes que los hijos
		var rest := sk.get_bone_rest(i)
		var local_rot := rest.basis.get_rotation_quaternion()
		var local_pos := rest.origin
		var p := sk.get_bone_parent(i)
		var parent_rot := global_rot[p] if p >= 0 else Quaternion.IDENTITY
		var bone_name := sk.get_bone_name(i)
		if poses.has(bone_name):
			var pose: Dictionary = poses[bone_name]
			var conj := parent_rot.inverse()
			var turn: Quaternion = q(pose.get("turn", Quaternion.IDENTITY))
			local_rot = (conj * turn * conj.inverse() * local_rot).normalized()
			if pose.has("offset"):
				var parent_scale := sk.get_bone_global_rest(p).basis.get_scale().x if p >= 0 else 1.0
				local_pos += (conj * v(pose.offset) * UNIT) / parent_scale
			out[bone_name] = [local_rot, local_pos, pose.has("offset")]
		global_rot[i] = parent_rot * local_rot
	return out


## "Hornea" la animacion: muestrea la pose en cada frame y la guarda como pistas de huesos.
static func bake(sk: Skeleton3D, duration: float, looped: bool, sampler: Callable) -> Animation:
	var anim := Animation.new()
	anim.length = duration
	anim.loop_mode = Animation.LOOP_LINEAR if looped else Animation.LOOP_NONE
	var tracks := {}
	var frames := int(round(duration * FPS))
	var last := frames - 1 if looped else frames
	for f in range(last + 1):
		var t := f / FPS
		var data: Dictionary = sampler.call(t)
		var poses: Dictionary = data.poses
		var bones := apply_poses(sk, poses)
		for bone_name in bones:
			var b: Array = bones[bone_name]
			var path: String = "Skeleton3D:" + str(bone_name)
			if not tracks.has(path + "#r"):
				var tr := anim.add_track(Animation.TYPE_ROTATION_3D)
				anim.track_set_path(tr, path)
				tracks[path + "#r"] = tr
				if b[2]:
					var tp := anim.add_track(Animation.TYPE_POSITION_3D)
					anim.track_set_path(tp, path)
					tracks[path + "#p"] = tp
			anim.rotation_track_insert_key(tracks[path + "#r"], t, b[0])
			if tracks.has(path + "#p"):
				anim.position_track_insert_key(tracks[path + "#p"], t, b[1])
		# _frame.LocalPosition del original: todo el cuerpo sube o baja.
		if not tracks.has("frame"):
			var tf := anim.add_track(Animation.TYPE_POSITION_3D)
			anim.track_set_path(tf, "Skeleton3D")
			tracks["frame"] = tf
		anim.position_track_insert_key(tracks["frame"], t, v(data.get("frame", Vector3.ZERO)) * UNIT)
		if data.has("frame_rot"):
			if not tracks.has("frame_rot"):
				var tfr := anim.add_track(Animation.TYPE_ROTATION_3D)
				anim.track_set_path(tfr, "Skeleton3D")
				tracks["frame_rot"] = tfr
			anim.rotation_track_insert_key(tracks["frame_rot"], t, data.frame_rot)
	return anim


# ---------------------------------------------------------------- jefes (MarineSkinRig.Pose)

static func boss_pose(t: float, down: float, params: Dictionary) -> Dictionary:
	var breath := sin(t * 1.4) * 0.8 * BREATH_BOOST * (1.0 - down)
	var fidget := 0.0
	if params.fidget_hz > 0.0:
		fidget = sin(t * params.fidget_hz * TAU) * params.fidget * (1.0 - down)
	var poses := {
		"spine": {"turn": pitch(-breath + down * 14.0)},
		"spine2": {"turn": pitch(down * 8.0 - breath * 0.4)},
		"neck": {"turn": pitch(down * 10.0)},
		"head": {"turn": pitch(down * 18.0 + breath * 0.5)},
	}
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		var bone := "right_shoulder" if i == 0 else "left_shoulder"
		poses[bone] = {"turn": pitch(down * 12.0) * roll(side * 22.0 * down)}
	var frame := Vector3(0, 0, fidget - params.hull_z * 0.22 * down)
	return {"poses": poses, "frame": frame}


static func boss_animations(sk: Skeleton3D, boss_id: String) -> AnimationLibrary:
	var d: Dictionary = BOSSES[boss_id]
	if d.fidget_hz > 0.0:
		# Un numero entero de saltitos por respiracion, para que el ciclo cierre sin salto.
		var period := TAU / 1.4
		d = d.duplicate()
		d.fidget_hz = round(d.fidget_hz * period) / period
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", bake(sk, TAU / 1.4, true,
		func(t): return boss_pose(t, 0.0, d)))
	var collapse: float = d.collapse
	lib.add_animation("death", bake(sk, collapse + 0.6, false,
		func(t): return boss_pose(t, smooth(minf(t / collapse, 1.0)), d)))
	return lib


# ---------------------------------------------------------------- sardina (no tiene rig en el original)

static func sardine_pose(t: float, dead: float) -> Dictionary:
	var wave := (1.0 - dead)
	var poses := {
		"spine1": {"turn": yaw(sin(t * TAU * 1.5) * 6.0 * wave)},
		"spine2": {"turn": yaw(sin(t * TAU * 1.5 - 0.7) * 10.0 * wave)},
		"spine3": {"turn": yaw(sin(t * TAU * 1.5 - 1.4) * 14.0 * wave)},
	}
	# Panza arriba: el pez es largo en X de Godot, gira sobre ese eje y sube su propio alto
	# para quedar apoyado en la arena en vez de hundido.
	var flip := Quaternion(Vector3(1, 0, 0), PI * dead)
	return {"poses": poses, "frame": Vector3(0, 0, sin(t * TAU * 0.5) * 0.5 * wave + 8.4 * dead),
		"frame_rot": flip}


static func sardine_animations(sk: Skeleton3D) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", bake(sk, 2.0, true, func(t): return sardine_pose(t, 0.0)))
	lib.add_animation("death", bake(sk, 0.9, false,
		func(t): return sardine_pose(t, smooth(minf(t / 0.5, 1.0)))))
	return lib


# ---------------------------------------------------------------- pollito (PollitoRig)

const WING_BIND_HEADING := 123.0
const WING_SWING := 50.0
const WING_LIFT := 30.0
const ELBOW_FOLD := -60.0
const WRIST_FOLD := -40.0
const DIVE := 78.0
const BIND_UPPER_ARM := Vector3(-2.1, 3.2, -0.4)
const BIND_FOREARM := Vector3(-2.1, 2.9, -1.5)
const BIND_HAND := Vector3(-0.7, 1.7, -1.3)
## Cuanto baja el cuerpo al caer de cara, para que quede apoyado en la arena (medido en Godot).
const POLLITO_DROP := 4.0

static func lift(heading: float, d: float) -> Quaternion:
	return axis_turn(forward(yaw(heading - 90.0)), d)

static func pointing(yaw_d: float, pitch_d: float) -> Vector3:
	return yaw(yaw_d) * pitch(-pitch_d) * Vector3(1, 0, 0)

static func pollito_pose(t: float, fall: float) -> Dictionary:
	var alive := 1.0 - fall
	var body_pitch := fall * DIVE
	var body := pitch(body_pitch)
	var bob := sin(t * 2.2 + 0.6) * 0.35 * alive
	var poses := {
		"Hip": {"turn": body, "offset": Vector3.ZERO},
		# Vivo, la cabeza deshace el pitch del cuerpo para seguir mirando al rival; caido, se entrega.
		"Head": {"turn": pitch(-body_pitch * alive), "offset": Vector3(0, 0, bob)},
	}
	# Alas: la guardia sosteniendo el cascaron, y al caer cuelgan flojas hacia el piso (Hang()).
	var limp := smooth(fall)
	var hang_shoulder := rotation_between(body * BIND_UPPER_ARM, pointing(70.0, -35.0))
	var hang_elbow := rotation_between(hang_shoulder * body * BIND_FOREARM, pointing(70.0, -50.0))
	var hang_wrist := rotation_between(hang_elbow * hang_shoulder * body * BIND_HAND, pointing(70.0, -50.0))
	var hold := (yaw(-WING_SWING) * lift(WING_BIND_HEADING, WING_LIFT)).slerp(hang_shoulder, limp)
	var elbow := lift(WING_BIND_HEADING - WING_SWING, ELBOW_FOLD).slerp(hang_elbow, limp)
	var wrist := lift(WING_BIND_HEADING - WING_SWING, WRIST_FOLD).slerp(hang_wrist, limp)
	# En el modelo entregado "right_*" esta del lado +Y: es el ala izquierda del pollito.
	poses["right_shoulder"] = {"turn": hold * roll(-8.0)}
	poses["left_shoulder"] = {"turn": mirror(hold) * roll(8.0)}
	poses["right_elbow"] = {"turn": elbow}
	poses["left_elbow"] = {"turn": mirror(elbow)}
	poses["right_wrist"] = {"turn": wrist}
	poses["left_wrist"] = {"turn": mirror(wrist)}
	return {"poses": poses, "frame": Vector3(0, 0, -POLLITO_DROP * smooth(fall))}


static func pollito_animations(sk: Skeleton3D) -> AnimationLibrary:
	var lib := AnimationLibrary.new()
	lib.add_animation("idle", bake(sk, TAU / 2.2, true, func(t): return pollito_pose(t, 0.0)))
	# El original llega al piso en 0,45 s, lineal: un golpe seco de cara.
	lib.add_animation("death", bake(sk, 1.05, false,
		func(t): return pollito_pose(t, minf(t / 0.45, 1.0))))
	return lib


# ---------------------------------------------------------------- todo junto

static func generate_all() -> void:
	DirAccess.make_dir_recursive_absolute("res://Animaciones")
	for character_id in CHARACTERS:
		var paths: Dictionary = CHARACTERS[character_id]
		var scene: Node = load(paths.model).instantiate()
		var sk: Skeleton3D = scene.get_node("Skeleton3D")
		var lib: AnimationLibrary
		if character_id == "pollito":
			lib = pollito_animations(sk)
		elif character_id == "sardine":
			lib = sardine_animations(sk)
		else:
			lib = boss_animations(sk, character_id)
		var output_path: String = paths.output
		var err := ResourceSaver.save(lib, output_path)
		print("%s -> %s (%s)" % [character_id, output_path, error_string(err)])
		scene.free()
