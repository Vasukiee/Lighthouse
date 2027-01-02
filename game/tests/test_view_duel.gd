extends TestCase
## I duelli sul campo: ciò che l'arena mostra di ognuna delle Nemesi, dal silenzio alla fine.

const FRAME := 1.0 / 60.0
const TEAM: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]

var _arenas: Array[Arena] = []
## Il tempo che non basta ancora per un passo.
var _owed := 0.0


## Tutte, fino in fondo: battute e no. Alla fine non resta nessuno e la luce è com'era.
func test_every_duel_to_the_end() -> void:
	for id in Db.nemesis_ids():
		for win: bool in [true, false]:
			var d := _duel(id)
			var arena := await _arena(d)
			_play(arena, d, 14.0)
			ok(d.is_open() and not arena.views.is_empty(), id)
			if win:
				d.main.hp = 0.0
			else:
				d.state.hp = 0.0
			_play(arena, d, 0.05)
			eq([d.finished, d.won], [true, win], id)
			ok(arena.views.is_empty(), "%s: nessuno resta in campo" % id)
			var left := arena.deaths_left_s()
			ok(left > 1.0 and left < 5.0, "%s: %f" % [id, left])
			arena.sync(1.0)
			near(arena.deaths_left_s(), left, 0.001, "non ricomincia")
			if not win:
				arena.advance(Arena.DIM_S + 0.2)
				ok(_light(arena) < 2.0 * Arena.PX_PER_M, "%s: la luce si abbassa" % id)
				ok(arena._leaving.all(func(view: NemesisView) -> bool: return view.eyes.visible), id)
			for i in ceili(left / FRAME) + 2:
				arena.advance(FRAME)
			eq([arena.deaths_left_s(), arena._dying.size(), arena._leaving.size()], [0.0, 0, 0], id)
			near(_light(arena), d.light * Arena.PX_PER_M, 0.01, id)
	_clear()


## Tre secondi in cui non si vede niente: mare fermo, nessun segno, nemmeno l'ordine di prima. Chi è appena morto finisce
## di sparire.
func test_silence() -> void:
	var d := _duel(&"risepolto")
	d.state.standing_order = {kind = &"direction", angle = 1.0}
	var arena := await _arena(null)
	var c := Combat.new(RunState.new_run(1), {groups = [], bosses = []})
	c.spawn(&"naufrago", 0.0, 3.0)
	arena.bind(c)
	arena.sync(1.0)
	c.enemies.clear()
	arena.sync(1.0)
	arena.bind(d)
	eq(arena._dying.size(), 1)
	_play(arena, d, 1.0)
	var sea := arena._weather_time
	_play(arena, d, 1.8)
	eq(arena._weather_time, sea, "mare fermo")
	eq([arena.views.size(), arena._dying.size(), arena.effects.kinds().size(), arena.effects.direction], [0, 0, 0, null])
	_clear()


## Prima gli occhi, al buio; la luce si allarga da sola, e poi il corpo.
func test_eyes_first_then_the_light() -> void:
	var d := _duel(&"scucito", &"stretta")
	var narrow := d.light
	var arena := await _arena(d)
	while not d.is_open():
		_play(arena, d, FRAME)
	near(_light(arena), narrow * Arena.PX_PER_M, 1.0)
	_play(arena, d, 0.4)
	var view := arena.views[d.main.uid] as NemesisView
	ok(view.eyes.modulate.a > 0.5 and view.body.modulate.a == 0.0)
	_play(arena, d, 1.8)
	near(_light(arena), 8.0 * Arena.PX_PER_M, 0.01)
	eq([view.eyes.modulate.a, view.body.modulate.a], [1.0, 1.0])
	_clear()


## Riaprendo l'app a metà, il primo fotogramma è già quello giusto.
func test_resumed_at_once() -> void:
	for id in Db.nemesis_ids():
		var d := _duel(id)
		for i in 220:
			d.step()
		var arena := await _arena(d)
		arena.sync(1.0)
		near(_light(arena), 8.0 * Arena.PX_PER_M, 0.01, id)
		eq(arena._sea, 0.0, id)
		eq(arena.views.size(), d.enemies.size(), id)
		for view: NemesisView in arena.views.values():
			eq(view.body.modulate.a, 1.0, id)
	_clear()


