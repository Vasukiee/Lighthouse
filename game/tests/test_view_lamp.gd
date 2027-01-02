extends RematchCase
## Il colore della luce: ambra, o contro un boss il complementare dei suoi occhi.

const EYES := {
	&"palombaro": "ffe14a", &"soffio": "c4f1ff", &"banco": "ff7a2e", &"nenia": "b848f6", &"relitto": "b9db3c",
	&"risepolto": "a9ab5a", &"riflessa": "e58ac0", &"lungo": "5b7cff", &"scucito": "c6f04a", &"sfuggita": "3fd0c8",
}


## Dalla parte opposta del cerchio, e luminoso quanto l'ambra: chi ha questa luce non vede di più.
func test_complements() -> void:
	eq(EYES.size(), Db.ids(&"boss").size() + Db.nemesis_ids().size())
	for kind: StringName in EYES:
		var light := Lamp.against(kind)
		near(absf(angle_difference(light.ok_hsl_h * TAU, Color(EYES[kind]).ok_hsl_h * TAU)), PI, 0.03, kind)
		near(Lamp.brightness(light), Lamp.brightness(Lamp.AMBER), 0.002, kind)
		for part: float in [light.r, light.g, light.b]:
			ok(part >= 0.0 and part <= 1.0, kind)


func _arena(follows := true) -> Arena:
	_open_viewport(PHONE)
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	_viewport.add_child(arena)
	await _settle()
	arena.set_process(false)
	arena.follows_bosses = follows
	return arena


func _shown(arena: Arena) -> Color:
	var v: Vector3 = arena.fog.material.get_shader_parameter("lamp_colour")
	eq(arena.tower.material.get_shader_parameter("lamp_colour"), v, "la lanterna come la luce")
	return Color(v.x, v.y, v.z)


func _is_near(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.01


func _combat(kinds: Array) -> Combat:
	var c := Combat.new(RunState.new_run(1), {groups = [], bosses = []})
	for i in kinds.size():
		c.spawn(kinds[i], i, 8.0)
	return c


## Arriva un boss: il colore passa piano. Morto lui torna l'ambra, e se ce n'è un altro tocca al suo.
func test_turns_with_the_boss() -> void:
	var arena := await _arena()
	var c := _combat([&"naufrago"])
	arena.bind(c)
	arena.sync(1.0)
	arena.advance(3.0)
	ok(_is_near(_shown(arena), Lamp.AMBER), "senza boss")
	c.spawn(&"palombaro", 0.0, 8.0)
	c.spawn(&"banco", 1.0, 8.0)
	arena.sync(1.0)
	ok(_is_near(_shown(arena), Lamp.AMBER), "non di colpo")
	arena.advance(Lamp.TURN_S / 2.0)
	ok(not _is_near(_shown(arena), Lamp.AMBER) and not _is_near(_shown(arena), Lamp.against(&"palombaro")), "a metà")
	arena.advance(Lamp.TURN_S)
	ok(_is_near(_shown(arena), Lamp.against(&"palombaro")), "il primo arrivato")
	for kind: StringName in [&"palombaro", &"banco"]:
		c.enemies.assign(c.enemies.filter(func(e: Enemy) -> bool: return e.kind != kind))
		arena.sync(1.0)
		arena.advance(Lamp.TURN_S + 0.1)
		ok(_is_near(_shown(arena), Lamp.against(&"banco") if kind == &"palombaro" else Lamp.AMBER), "morto %s" % kind)
	_viewport.free()


func test_only_when_it_is_on() -> void:
	var arena := await _arena(false)
	arena.bind(_combat([&"palombaro"]))
	arena.sync(1.0)
	arena.advance(5.0)
	ok(_is_near(_shown(arena), Lamp.AMBER))
	_viewport.free()


## Un campo nuovo comincia dall'ambra anche se quello di prima era di un altro colore: i materiali sono gli stessi.
func test_new_fields_start_amber() -> void:
	var arena := await _arena()
	arena.bind(_combat([&"soffio"]))
	ok(_is_near(_shown(arena), Lamp.against(&"soffio")), "ripreso a metà si vede subito")
	_viewport.free()
	arena = await _arena(false)
	ok(_is_near(_shown(arena), Lamp.AMBER))
	eq(NemesisView.MATERIAL.get_shader_parameter("warm"), Vector3(1.55, 1.24, 0.86), "i corpi come sempre")
	_viewport.free()


## Nel silenzio prima di un duello la luce non dice chi arriva. Finito, torna l'ambra.
func test_duels() -> void:
	var s := RunState.new_run(4)
	s.char_order.assign([Db.nemesis(&"riflessa").eroe])
	s.round = 5
	s.phase = &"combat"
	s.duel = &"riflessa"
	s.hp = s.max_hp()
	var duel := Duel.create(s)
	var arena := await _arena()
	arena.bind(duel)
	while not duel.is_open():
		ok(_is_near(_shown(arena), Lamp.AMBER), "silenzio")
		duel.step()
		arena.sync(1.0)
		if not duel.is_open():
			arena.advance(Combat.TICK)
	arena.advance(Lamp.TURN_S + 0.1)
	ok(_is_near(_shown(arena), Lamp.against(&"riflessa")))
	duel.main.hp = 0.0
	duel.step()
	arena.sync(1.0)
	arena.advance(Lamp.TURN_S + 0.1)
	ok(duel.finished and _is_near(_shown(arena), Lamp.AMBER))
	_viewport.free()


## Nell'app: chi riprende un duello a occhi aperti ritrova subito il colore, senza rivedere il passaggio.
func test_resumed_in_the_app() -> void:
	var store := _store()
	var profile := store.profile()
	profile.veglia.done = 1
	store.save_profile(profile)
	var c := RunController.new(store)
	c.start_rematch(5, &"riflessa")
	_open_eyes(c)
	c.save_fight()
	await _open()
	_main._continue(RunState.Kind.VIGIL)
	var play: Play = _main.screen
	play.set_process(false)
	ok(_is_near(_shown(play.arena), Lamp.against(&"riflessa")))
	await _close()


## Vinta la prima Veglia, con Ancora la luce c'è già, e la volta dopo si legge la salute rimasta.
func test_again_after_the_first() -> void:
	_store()
	await _open()
	_main._start_vigil(ALL)
	for time in 2:
		var play: Play = _main.screen
		play.set_process(false)
		eq([play.arena.follows_bosses, play.is_first_vigil], [time == 1, time == 0])
		for number in 4:
			await _beat(play)
		for i in 600:
			play.advance(1.0 / 30.0)
			if play.get_node("%After").visible:
				break
		var said: String = play.get_node("%AfterDetail").text
		eq([said == Db.text("veglia.luce.annuncio"), "Salute rimasta" in said], [time == 0, time == 1])
		play.again_requested.emit()
	await _close()


func _beat(play: Play) -> void:
	for i in 900:
		play.advance(1.0 / 30.0)
		var duel := play.controller.combat as Duel
		if play._moment == Play.Moment.FIGHT and duel.is_open() and duel.main != null:
			duel.main.hp = 0.0
			break
	for i in 5:
		play.advance(1.0 / 30.0)
