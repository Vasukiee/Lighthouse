class_name Ending
extends Node2D
## La fine della partita, sul campo: il faro che crolla, o chi ha chiuso la notte che esce a controllare, rientra, e
## la mappa intera che si vede. Sta dentro Arena, che resta com'era: nemici fermi dove sono, mare e isola.
## Il tempo glielo dà chi la usa, con advance(), dopo quello dell'arena. Quando comincia, e il resoconto che viene
## dopo, non sono affar suo: vedi Play e ResultScreen.

## Persa; vinta, e si spegne perché è giorno; vinta, e la luce si allarga su tutta l'isola.
enum Kind {FALL, DAWN, GLOW}

## Come stanno le cose finché la partita non è finita, vedi fog.gdshader. Arena li rimette così quando nasce.
const LOOKS := {burning = 1.0, lamp = 1.0, lines_seen = 1.0, zones_seen = 1.0, day = 0.0, dawn = 0.0,
		spread = 0.0}
## Quanto dura ognuna, in secondi.
const LENGTHS := {Kind.FALL: 2.5, Kind.DAWN: 4.4, Kind.GLOW: 4.2}

## Chi esce: quando si apre la porta, quando va, quando fa il suo gesto, quando torna.
const DOOR_S := 0.3
const OUT_S := Vector2(0.4, 1.0)
const GESTURE_S := Vector2(1.0, 1.6)
const BACK_S := Vector2(1.6, 2.15)
## Quanto dura ogni posa del passo, e la prima del gesto.
const STEP_S := 0.1
const FIRST_POSE_S := 0.2
## L'ultimo istante, a porta socchiusa.
const SHUT_S := 0.05
## Dove posa i piedi, dal centro del faro: sulla soglia, e dove si ferma. Poi a che punto della strada è uscito
## dalla porta: prima dentro, poi sulla soglia.
const SILL := Vector2(-0.5, 8.5)
const STOP := Vector2(20.5, 26.5)
const INSIDE := 0.12
const ON_SILL := 0.30
## La colonna del disegno che sta sopra SILL.
const HERO_AXIS := 10.0
const HERO_FRAMES := 12
enum Pose {INSIDE, SILL, STAND, STEP_A, STEP_B, GESTURE_A, GESTURE_B, BACK, BACK_A, BACK_B, SILL_BACK, INSIDE_BACK}

## La lampada che si spegne e il giorno che arriva.
const LAMP_S := Vector2(2.15, 2.6)
const DAY_S := Vector2(2.5, 4.0)
const DAWN_S := Vector2(3.3, 4.4)
## Il tratto in cui si vede cambiare qualcosa: prima sarebbe attesa sprecata.
const DAY_FROM := 0.045
const DAWN_STEPS := 8.0
## Come il giorno arriva dove sta il faro, vedi day.gdshaderinc.
const DAY_SPREAD := 2.5
const DAY_LAG := 0.75
## Il legno e le mura alla luce del giorno, che è fredda.
const DAY_TINT := Color(0.74, 0.86, 0.98)
const LAMP_OUT := Color(0.42, 0.50, 0.60)
## La luce che si allarga, e fin dove: tutta l'isola, che finisce prima di 10,8 metri, e l'acqua sotto la riva. Più
## in là il mare resta com'è: a spegnere i riflessi pensa fog.gdshader.
const GLOW_S := Vector2(2.3, 4.0)
const GLOW_M := 17.0
## Quella notte va più piano, dopo la porta.
const SLOW := 0.45

const PITS: Texture2D = preload("res://art/scena_fosse.png")
const SHADOW: Texture2D = preload("res://art/scena_ombra.png")
const SHADOW_AT := Vector2(1.5, 3.5)
const DAY_SHADER: Shader = preload("res://view/day.gdshader")
## Le fosse del Becchino: quale delle tre, e dove.
const PIT_PLACES: Array[Vector3] = [
	Vector3(58, 34, 0), Vector3(-70, 22, 1), Vector3(34, -62, 2), Vector3(-44, -56, 0), Vector3(-30, 74, 2),
	Vector3(84, -22, 1),
]
const PIT_FRAMES := 3
## Il loro colore alla luce del faro.
const PIT_LIT := Color(0.86, 0.66, 0.42)