func test_risepolto_on_the_field() -> void:
	var d := _duel(&"risepolto")
	var arena := await _arena(d)
	var seen := {}
	for i in 1600:
		_play(arena, d, Combat.TICK)
		if d.finished:
			break
		if not d.is_open():
			continue
		arena.sync(1.0)
		var pose := d.pose_of(d.main)
		var view := arena.views[d.main.uid] as NemesisView
		seen[pose.pose] = true
		eq(view.body.visible, pose.pose != &"sotto", pose.pose)
		eq(view.eyes.visible, pose.pose != &"sotto", pose.pose)
		if pose.pose == &"colpisce":
			eq(view.body.frame_coords.x >= 3, pose.time_s >= d.data.carica_s - 0.001, "il colpo")
		if pose.pose == &"terra":
			near(view.position.distance_to(Vector2.from_angle(d.main.angle) * d.main.r * Arena.PX_PER_M), 0.0, 0.01)
	for pose: StringName in [&"cammina", &"scava", &"sotto", &"terra", &"esce", &"colpisce"]:
		ok(pose in seen, pose)
	_clear()


## Senza le palpebre e i colpi non si distinguono: stesso disegno per chi sta ferma, dal tempo comune.
func test_riflessa_does_not_tell() -> void:
	var d := _duel(&"riflessa")
	var arena := await _arena(d)
	for i in 300:
		_play(arena, d, Combat.TICK)
		arena.sync(1.0)
		for e in d.enemies:
			if d.pose_of(e).pose == &"ferma":
				var view := arena.views[e.uid] as NemesisView
				eq(view.body.frame_coords, Vector2i(view._frame(&"ferma", view._time), 0), "dal tempo comune")
	_clear()


## Cinque pezzi dritti lungo il cerchio, specchiati secondo dove vanno; in fila ne resta uno.
func test_lungo_pieces() -> void:
	var d := _duel(&"lungo")
	var arena := await _arena(d)
	_play(arena, d, 5.0)
	var view := arena.views[d.main.uid] as NemesisView
	eq(view._bodies.filter(func(s: Sprite2D) -> bool: return s.visible).size(), 5)
	for i in range(1, 5):
		ok(view._bodies[i].position.y >= view._bodies[i - 1].position.y, "chi è più in basso copre")
	d.attacks.obey({kind = &"direction", angle = d.main.angle + PI})
	var was_line := false
	for i in 400:
		_play(arena, d, Combat.TICK)
		if d.finished:
			break
		if d.pose_of(d.main).pose == &"fila":
			was_line = true
			eq(view._bodies.filter(func(s: Sprite2D) -> bool: return s.visible).size(), 1)
	ok(was_line)
	_clear()


## Il raggio parte dov'è puntato anche se non c'è nessuno, largo quanto quello vero.
func test_idle_beam() -> void:
	var d := _duel(&"lungo")
	var arena := await _arena(d)
	_play(arena, d, 4.0)
	arena.effects.clear()
	arena.react([{type = &"beam_idle", uid = 0, angle = 1.0}] as Array[Dictionary])
	eq(arena.effects.kinds(), [&"beam"] as Array[StringName])
	near(arena.effects._marks[0].at.angle(), 1.0, 0.001)
	ok(arena.effects.beam_outline(arena.effects._marks[0].at).size() > 3)
	ok(arena.effects.beam_half_px > 0.0)
	_clear()


func test_right_moment_is_confirmed() -> void:
	var d := _duel(&"risepolto")
	var arena := await _arena(d)
	_play(arena, d, 4.0)
	d.succeed()
	arena.react(d.events)
	ok(&"moment" in arena.effects.kinds())
	_clear()


## I gesti dello Scucito valgono solo con gli occhi che hanno.
func test_scucito_rows() -> void:
	eq(NemesisView.gesture_row(&"perde", 4), &"perde")
	eq(NemesisView.gesture_row(&"ricuce", 6), &"ricuce")
	eq(NemesisView.gesture_row(&"ricuce", 8), &"")
	var d := _duel(&"scucito")
	var arena := await _arena(d)
	var rows := {}
	for i in 500:
		_play(arena, d, Combat.TICK)
		if d.finished:
			break
		if d.is_open():
			rows[(arena.views[d.main.uid] as NemesisView).body.frame_coords.y] = true
	ok(rows.size() >= 6, str(rows.keys()))
	_clear()


## Della Nemesi non resta traccia tra le creature viste, e il boss che non è venuto non c'è.
func test_ending_does_not_name_them() -> void:
	var s := RunState.new_run(3)
	s.char_order.assign(TEAM)
	s.round = 7
	s.nemeses.round = 5
	var ending := Ending.new()
	ending._state = s
	ending._arena = await _arena(null)
	ending._arena._add_view(&"risepolto")
	ending._arena.views[1] = ending._arena._add_view(&"risepolto")
	var met := ending._met()
	eq(met.bosses, [] as Array[StringName])
	ok(&"risepolto" not in met.kinds)
	ending.free()
	_clear()


