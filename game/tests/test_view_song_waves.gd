extends TestCase
## Le onde della voce della Nenia: quando partono, quanto sono fitte, e che spariscono con il canto. Come si vedono lo mostra
## tools/shot.gd, casi nenia_canta: senza schermo gli shader non disegnano.

const STEP := 1.0 / 60.0
const HER := Veil.SINGER

var _arena: Arena


## A ogni velocità, in tempo vero, tra un'onda e l'altra passa almeno quanto a ×1. Con meno lampi sono poche, lente e tenui.
func test_how_often() -> void:
	var song_s: float = Db.boss(HER).canta.dura_s
	var apart := {}
	var most := {}
	for speed: int in [1, 2, 4]:
		for gentle: bool in [false, true]:
			var waves := SongWaves.new()
			waves.gentle = gentle
			var starts: Array[float] = []
			var t := 0.0
			var strongest := 0.0
			while t * speed < song_s:
				var before := waves._since_s
				waves.advance(STEP, t * speed / song_s, true, speed)
				if waves._since_s == 0.0 and before > 0.0:
					starts.append(t)
				ok(waves.rings.size() <= SongWaves.MOST)
				for ring in waves.shown():
					strongest = maxf(strongest, ring.y)
				t += STEP
			ok(starts.size() >= (1 if gentle else 2), "×%d %s: %s" % [speed, gentle, starts])
			if speed == 1:
				ok(starts.size() <= 3 if gentle else starts.size() >= 7, str(starts))
			var least := INF
			for i in range(1, starts.size()):
				least = minf(least, starts[i] - starts[i - 1])
			apart[[speed, gentle]] = least
			most[gentle] = strongest
	for speed: int in [2, 4]:
		for gentle: bool in [false, true]:
			ok(apart[[speed, gentle]] >= apart[[1, gentle]] - 0.001, str(apart))
	ok(most[true] < most[false] / 2.0, str(most))
	ok(SongWaves.GENTLE_PX_S < SongWaves.PX_S)


## Partono dalla bocca, si allargano, e lo shader ne riceve sempre lo stesso numero. Più in là si vedono meno.
func test_they_spread() -> void:
	var waves := SongWaves.new()
	waves.advance(STEP, 0.02, true, 1)
	eq([waves.rings.size(), waves.rings[0].x, waves.shown().size()], [1, SongWaves.START_PX, SongWaves.MOST])
	eq(waves.shown()[0].y, 0.0, "appena nata non si vede")
	var last := 0.0
	var seen := INF
	for i in 300:
		# Il canto resta fermo lì: non ne partono altre.
		waves.advance(STEP, 0.02, true, 1)
		if waves.rings.is_empty():
			break
		ok(waves.rings[0].x > last)
		last = waves.rings[0].x
		if last > SongWaves.FORMED_PX:
			ok(waves.shown()[0].y <= seen)
			seen = waves.shown()[0].y
	eq(waves.rings.size(), 0)
	ok(last > SongWaves.REACH_PX - 5.0 and seen < 0.05, "%f %f" % [last, seen])


## Bloccata, spinta o tirata dall'amo tace: le onde spariscono nello stesso fotogramma, e ripartono appena riprende.
func test_a_broken_song() -> void:
	for gentle: bool in [false, true]:
		for how: String in ["stun_t", "push_left_m", "haul_t"]:
			var c := await _sing(gentle)
			_play(c, 30)
			ok(not _arena._song.rings.is_empty(), how)
			ok(_drawn() > 0.0, how)
			c.veil.singer.set(how, 1.0)
			ok(not c.veil.is_hushed(), how)
			_arena.advance(STEP)
			eq([_arena._song.rings.size(), _drawn()], [0, 0.0], how)
			c.veil.singer.set(how, 0.0)
			ok(c.veil.is_hushed(), how)
			_arena.advance(STEP)
			eq(_arena._song.rings.size(), 1, how)
			_end()


## Finito il canto, o caduta lei, non resta niente. E al canto dopo ricominciano dal primo.
func test_the_end_of_the_song() -> void:
	var c := await _sing(false)
	_play(c, 30)
	c.damage(c.veil.singer, 1e9, &"becchino")
	_play(c, 2)
	eq([_arena._song.rings.size(), _arena._grey == null], [0, true])
	_end()
	c = await _sing(false)
	_play(c, roundi(c.veil.singer.data.canta.dura_s / STEP) + 30)
	eq([c.veil.is_hushed(), _arena._song.rings.size(), _arena._grey == null], [false, 0, true])
	c.veil.fallen.append(&"naufrago")
	c.veil.sing_in(0.0)
	_play(c, 12)
	ok(c.veil.is_hushed())
	eq(_arena._song.rings.size(), 1)
	_end()