## Quando si aprono altri occhi, nel buio: il primo e l'ultimo, e quanto ci mettono con meno lampi.
const EYES_S := Vector2(1.45, 2.4)
const EYES_FADE_S := 0.5
## Cerchi storti attorno alle macerie: raggio in pixel e quanti occhi. Più fitti vicino, radi oltre la scogliera.
const EYE_RINGS: Array[Vector2i] = [
	Vector2i(30, 7), Vector2i(44, 9), Vector2i(60, 11), Vector2i(78, 11), Vector2i(98, 11), Vector2i(122, 8), Vector2i(150, 6),
]
const BOSS_EYES_AT := Vector2(65, -50)
const RUBBLE_BOX := Rect2(-17, -10, 48, 28)
## Quanti occhi su dieci sono della creatura più comune.
const COMMON := 0.68

var kind := Kind.FALL
var done := false
## Vero se il faro cade di lato, falso se sprofonda. Lo tira a sorte open(): una moneta tutta sua, mai quella del
## combattimento, che a parità di seme deve restare uguale.
var sideways := false

var _arena: Arena
var _state: RunState
var _t := 0.0
## Dove ci si ferma ad aspettare go_on().
var _until := INF
var _slow := false
## La luce e le fasce quando la partita è finita: stringendosi non cambiano di posto.
var _light_m := 0.0
## Vero se si è perso a lampada già spenta.
var _was_out := false
var _ends := Vector3.ZERO
var _lines_px := Vector3.ZERO
var _lines := Vector3.ZERO
var _day_material: ShaderMaterial
var _hero: Sprite2D
var _pits: Array[Sprite2D] = []
## Dove posa i piedi chi esce: dalla soglia, fuori dalle mura se ci sono, a dove si ferma.
var _way: Array[Vector2] = []
var _ruin: TowerFall
var _more_eyes: Array[EnemyView] = []


## Come finisce una partita vinta o persa.
static func kind_of(state: RunState) -> Kind:
	if state.phase == &"lost":
		return Kind.FALL
	return Kind.DAWN if not state.is_night() or Expert.base(state.night) == Nights.total() else Kind.GLOW


## Prepara la fine sul campo che ha appena smesso di combattere. Va chiamata a partita chiusa; `light_m` è quanto
## era larga la luce. Non si muove niente finché non si chiama advance().
static func open(arena: Arena, state: RunState, light_m: float) -> Ending:
	var ending := Ending.new()
	ending._arena = arena
	ending._state = state
	ending._light_m = light_m
	ending._was_out = arena.is_lamp_out()
	ending.kind = kind_of(state)
	ending.sideways = RandomNumberGenerator.new().randf() < 0.5
	if ending._is_last_night():
		ending._until = BACK_S.y
	# Davanti alla torre e dietro a ciò che le sta davanti: mura, ponteggio, barili.
	arena.add_child(ending)
	arena.move_child(ending, arena.tower.get_index() + 1)
	arena.ending = ending
	ending._build()
	return ending


## Lo stesso campo, ma rifatto da capo per chi guarda il resoconto senza venire dal combattimento: è già finita.
static func still(arena: Arena, state: RunState, gentle: bool) -> Ending:
	arena.gentle = gentle
	arena.upgrades.show_levels(state.upgrades)
	arena.set_bands(state.light, [] as Array[StringName])
	var ending := open(arena, state, state.light)
	if ending._is_last_night():
		ending.finish()
		ending.go_on()
	else:
		ending.finish()
	return ending


func advance(delta: float) -> void:
	if done or is_waiting():
		return
	_show(_t + delta * (SLOW if _slow else 1.0))


func has_begun() -> bool:
	return _t > 0.0


## Salta alla fine, o a dove ci si ferma ad aspettare.
func finish() -> void:
	_show(LENGTHS[kind])


## Vero se il resto si vede dopo, quando si chiama go_on().
func is_waiting() -> bool:
	return _t >= _until


func go_on() -> void:
	if is_waiting():
		_until = INF
		_slow = true


func _is_last_night() -> bool:
	return kind == Kind.DAWN and _state.is_night()


func _build() -> void:
	var fog: ShaderMaterial = _arena.fog.material
	_arena.set_light(_light_m)
	_ends = fog.get_shader_parameter("ends_px")
	_lines_px = fog.get_shader_parameter("lines_px")
	_lines = fog.get_shader_parameter("lines")
	if kind == Kind.FALL:
		for view: EnemyView in _arena.views.values():
			view.still = true
		_build_ruin()
		_add_eyes()
	else:
		_build_island()