## La lenza dice tutto da sola, anche ferma e con meno lampi: dritta se tira, a onde se trema, curva da un lato se è molle.
func test_the_line_of_sfuggita() -> void:
	for gentle: bool in [false, true]:
		var d := _duel(&"sfuggita")
		var arena := await _arena(d)
		arena.gentle = gentle
		var shapes := {}
		var released := false
		while shapes.size() < 3 and d.t < 30.0:
			_play(arena, d, Combat.TICK)
			if d.is_open() and d.pose_of(d.main).pose == &"trema" and d.pose_of(d.main).time_s > 0.6 and not released:
				released = true
				d.attacks.obey({kind = &"amo", uid = 0})
			var line := arena.effects.fish_line
			eq(line.is_empty(), not d.is_open() or d.line() == &"")
			if line.is_empty():
				continue
			var view := arena.views[d.main.uid] as NemesisView
			ok(line[0].distance_to(view.position) < 48.0, "parte dalla bocca")
			shapes[line[1]] = Effects.fish_line_points(line[0], line[1], line[3])
		eq(shapes.size(), 3, str(shapes.keys()))
		var wide := {}
		for shape: StringName in shapes:
			var points: PackedVector2Array = shapes[shape]
			var way := (points[-1] - points[0]).normalized()
			var sides := Array(points).map(func(point: Vector2) -> float: return way.cross(point - points[0]))
			wide[shape] = [sides.max() > 2.0, sides.min() < -2.0]
		eq([wide[&"tesa"], wide[&"trema"], wide[&"molle"].count(true)], [[false, false], [true, true], 1])
	_clear()


## Da ogni parte del faro, anche quasi sopra o sotto: molle si scosta da un lato solo, e se può verso il basso.
func test_a_loose_line_shows_from_every_side() -> void:
	for degrees in range(0, 360, 5):
		for far: float in [25.0, 60.0]:
			var tip := Vector2.from_angle(deg_to_rad(degrees)) * far
			var points := Effects.fish_line_points(tip, &"molle", 0.0)
			var way := (points[-1] - points[0]).normalized()
			var sides := Array(points).map(func(point: Vector2) -> float: return absf(way.cross(point - points[0])))
			near(sides.max(), Effects.SAG_PX, 0.5, "%d gradi" % degrees)
			var height: float = Array(points).reduce(func(sum: float, point: Vector2) -> float: return sum + point.y, 0.0) / points.size()
			ok(height > (points[0].y + points[-1].y) / 2.0 - Effects.SAG_PX * Effects.UPRIGHT, "%d gradi: sale" % degrees)


func test_eyes_to_show_elsewhere() -> void:
	for id: StringName in Db.nemesis_ids() + [Duel.PIECE]:
		var size := EnemyView.eyes_texture(id).region.size
		ok(size.x > 2 and size.x < 100 and size.y > 1 and size.y < 80, "%s %s" % [id, size])


func _duel(id: StringName, mode := &"media") -> Duel:
	var hero: StringName = Db.nemesis(id).eroe
	var s := RunState.new_run(7)
	s.char_order.assign([hero] + TEAM.filter(func(other: StringName) -> bool: return other != hero).slice(0, 2))
	s.round = 5
	s.phase = &"combat"
	s.light_mode = mode
	s.duel = id
	s.hp = s.max_hp()
	return Duel.create(s)


func _play(arena: Arena, d: Duel, seconds: float) -> void:
	var time := 0.0
	while time < seconds - 0.0001:
		var delta := minf(FRAME, seconds - time)
		time += delta
		_owed += delta
		while _owed >= Combat.TICK - 0.0001:
			_owed -= Combat.TICK
			d.step()
		var events := d.events.duplicate()
		d.events.clear()
		arena.react(events)
		arena.sync(clampf(_owed / Combat.TICK, 0.0, 1.0))
		arena.advance(delta)


func _light(arena: Arena) -> float:
	return arena._fog_material.get_shader_parameter("light_px")


func _arena(c: Combat) -> Arena:
	var tree := Engine.get_main_loop() as SceneTree
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(arena)
	await tree.process_frame
	arena.set_process(false)
	_arenas.append(arena)
	_owed = 0.0
	if c != null:
		arena.bind(c)
	return arena


func _clear() -> void:
	for arena in _arenas:
		arena.free()
	_arenas.clear()


## Con meno lampi i colpi non schiariscono il corpo, e i sassi della terra che si muove non saltano: restano fermi.
func test_gentle() -> void:
	var d := _duel(&"risepolto")
	var arena := await _arena(d)
	arena.gentle = true
	_play(arena, d, 5.0)
	var view := arena.views[d.main.uid] as NemesisView
	ok(view.gentle)
	view.hit()
	view.recover(0.0)
	eq(view.body.modulate, Color.WHITE)
	_clear()