## Con meno lampi un canto che finisce non le toglie di colpo: vanno ancora un poco, e svaniscono con il grigio.
func test_a_gentle_end() -> void:
	var c := await _sing(true)
	while c.veil.is_hushed():
		_play(c, 3)
	ok(not _arena._song.rings.is_empty() and _arena._grey != null)
	var first := _arena._song.rings[0].x
	_play(c, 1)
	ok(_arena._song.rings[0].x > first)
	_play(c, 90)
	eq([_arena._song.rings.size(), _arena._grey == null], [0, true])
	_end()


## Partono da lei e piegano il campo. Con meno lampi non si piega niente. Dal buio non dicono da dove partono.
func test_where_they_come_from() -> void:
	for gentle: bool in [false, true]:
		for case: Array in [[5.0, false], [12.0, true]]:
			var c := await _sing(gentle, case[0])
			_arena.position = Vector2(180, 250)
			_arena.set_light(6.0)
			_play(c, 6)
			var her: EnemyView = _arena.views[c.veil.singer.uid]
			eq(_told("mouth_px"), her.global_position + SongWaves.MOUTH)
			eq(_told("tower_px"), _arena.global_position)
			eq(_told("is_hidden"), case[1], "a %d metri" % case[0])
			eq(_told("bend_px"), 0.0 if gentle else SongWaves.BEND_PX)
			_end()


## In pausa il campo non avanza, e nemmeno loro. Lo shader sta nel grigio: mai sopra l'interfaccia, vedi test_nenia.
func test_pause() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var play: Play = load("res://ui/play.tscn").instantiate()
	play.controller = Play.debug_controller(10)
	play.controller.state.boss_order[1] = HER
	tree.root.add_child(play)
	await tree.process_frame
	play.set_process(false)
	play.controller.ignite()
	play.show_phase()
	play.ticker.paused = false
	var c := play.controller.combat
	for i in 12000:
		if c.veil != null and c.veil.is_hushed() and c.veil.song_share() > 0.3:
			break
		c.state.hp = c.state.max_hp()
		play.advance(STEP)
	var rings := play.arena._song.rings.duplicate()
	ok(not rings.is_empty())
	play.pause()
	for i in 30:
		play.advance(STEP)
	eq(play.arena._song.rings, rings)
	play.ticker.paused = false
	play.advance(STEP)
	ok(play.arena._song.rings[0].x > rings[0].x)
	play.free()


## Canta a tanti metri, con uno nel velo.
func _sing(gentle: bool, r := 5.0) -> Combat:
	var tree := Engine.get_main_loop() as SceneTree
	_arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(_arena)
	# Nel primo fotogramma del processo la scena non è ancora pronta.
	await tree.process_frame
	_arena.set_process(false)
	_arena.gentle = gentle
	var s := RunState.new_run(5)
	s.char_order.assign([&"becchino", &"veggente", &"guardiano"])
	s.round = 10
	s.hp = 1e6
	var c := Combat.new(s, {groups = [], bosses = []})
	c.attackers_enabled = false
	c.spawn(HER, 0.7, r)
	c.veil.fallen.append(&"naufrago")
	_arena.bind(c)
	c.veil.sing_in(0.0)
	_play(c, 1)
	return c


## Un passo di regole ogni tre fotogrammi, come in gioco a ×1.
func _play(c: Combat, frames: int) -> void:
	for i in frames:
		if i % roundi(Combat.TICK / STEP) == 0:
			c.step()
		_arena.react(c.events)
		c.events.clear()
		_arena.sync(1.0)
		_arena.advance(STEP)


## Quanto si vede l'onda più forte, da ciò che ha lo shader. Il grigio può già non esserci più.
func _drawn() -> float:
	if _arena._grey == null:
		return 0.0
	var result := 0.0
	for wave: Vector2 in _told("waves"):
		result = maxf(result, wave.y)
	return result


func _told(what: StringName) -> Variant:
	return (_arena._grey.material as ShaderMaterial).get_shader_parameter(what)


func _end() -> void:
	_arena.free()