func _show(time: float) -> void:
	_t = minf(time, minf(_until, LENGTHS[kind]))
	match kind:
		Kind.FALL:
			_fall()
		Kind.DAWN:
			_walk()
			_break_day()
		Kind.GLOW:
			_walk()
			_glow()
	done = _t >= LENGTHS[kind]


## Quanto si è dentro un tratto di tempo, da 0 a 1.
func _part(span: Vector2) -> float:
	return clampf((_t - span.x) / (span.y - span.x), 0.0, 1.0)


## La luce si stringe tutta insieme, fasce comprese.
func _shrink_light(left: float) -> void:
	_arena.set_light(_light_m * left)
	var fog: ShaderMaterial = _arena.fog.material
	fog.set_shader_parameter("ends_px", _ends * left)
	# Le linee svaniscono sul posto: spostandosi schiarirebbero ciò che attraversano.
	fog.set_shader_parameter("lines_px", _lines_px)
	fog.set_shader_parameter("lines", _lines)


# --- Persa

func _build_ruin() -> void:
	_ruin = TowerFall.new()
	_ruin.lit = _arena.upgrades.tower_image(&"acceso")
	_ruin.unlit = _arena.upgrades.tower_image(&"buio")
	_ruin.bones = _arena.upgrades.bones
	_ruin.z_index = _arena.tower.z_index
	# Senza, a tre pixel per quadretto la torre che si rovescia viene a righe.
	_ruin.position = TowerUpgrades.NUDGE
	_ruin.visible = false
	add_child(_ruin)


func _fall() -> void:
	_arena.calm = 0.0
	if _t >= EYES_S.x:
		# Quando si aprono gli altri, anche chi non era ancora arrivato alla luce guarda con i suoi occhi.
		for view: EnemyView in _arena.views.values():
			view.reveal()
	_arena.tower.visible = false
	_ruin.visible = true
	_ruin.sideways = sideways
	_ruin.gentle = _arena.gentle
	# Con meno lampi si spegne piano da subito, senza stringersi di colpo.
	var gentle := _arena.gentle
	var burning := 0.0 if _was_out else 1.0 - (smoothstep(0.0, 1.2, _t) if gentle else smoothstep(0.92, 1.3, _t))
	var left := 1.0 - (0.22 * smoothstep(0.0, 1.2, _t) if gentle else 0.62 * smoothstep(0.35, 1.2, _t))
	_shrink_light(left if burning > 0.0 else 0.0)
	# Le fosse e gli altri segni a terra se ne vanno con la luce.
	_arena.effects.modulate.a = burning
	_arena.show_look("burning", burning)
	_arena.show_look("lines_seen", 1.0 - smoothstep(0.0, 0.2, _t))
	_ruin.t = _t
	_ruin.lamp = burning
	_arena.upgrades.lamp = burning
	_arena.upgrades.collapse(_ruin.fallen())
	# Nel buio le macerie si devono riconoscere.
	_ruin.modulate = Color.WHITE.lerp(Color(1.35, 1.4, 1.5), smoothstep(1.3, 2.0, _t))
	_ruin.queue_redraw()
	for i in _more_eyes.size():
		# Sparsi nel tempo, mai molti insieme.
		var since := _t - lerpf(EYES_S.x, EYES_S.y, fposmod(i * 0.618, 1.0))
		var eyes := _more_eyes[i].eyes
		eyes.visible = since >= 0.0 or done
		eyes.modulate.a = clampf(since / EYES_FADE_S, 0.0, 1.0) if gentle and _t < LENGTHS[kind] else 1.0


## Gli occhi di chi è arrivato in questa partita, fermi, dove non ce ne sono già.
func _add_eyes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(_state.seed)
	var met := _met()
	var taken: Array[Rect2] = [RUBBLE_BOX]
	for view: EnemyView in _arena.views.values():
		taken.append(_eyes_box(view.kind, view.position, 6.0))
	if not met.bosses.is_empty():
		_add_eyes_at(met.bosses[-1], BOSS_EYES_AT, 10.0, taken)
	for ring in EYE_RINGS:
		var turn := rng.randf() * TAU
		for i in ring.y:
			var angle := turn + TAU * (i + rng.randf_range(-0.3, 0.3)) / ring.y
			var at := (Vector2.from_angle(angle) * ring.x * rng.randf_range(0.93, 1.08)).round()
			var who: StringName = met.kinds[0]
			if met.kinds.size() > 1 and rng.randf() > COMMON:
				# Ognuna arriva in branco dalle parti sue.
				var sector := int(fposmod(angle / TAU + ring.x / 720.0, 1.0) * (met.kinds.size() - 1) * 2.0)
				who = met.kinds[1 + sector % (met.kinds.size() - 1)]
			_add_eyes_at(who, at, 6.0 if ring.x < 65 else 10.0, taken)


