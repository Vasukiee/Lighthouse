extends BandsCase
## L'onda del Cieco: quando c'è, ogni quanto parte, che cosa si vede, e che cosa ne resta dopo.

const FRAME_S := 1.0 / 60.0
const TEAM: Array[StringName] = [&"cieco", &"veggente", &"becchino"]
const HELPED: Array[StringName] = [&"veggente", &"cieco", &"becchino"]

var _owed := 0.0


## Solo quando combatte lui: i corpi non si vedono nemmeno alla luce, gli occhi sì. Quando aiuta tutto resta com'era.
func test_only_when_he_fights() -> void:
	for team: Array[StringName] in [TEAM, HELPED]:
		var is_his := team == TEAM
		var c := _with_team(team)
		c.attacks._attack_t = INF
		var e := _dummy(c, 4.0)
		var arena := await _arena(c)
		_play_for(arena, c, 0.5)
		var view := arena.views[e.uid]
		eq([arena._echo.is_on, arena._echo.visible, view.body.visible], [is_his, is_his, not is_his], team[0])
		eq([view.eyes.visible, view.eyes.self_modulate.a], [true, 1.0], team[0])
		eq(arena._echo._shapes.size(), int(is_his), team[0])
		arena.free()


## A ×4 le onde non sono più fitte che a ×2, in tempo vero; con meno lampi sono più rade a ogni velocità.
func test_how_often() -> void:
	var counts := {}
	for speed: int in [1, 2, 4]:
		for gentle: bool in [false, true]:
			var c := _with_team(TEAM)
			_dummy(c, 5.0)
			var arena := await _arena(c)
			arena.gentle = gentle
			arena.pace.speed = speed
			counts[[speed, gentle]] = _count(arena, c, speed, 20.0)
			arena.free()
	ok(counts[[1, false]] >= 6, str(counts))
	ok(counts[[1, false]] < counts[[2, false]], str(counts))
	ok(counts[[4, false]] <= counts[[2, false]], str(counts))
	for speed: int in [1, 2, 4]:
		ok(counts[[speed, true]] >= 4 and counts[[speed, true]] <= 20.0 / EchoWave.GENTLE_GAP_S + 1, str(counts))


## Parte con un suo colpo. Se non colpisce nessuno parte da sola, ma solo se c'è qualcuno da sentire.
func test_who_starts_it() -> void:
	var c := _with_team(TEAM)
	_dummy(c, 5.0)
	var arena := await _arena(c)
	for i in 120:
		_play(arena, c)
		if &"echo" in arena.effects.kinds():
			break
	ok(arena._echo.since_s() < 3.0 * FRAME_S, "insieme al colpo: %f" % arena._echo.since_s())
	arena.free()
	for case: Array in [[5.0, true], [15.0, false]]:
		c = _with_team(TEAM)
		c.attacks._attack_t = INF
		_dummy(c, case[0])
		arena = await _arena(c)
		eq(_count(arena, c, 1, 8.0) > 0, case[1], str(case))
		arena.free()


## A lampada spenta l'onda continua.
func test_in_the_dark() -> void:
	var c := _with_team(TEAM)
	_dummy(c, 5.0)
	var arena := await _arena(c)
	c.attacks._lamp_off_ticks = 100000
	ok(_count(arena, c, 1, 8.0) >= 2)
	ok(arena._echo.reach_px >= 9.0 * Arena.PX_PER_M)
	arena.free()


