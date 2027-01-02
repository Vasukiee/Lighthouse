class_name BossScene
extends Control
## La mossa di un boss, in piccolo e da capo ogni pochi secondi. Non è un disegno a parte: è un combattimento vero,
## con le regole e la grafica di sempre, di cui qui si decidono solo l'inizio e i colpi. Se cambia una regola cambia
## anche la scena. Per un boss nuovo basta la sua voce in MOVES.

## Ogni voce: `light` la luce scelta; `from` da che parte arriva, in gradi, e a quanti metri dal faro; `health` quanta
## salute ha, da 0 a 1; `set` com'è all'inizio, campi di Enemy; `hits` i colpi: quando, e quanto tolgono a chi li
## riceve; `back_deg` da che parte torna chi sparisce; `fast` da quando si va al doppio, o a `speed`; `length` quanto dura.
## Per chi affonda e torna, al posto di `health` e `length`: `above` quanta salute gli manca per affondare, e `after_back`
## quanto dura dopo che è tornato, `back_m` da quanto lontano. Il resto lo dicono i suoi dati. I tempi sono in secondi di gioco. `counter`: cosa cambia per chi sa già come si contrasta.
## Per chi è troppo grande per arrivare di lato: `tall` quanto è alto il riquadro, e `tower_up` a quanti pixel dal fondo sta
## il faro.
## Per chi fa rialzare i caduti: `with` chi c'è con lei, con il lato in gradi e i metri, `falls` quando cade ognuno, `sings`
## quando comincia a cantare.
## Un colpo toglie una parte della salute massima, o del fiato a chi lo sta trattenendo.
const MOVES: Dictionary[StringName, Dictionary] = {
	&"soffio": {
		light = &"media", from = Vector2(0, 5.9), set = {entered = true, breath_t = 5.4}, length = 6.6,
		counter = {
			hits = [Vector2(1.2, 0.2), Vector2(1.7, 0.2), Vector2(2.2, 0.2), Vector2(2.7, 0.2), Vector2(3.2, 0.2),
					Vector2(4.2, 0.04), Vector2(4.9, 0.04)],
		},
	},
	&"palombaro": {
		light = &"media", from = Vector2(0, 5.2), health = 0.6, back_deg = 180.0, fast = 3.6, length = 9.8,
		hits = [Vector2(0.7, 0.04), Vector2(1.4, 0.04), Vector2(2.1, 0.04)],
	},
	&"banco": {
		light = &"media", from = Vector2(0, 5.0), health = 0.6, length = 5.6,
		hits = [Vector2(0.6, 0.05), Vector2(1.1, 0.05), Vector2(2.1, 0.25), Vector2(2.6, 0.25), Vector2(3.1, 0.25),
				Vector2(3.6, 0.25)],
	},
	&"relitto": {
		light = &"media", from = Vector2(-90, 4.6), above = 0.1, fast = 2.6, speed = 4, back_m = 7.0, after_back = 13.0,
		tall = 170.0, tower_up = 24.0,
		hits = [Vector2(0.6, 0.05), Vector2(1.2, 0.03), Vector2(1.8, 0.05)],
	},
	&"nenia": {
		light = &"media", from = Vector2(0, 4.6), length = 7.6, sings = 2.0,
		with = [[&"naufrago", 24.0, 4.0], [&"levriero", -27.0, 4.4], [&"naufrago", -14.0, 3.2]], falls = [0.5, 1.0, 1.5],
		counter = {
			length = 9.2, hits = [Vector2(5.7, 0.2), Vector2(6.1, 0.2), Vector2(6.5, 0.2), Vector2(6.9, 1.0)],
		},
	},
}
## Chi dà i colpi: il suo sguardo parte dal faro, e si capisce da dove arrivano.
const HERO := &"veggente"
const FADE_S := 0.35
## Quanto è alto il riquadro, di solito.
const TALL_PX := 126.0
## Dopo un fotogramma lungo non si recupera tutto insieme.
const MAX_DELTA_S := 0.1

## Meno lampi.
var gentle := false
## Vero se si vede anche come si contrasta.
var is_countered := false
var arena: Arena
var combat: Combat

var _move := {}
## Le creature che non si conoscono ancora: di loro si vedono solo gli occhi.
var _unknown: Array[StringName] = []
## Tempo di gioco dall'inizio, e quanto ne manca al prossimo passo.
var _t := 0.0
var _pending := 0.0
var _next_hit := 0
var _box: SubViewportContainer


static func has(id: StringName) -> bool:
	return id in MOVES


## Comincia, se per `id` c'è una scena. `with_counter`: si vede anche come si contrasta.
func open(id: StringName, with_counter: bool, unknown: Array[StringName] = []) -> void:
	close()
	if not has(id):
		return
	_move = MOVES[id].merged({id = id})
	is_countered = with_counter
	if is_countered:
		_move.merge(_move.get("counter", {}), true)
	if "after_back" in _move:
		var sinks: Dictionary = Db.boss(id).affonda
		_move.health = sinks.sotto_salute[0] + _move.above
		_move.length = _move.fast + sinks.oblo * sinks.oblo_s + _move.after_back
	_unknown = unknown
	custom_minimum_size.y = _move.get("tall", TALL_PX)
	visible = true
	_build()
	_restart()