## Il posto che occupano gli occhi di una creatura attorno a un punto, con un po' di margine.
func _eyes_box(who: StringName, at: Vector2, margin: float) -> Rect2:
	var box := EnemyView.eyes_texture(who).region.size + Vector2.ONE * margin
	return Rect2(at - box / 2.0, box)


func _add_eyes_at(who: StringName, at: Vector2, margin: float, taken: Array[Rect2]) -> void:
	var box := _eyes_box(who, at, margin)
	if taken.any(func(other: Rect2) -> bool: return other.intersects(box)):
		return
	taken.append(box)
	var view := _arena.add_eyes(who)
	view.position = at
	view.face_tower()
	# Nel punto scelto sta il centro degli occhi, non del corpo.
	var off := EnemyView.eyes_texture(who).region.get_center() - view.eyes.get_rect().size / 2.0
	view.position -= (Vector2(-off.x, off.y) if view.eyes.flip_h else off).round()
	view.eyes.visible = false
	_more_eyes.append(view)


## Le creature già viste in questa partita: {kinds, bosses}. Di questo round solo quelle in campo: le altre non erano
## ancora arrivate, e il suo boss, se c'è, guarda già da dov'è.
func _met() -> Dictionary:
	# Delle Nemesi non si dice niente: non stanno né tra le creature né tra i boss.
	var past := RunState.new_run(_state.seed, _state.night, _state.aid)
	past.boss_order = _state.boss_order
	# Dove è arrivata una Nemesi il boss non c'era.
	past.nemeses.round = _state.nemeses.round
	var kinds: Array[StringName] = []
	var bosses: Array[StringName] = []
	for number in range(1, _state.round):
		past.round = number
		var made := RoundGen.generate(past, number in _state.map.heavies)
		for group: Dictionary in made.groups:
			_add_new(group.enemies, kinds)
		bosses.append_array(made.bosses)
	for view: EnemyView in _arena.views.values():
		if view.kind not in Db.ids(&"boss") and not NemesisView.has(view.kind):
			_add_new([view.kind], kinds)
	if kinds.is_empty():
		# Persa al primo round senza nessuno in campo.
		_add_new([RoundGen.FALLBACK], kinds)
	return {kinds = kinds, bosses = bosses}


static func _add_new(from: Array, to: Array[StringName]) -> void:
	for id: StringName in from:
		if id not in to:
			to.append(id)


# --- Vinta

func _build_island() -> void:
	_day_material = ShaderMaterial.new()
	_day_material.shader = DAY_SHADER
	if &"becchino" in _state.char_order:
		for place in PIT_PLACES:
			var pit := _add_sprite(PITS, PIT_FRAMES)
			pit.frame = int(place.z)
			pit.position = Vector2(place.x, place.y)
			_pits.append(pit)
	if kind == Kind.GLOW:
		for pit in _pits:
			pit.material = EnemyView.BODY_MATERIAL
			# Si scoprono con la luce: la scena può cominciare dopo, quando il boss ha finito di morire.
			pit.modulate = Color(PIT_LIT, 0.0)
	else:
		var shadow := _add_sprite(SHADOW)
		shadow.centered = false
		shadow.position = SHADOW_AT
		var tower := _add_sprite(_arena.upgrades.tower_image(&"giorno"))
		for sprite: Sprite2D in _pits + [shadow, tower]:
			sprite.material = _day_material
	_hero = _add_sprite(Looks.figure(_state.active()), HERO_FRAMES)
	_hero.centered = false
	# Passa davanti a tutto ciò che sta attorno al faro.
	_hero.z_index = 0
	_way = [SILL, Vector2(SILL.x, maxf(SILL.y, _arena.upgrades.way_out().y)), STOP]
	_hero.visible = false


func _add_sprite(texture: Texture2D, frames := 1) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = texture
	sprite.hframes = frames
	sprite.z_index = _arena.tower.z_index
	add_child(sprite)
	return sprite