## Quando lui lascia il campo non resta niente: né le sagome, né il fronte, né il tempo che mancava alla prossima onda.
func test_nothing_stays() -> void:
	for how: String in ["un altro eroe", "anteprima", "partita nuova"]:
		var c := _with_team(TEAM)
		_dummy(c, 5.0)
		var arena := await _arena(c)
		for i in 300:
			_play(arena, c)
			if arena._echo.since_s() > 0.1 and arena._echo.since_s() < 0.3:
				break
		ok(arena._front.visible and arena._echo.since_s() < 0.3, how)
		var next := _with_team(TEAM if how == "partita nuova" else HELPED)
		next.attacks._attack_t = INF
		var e := _dummy(next, 4.0)
		if how == "anteprima":
			arena.show_preview({})
		else:
			arena.bind(next)
			arena.sync(1.0)
		eq([arena._echo.since_s(), arena._echo._shapes.size()], [INF, 0], how)
		if how != "partita nuova":
			eq([arena._echo.is_on, arena._echo.visible, arena._front.visible], [false, false, false], how)
		if how == "un altro eroe":
			eq(arena.views[e.uid].body.visible, true)
		arena.free()


## Mentre la Nenia canta non partono onde, e la sua sagoma resta. Il suo corpo non si vede, la luce del viso sì.
func test_her_song() -> void:
	var c := _with_team(TEAM)
	c.attacks._attack_t = INF
	c.state.boss_order = [Veil.SINGER] as Array[StringName]
	var e := c.spawn(Veil.SINGER, 0.0, 5.0)
	e.max_hp = HUGE_HP
	e.hp = HUGE_HP
	var arena := await _arena(c)
	arena.sync(1.0)
	arena.advance(FRAME_S)
	var wax := arena.views[e.uid]._wax
	eq([wax.visible, wax._body.visible, wax._light.visible], [true, false, true])
	eq(arena._echo._shapes[0][4].r, 0.0, "prima del canto")
	arena._greyed = 1.0
	var before := arena._echo._since_s
	arena._hear(1.0, true)
	eq([arena._echo._shapes[0][4].r, arena._echo._since_s], [1.0, before], "mentre canta")
	arena.free()


## Un boss che crolla si sente fino in fondo: la sagoma c'è, i suoi disegni no.
func test_a_boss_falls() -> void:
	for kind: StringName in [&"soffio", &"banco"]:
		var c := _with_team(TEAM)
		c.attacks._attack_t = INF
		var e := c.spawn(kind, 0.0, 5.0)
		var arena := await _arena(c)
		arena.sync(1.0)
		var view := arena.views[e.uid]
		c.enemies.clear()
		arena.sync(1.0)
		arena.advance(FRAME_S)
		arena.advance(FRAME_S)
		eq(arena._echo._shapes.size(), 1, kind)
		eq(arena._echo._shapes[0][4].r, 1.0, kind)
		for layer: DeathFrames.Layer in DeathFrames.Layer.values():
			eq(view._death._sprites[layer].self_modulate.a, float(layer == DeathFrames.Layer.EYES), kind)
		arena.free()


## Alla fine della partita non ne partono più.
func test_not_after_the_end() -> void:
	var c := _with_team(TEAM)
	c.attacks._attack_t = INF
	_dummy(c, 5.0)
	var arena := await _arena(c)
	arena.sync(1.0)
	c.state.phase = &"lost"
	Ending.open(arena, c.state, c.light)
	var starts := 0
	for i in 600:
		arena._hear(FRAME_S, false)
		starts += int(arena._echo.since_s() == 0.0)
	eq(starts, 0)
	arena.free()


func _count(arena: Arena, c: Combat, speed: int, seconds: float) -> int:
	var result := 0
	var before := INF
	for i in roundi(seconds / FRAME_S):
		_play(arena, c, speed)
		result += int(arena._echo.since_s() < before)
		before = arena._echo.since_s()
	return result


func _play(arena: Arena, c: Combat, speed := 1) -> void:
	_owed += FRAME_S * speed
	while _owed >= Combat.TICK:
		_owed -= Combat.TICK
		c.events.clear()
		c.step()
		arena.react(c.events)
	arena.sync(1.0)
	arena.advance(FRAME_S)


func _play_for(arena: Arena, c: Combat, seconds: float) -> void:
	for i in roundi(seconds / FRAME_S):
		_play(arena, c)


func _arena(c: Combat) -> Arena:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(arena)
	await tree.process_frame
	arena.set_process(false)
	arena.bind(c)
	return arena