func close() -> void:
	visible = false
	_move = {}
	combat = null
	arena = null
	if _box != null:
		_box.free()
		_box = null


func _process(delta: float) -> void:
	if arena != null:
		advance(minf(delta, MAX_DELTA_S))


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), CreaturePicture.DARK)


## Fa passare un tempo vero.
func advance(delta: float) -> void:
	if _t >= _move.length:
		_restart()
	arena.pace.speed = _move.get("speed", 2) if _t >= _move.get("fast", INF) else 1
	_t += delta * arena.pace.speed
	_pending += delta * arena.pace.speed
	while _pending >= Combat.TICK:
		_pending -= Combat.TICK
		_step()
	_show(delta)


## Il campo di gioco in un riquadro suo: i suoi piani e la sua nebbia restano lì dentro.
func _build() -> void:
	_box = SubViewportContainer.new()
	_box.stretch = true
	_box.mouse_filter = MOUSE_FILTER_IGNORE
	_box.set_anchors_preset(PRESET_FULL_RECT)
	var viewport := SubViewport.new()
	viewport.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	viewport.gui_disable_input = true
	_box.add_child(viewport)
	arena = load("res://view/arena.tscn").instantiate()
	viewport.add_child(arena)
	add_child(_box)
	# Il tempo glielo dà advance(). Solo adesso: entrando nella scena si riaccende.
	arena.set_process(false)
	arena.gentle = gentle
	_box.resized.connect(_center)
	_center()


func _center() -> void:
	arena.position = (_box.size / 2.0).floor()
	if "tower_up" in _move:
		arena.position.y = floorf(_box.size.y - _move.tower_up)
	# Chi va al largo resta nel riquadro.
	arena.room_px = arena.position.y


func _restart() -> void:
	_t = 0.0
	_pending = 0.0
	_next_hit = 0
	var state := RunState.new_run(1)
	state.char_order.assign([HERO])
	state.light_mode = _move.light
	combat = Combat.new(state, {groups = [], bosses = []})
	# I colpi li decide la scena.
	combat.attackers_enabled = false
	var boss := combat.spawn(_move.id, deg_to_rad(_move.from.x), _move.from.y)
	boss.hp *= _move.get("health", 1.0)
	for field: String in _move.get("set", {}):
		boss.set(field, _move.set[field])
	if boss.kind == Wreck.SHIP:
		combat.wreck = Wreck.new(combat)
		combat.wreck.begin_alone(boss)
	for other: Array in _move.get("with", []):
		combat.spawn(other[0], deg_to_rad(other[1]), other[2])
	if "sings" in _move:
		combat.veil.sing_in(_move.sings)
	arena.bind(combat)
	# Di chi combatte qui non importa: le fasce sono tutte uguali.
	arena.set_bands(combat.light, [])
	_show(0.0)


func _step() -> void:
	var was_away := combat.wreck != null and combat.wreck.ship.is_sunk
	combat.step()
	if was_away and not combat.wreck.ship.is_sunk:
		# Il resto della strada, al buio, qui non serve.
		combat.wreck.ship.r = _move.back_m
		combat.wreck.ship.prev_r = _move.back_m
	for i in _move.get("falls", []).size():
		# Gli uid vanno in ordine: il primo è il suo.
		if combat.tick == roundi(_move.falls[i] / Combat.TICK):
			for e in combat.enemies.filter(func(e: Enemy) -> bool: return e.uid == i + 2):
				combat.damage(e, e.hp + e.data.get("corazza", 0.0), HERO)
	var hits: Array = _move.get("hits", [])
	# A passi: mentre la Nenia canta il tempo del round non va avanti.
	while _next_hit < hits.size() and combat.tick * Combat.TICK >= hits[_next_hit].x - Combat.EPSILON:
		_hit(hits[_next_hit].y)
		_next_hit += 1


## Colpisce il boss, o il suo pezzo più indietro: così si dividono tutti.
func _hit(share: float) -> void:
	var target: Enemy = null
	for e in combat.enemies:
		if e.is_boss and (target == null or e.act < target.act
				or e.act == target.act and e.hp / e.max_hp > target.hp / target.max_hp):
			target = e
	if target == null:
		return
	var act := target.act
	combat.damage(target, share * (target.breath_need if target.is_inhaling else target.max_hp), HERO)
	if "back_deg" in _move and target.act > act:
		target.angle = deg_to_rad(_move.back_deg)
		target.prev_angle = target.angle


func _show(delta: float) -> void:
	arena.react(combat.events)
	combat.events.clear()
	arena.sync(_pending / Combat.TICK)
	arena.advance(delta)
	for view: EnemyView in arena.views.values():
		if view.kind in _unknown:
			view.body.visible = false
	var left: float = (_move.length - _t) / arena.pace.speed
	_box.modulate.a = clampf(minf(_t, left) / FADE_S, 0.0, 1.0)