## Chi ha chiuso la notte esce, guarda, e rientra.
func _walk() -> void:
	if _t < DOOR_S or _t >= BACK_S.y:
		_arena.upgrades.show_tower(&"acceso")
	else:
		_arena.upgrades.show_tower(&"socchiuso" if _t < OUT_S.x or _t >= BACK_S.y - SHUT_S else &"aperto")
	_hero.visible = _t >= OUT_S.x and _t < BACK_S.y - SHUT_S
	if not _hero.visible:
		return
	var back := _t >= BACK_S.x
	var way := _part(Vector2(BACK_S.x, BACK_S.y - SHUT_S) if back else OUT_S)
	var away := 1.0 - way if back else way
	var step := int((_t - (BACK_S.x if back else OUT_S.x)) / STEP_S) % 4
	if away < INSIDE:
		_hero.frame = Pose.INSIDE_BACK if back else Pose.INSIDE
		away = 0.0
	elif away < ON_SILL:
		_hero.frame = Pose.SILL_BACK if back else Pose.SILL
	elif back:
		_hero.frame = [Pose.BACK_A, Pose.BACK, Pose.BACK_B, Pose.BACK][step]
	elif _t < GESTURE_S.x:
		_hero.frame = [Pose.STEP_A, Pose.STAND, Pose.STEP_B, Pose.STAND][step]
	else:
		_hero.frame = Pose.GESTURE_A if _t < GESTURE_S.x + FIRST_POSE_S else Pose.GESTURE_B
	_hero.position = _feet(away) - Vector2(HERO_AXIS, _hero.texture.get_height())


## A che punto della strada sono i piedi, su un quadretto intero del faro.
func _feet(away: float) -> Vector2:
	var straight := _way[0].distance_to(_way[1])
	var done_px := away * (straight + _way[1].distance_to(_way[2]))
	var at := _way[0].move_toward(_way[1], done_px)
	if done_px > straight:
		at = _way[1].move_toward(_way[2], done_px - straight)
	return (at - SILL).round() + SILL


## La lampada si spegne perché è giorno, e il chiaro scopre tutto.
func _break_day() -> void:
	var gone := _part(LAMP_S)
	var down := smoothstep(0.0, 1.0, gone)
	_shrink_light(1.0 - down)
	_arena.show_look("lines_seen", 1.0 - smoothstep(0.0, 0.3, gone))
	_arena.show_look("lamp", 1.0 - down)
	if down > 0.0:
		_arena.upgrades.show_tower(&"fioco" if down < 0.5 else &"brace" if down < 0.9 else &"spento")
	_arena.tower.modulate = Color.WHITE.lerp(LAMP_OUT, down)
	var part := _part(DAY_S)
	var day := lerpf(DAY_FROM, 1.0, part) if part > 0.0 else 0.0
	_arena.show_look("day", day)
	_arena.show_look("dawn", roundf(DAWN_STEPS * smoothstep(0.0, 1.0, _part(DAWN_S))) / DAWN_STEPS)
	_arena.upgrades.lamp = 1.0 - down
	_arena.upgrades.day = clampf(day * DAY_SPREAD - DAY_LAG, 0.0, 1.0)
	_arena.upgrades.tint = Color.WHITE.lerp(DAY_TINT, _arena.upgrades.day)
	_day_material.set_shader_parameter("day", day)
	_day_material.set_shader_parameter("center_px", _arena.global_position)


## La luce si allarga dal faro e passa appena la riva: si vede l'isola intera, più scura lontano dal faro, e l'acqua
## vicina ne riflette un po'. Il mare aperto resta nero.
func _glow() -> void:
	var wide := smoothstep(0.0, 1.0, _part(GLOW_S))
	_arena.set_light(lerpf(_light_m, maxf(_light_m, GLOW_M), wide))
	var fog: ShaderMaterial = _arena.fog.material
	fog.set_shader_parameter("ends_px", _ends)
	fog.set_shader_parameter("lines_px", _lines_px)
	fog.set_shader_parameter("lines", _lines)
	var bands := 1.0 - smoothstep(0.0, 0.35, wide)
	_arena.show_look("lines_seen", bands)
	_arena.show_look("zones_seen", bands)
	_arena.show_look("spread", wide)
	for pit in _pits:
		pit.modulate.a = wide
