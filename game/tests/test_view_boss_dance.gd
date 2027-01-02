extends TestCase
## Il boss che balla: quando capita, i passi a tempo con il brano, e quando torna il disegno di sempre.

const STEP := 1.0 / 60.0

var _arena: Arena


func test_it_is_rare_and_always_the_same() -> void:
	var s := RunState.new_run(1)
	s.round = 5
	var danced := 0
	for i in 20000:
		s.seed = i * 7919
		var on := BossDance.is_on(s, &"palombaro")
		danced += int(on)
		if on:
			ok(BossDance.is_on(s, &"palombaro"), "riaperta la partita balla ancora")
	ok(danced > 140 and danced < 260, "circa uno su cento: %d su 20000" % danced)


func test_the_round_matters() -> void:
	var s := RunState.new_run(1)
	var seen := {}
	for i in 2000:
		s.round = i
		seen[BossDance.is_on(s, &"palombaro")] = true
	eq(seen.size(), 2, "non è deciso una volta per tutta la partita")


func test_only_who_can() -> void:
	BossDance.always = true
	var s := RunState.new_run(1)
	for kind: StringName in Db.ids(&"boss") + Db.ids(&"nemici"):
		eq(BossDance.is_on(s, kind), kind in BossDance.SONGS, kind)
	BossDance.always = false


## Chi sa ballare ha i disegni di ogni suo aspetto, della misura giusta, e un passo per ogni mezzo battito.
func test_the_drawings() -> void:
	for kind in BossDance.SONGS:
		var song := BossDance.SONGS[kind]
		var steps: Array = BossDance.STEPS[kind]
		eq(steps.size() % BossDance.TURN, 0, "battute intere")
		eq(range(BossDance.FRAMES[kind]).filter(func(i: int) -> bool: return i not in steps), [], "nessun fotogramma inutile")
		var stream: AudioStreamOggVorbis = load(Music.path_of(song))
		eq([stream.loop, stream.loop_offset], [true, 0.0])
		var turns := stream.get_length() / (BossDance.BEATS_S[song] * BossDance.TURN)
		near(turns, roundf(turns), 0.01, "il brano finisce con il ballo: quando ricomincia non salta un passo")
		for look: StringName in EnemyView.LOOKS.get(kind, [kind]):
			var body: Texture2D = load(BossDance.ART_PATH % [look, "corpo"])
			if kind in BossDance.EYES_AT:
				eq(BossDance.EYES_AT[kind].size(), BossDance.FRAMES[kind], look)
			else:
				eq(body.get_size(), (load(BossDance.ART_PATH % [look, "occhi"]) as Texture2D).get_size(), look)
			eq(body.get_width() % BossDance.FRAMES[kind], 0, look)


func test_the_steps_follow_the_song() -> void:
	var c := await _start()
	var view := _view(c)
	var steps: Array = BossDance.STEPS[&"palombaro"]
	var half_beat: float = BossDance.BEATS_S[BossDance.SONGS[&"palombaro"]] / 2.0
	eq(view.is_dancing(), false)
	for i in steps.size() * 2:
		eq(_show(c, (i + 0.5) * half_beat), BossDance.SONGS[&"palombaro"])
		var dance := _dance(view)
		eq([dance.get_child(0).frame, dance.get_child(1).frame], [steps[i % steps.size()], steps[i % steps.size()]])
		eq([dance.visible, _usual(view)], [true, [0.0, 0.0]])
		eq(dance.get_child(0).flip_h, view.body.flip_h)
	_end()


func test_not_everyone_dances() -> void:
	var c := await _start(false)
	eq([_show(c, 1.0), _view(c).is_dancing(), _usual(_view(c))], [&"", false, [1.0, 1.0]])
	_end()


## Chi con gli occhi dice qualcosa li tiene: lo stesso fotogramma di quando non balla, spostato con il corpo.
func test_the_eyes_still_tell() -> void:
	for kind in BossDance.EYES_AT:
		for flip: bool in [false, true]:
			var c := await _start(true, kind)
			var view := _view(c)
			view.eyes.flip_h = flip
			var beat_s := BossDance.BEATS_S[BossDance.SONGS[kind]]
			var steps: Array = BossDance.STEPS[kind]
			for i in steps.size():
				view.animate(i * 0.37)
				var before := [view.eyes.frame, view.eyes.position]
				BossDance.follow(c, _arena.views, (i + 0.5) * beat_s * BossDance.TURN / steps.size())
				var at: Vector2i = BossDance.EYES_AT[kind][steps[i]]
				eq([view.eyes.frame, view.eyes.position], [before[0], before[1] + Vector2(-at.x if flip else at.x, at.y)], kind)
				eq([_usual(view), _dance(view).get_child_count(), _dance(view).get_child(0).frame], [[0.0, 1.0], 1, steps[i]], kind)
			_end()


## Il Banco si divide, e ogni pezzo balla con il disegno della sua misura, sullo stesso passo.
func test_the_pieces_dance_together() -> void:
	var c := await _start(true, &"banco")
	for look: StringName in [&"banco", &"banco_meta", &"banco_quarto"]:
		eq(_show(c, 3.0), BossDance.SONGS[&"banco"])
		var pieces := c.enemies.filter(func(e: Enemy) -> bool: return e.is_boss)
		eq(pieces.size(), {&"banco": 1, &"banco_meta": 2, &"banco_quarto": 4}[look])
		var frames := {}
		for e: Enemy in pieces:
			var dance := _dance(_arena.views[e.uid])
			eq(dance.get_child(0).texture.resource_path, BossDance.ART_PATH % [look, "corpo"])
			frames[dance.get_child(0).frame] = true
		eq(frames.size(), 1, "tutti sullo stesso passo")
		for e: Enemy in pieces:
			c.damage(e, e.hp - e.max_hp * 0.2, &"becchino")
		for i in 3:
			c.step()
	_end()


## La palla a specchi: una luce per ogni pezzo, anche per gli otto dell'Esperto, e quando muore si spegne piano.
func test_the_mirror_ball_turns_the_light_back() -> void:
	eq(MirrorLight.BALL_PX.keys(), EnemyView.LOOKS[MirrorLight.KIND])
	ok(FileAccess.get_file_as_string("res://view/mirror_map.gdshader").contains("const int BALLS = %d;" % MirrorLight.MOST))
	var c := await _start(true, MirrorLight.KIND)
	var fog: ShaderMaterial = _arena.fog.material
	var mirror := MirrorLight.new(_arena)
	var show := func(delta: float) -> Array:
		_show(c, 3.0)
		mirror.advance(delta, c, _arena.views, 0.75, false)
		return [mirror.count(), fog.get_shader_parameter("balls"), EnemyView.BODY_MATERIAL.get_shader_parameter("balls")]
	for pieces: int in [1, 2, 4]:
		eq(show.call(STEP), [pieces, pieces, pieces])
		for e: Enemy in c.enemies.duplicate():
			c.damage(e, e.hp - e.max_hp * 0.2, &"becchino")
		for i in 3:
			c.step()
	for i in MirrorLight.MOST:
		c.spawn(MirrorLight.KIND, i * 0.5, 5.0)
	eq(show.call(STEP)[0], MirrorLight.MOST, "mai più di quante ne disegna")
	c.enemies.clear()
	eq(show.call(MirrorLight.FADE_S / 2.0)[0], MirrorLight.MOST, "si sta spegnendo")
	eq(show.call(MirrorLight.FADE_S), [0, 0, 0])
	_end()


## I conti si fanno una volta per pixel del gioco, mai sullo schermo intero, e solo quando passa il tempo con qualcuno che balla.
func test_the_mirror_costs_nothing_without_a_dance() -> void:
	for on: bool in [false, true]:
		var c := await _start(on, MirrorLight.KIND)
		var mirror := MirrorLight.new(_arena)
		eq(mirror.map.render_target_update_mode, SubViewport.UPDATE_DISABLED)
		_show(c, 1.0)
		mirror.advance(STEP, c, _arena.views, 0.25, false)
		eq(mirror.map.render_target_update_mode, SubViewport.UPDATE_ONCE if on else SubViewport.UPDATE_DISABLED, "in pausa non si rifà")
		var size := Vector2(mirror.map.size)
		var field := _arena.fog.size + Vector2.ONE * (MirrorLight.MARGIN_PX * 2.0 + 1.0)
		ok(not on or size.x <= field.x and size.y <= field.y and maxf(size.x, size.y) <= MirrorLight.REACH_PX * 2.0, "%s" % size)
		mirror.clear()
		eq(mirror.map.render_target_update_mode, SubViewport.UPDATE_DISABLED)
		eq((_arena.fog.material as ShaderMaterial).get_shader_parameter("mirror_map"), null)
		_end()


## Fuori dalla luce non riflette niente, chi non balla e gli altri boss nemmeno, e andando via non resta acceso.
func test_the_mirror_needs_light_and_a_dance() -> void:
	for kind: StringName in [&"banco", &"soffio"]:
		for on: bool in [false, true]:
			var c := await _start(on, kind)
			var mirror := MirrorLight.new(_arena)
			_show(c, 1.0)
			mirror.advance(STEP, c, _arena.views, 0.25, false)
			eq(mirror.count(), int(on and kind == MirrorLight.KIND), "%s %s" % [kind, on])
			if mirror.count() > 0:
				var fog: ShaderMaterial = _arena.fog.material
				var sums: ShaderMaterial = mirror.map.get_child(0).material
				eq(sums.get_shader_parameter("ball")[0].w, 1.0)
				c.enemies[0].r = c.light + 2.0
				mirror.advance(STEP, c, _arena.views, 0.25, false)
				eq(sums.get_shader_parameter("ball")[0].w, 0.0)
				# Con la lampada spenta dal Cieco nemmeno chi è addosso al faro.
				c.enemies[0].r = Combat.contact_distance(c.enemies[0])
				c.light = 0.0
				mirror.advance(STEP, c, _arena.views, 0.25, false)
				eq(sums.get_shader_parameter("ball")[0].w, 0.0, "lampada spenta")
				mirror.clear()
				eq([mirror.count(), fog.get_shader_parameter("balls")], [0, 0])
			_end()


## In due ballano sullo stesso brano, e sullo stesso giro.
func test_two_bosses_one_song() -> void:
	var c := await _start(true, &"soffio")
	c.spawn(&"palombaro", 2.5, 5.0)
	_show(c, 0.0)
	var song := BossDance.SONGS[&"soffio"]
	eq(_show(c, 5.1 * BossDance.BEATS_S[song]), song)
	eq(_dance(_arena.views[c.enemies[-1].uid]).get_child(0).frame, BossDance.STEPS[&"palombaro"][10])
	_end()


## Affondato se ne vedono solo gli oblò; quando torna, balla con lo scafo squarciato.
func test_the_wreck_sinks_and_comes_back() -> void:
	var c := await _start(true, Wreck.SHIP, 6.0)
	var ship := c.enemies[0]
	_show(c, 1.0)
	c.damage(ship, ship.hp - ship.max_hp * 0.4, &"becchino")
	c.step()
	eq(_show(c, 1.1), BossDance.AT_SEA, "al largo ha un brano suo")
	eq([ship.is_sunk, _dance(_arena.views[ship.uid]).get_child(0).visible], [true, false])
	eq(_arena.views[ship.uid].eyes.self_modulate.a, 1.0)
	for i in 3000:
		if not ship.is_sunk:
			break
		c.step()
	eq(_show(c, 1.2), BossDance.SONGS[Wreck.SHIP])
	var body: Sprite2D = _dance(_arena.views[ship.uid]).get_child(0)
	eq([ship.is_sunk, body.visible, body.texture.resource_path], [false, true, BossDance.ART_PATH % [&"relitto_squarciato", "corpo"]])
	eq(_arena.views[ship.uid].silhouette()[0], body.texture, "anche la sagoma nella nebbia")
	_end()


## Una battuta per oblò, e il brano finisce quando la nave torna.
func test_a_bar_for_every_porthole() -> void:
	var sinks: Dictionary = Db.boss(Wreck.SHIP).affonda
	var beats: float = sinks.oblo_s / BossDance.BEATS_S[BossDance.AT_SEA]
	eq(beats, 4.0)
	for speed in Ticker.SPEEDS:
		eq(fposmod(beats, speed), 0.0, "anche a ×%d cade su un battito" % speed)
	var stream: AudioStreamOggVorbis = load(Music.path_of(BossDance.AT_SEA))
	eq(stream.loop, true)
	near(stream.get_length(), sinks.oblo * sinks.oblo_s, 0.001)


## Finché va a tempo non si tocca. Dopo una pausa o un cambio di velocità il prossimo oblò cade di nuovo su un battito.
func test_the_song_keeps_up_with_the_portholes() -> void:
	const BAR_S := 2.5
	for speed in Ticker.SPEEDS:
		for i in 200:
			var away_s := i * 0.1
			eq(BossDance.in_step(away_s / speed + 0.03, away_s, BAR_S, speed), away_s / speed + 0.03, "a tempo")
			var wanted := BossDance.in_step(away_s / speed + 0.3, away_s, BAR_S, speed)
			var until := (BAR_S - fposmod(away_s, BAR_S)) / speed
			var at_porthole := fposmod(wanted + until + 0.001, 0.625)
			ok(speed == 4 and wanted == away_s / speed + 0.3 or at_porthole < 0.01, "×%d a %.1f s: %f" % [speed, away_s, at_porthole])
			near(BossDance.in_step(wanted, away_s, BAR_S, speed), wanted, 0.0001, "una volta a posto resta lì")
	eq(BossDance.in_step(7.0, 6.0, BAR_S, 1), 6.0, "a velocità normale riprende da dov'era")


## Il combattimento è lo stesso, colpo per colpo.
func test_the_fight_does_not_know() -> void:
	var told: Array = []
	for kind in BossDance.SONGS:
		told.clear()
		for on: bool in [false, true]:
			var c := await _start(on, kind, 9.0)
			var mirror := MirrorLight.new(_arena) if on else null
			for i in 600:
				c.step()
				if i % 3 == 0:
					_show(c, i * STEP)
				if mirror != null and i % 3 == 0:
					mirror.advance(STEP, c, _arena.views, i * 0.01, false)
			told.append([c.enemies.map(func(e: Enemy) -> Array: return [e.kind, e.r, e.hp]), c.state.hp, c.t])
			_end()
		eq(told[0], told[1], kind)


## Dove il corpo non si deve vedere, nemmeno il ballo; e la sagoma che la nebbia lascia intravedere è quella di chi balla.
func test_hidden_where_the_body_is_hidden() -> void:
	var c := await _start()
	var view := _view(c)
	_show(c, 1.0)
	eq([_dance(view).get_child(0).visible, view.silhouette()[0]], [true, _dance(view).get_child(0).texture])
	view.body.visible = false
	BossDance.follow(c, _arena.views, 1.0)
	eq(_dance(view).get_child(0).visible, false)
	_show(c, 1.0)
	eq(_dance(view).get_child(0).visible, true)
	_end()


func test_the_hook_startles_him() -> void:
	var c := await _start()
	var view := _view(c)
	_show(c, 1.0)
	view.startle()
	_show(c, 1.1)
	eq([_dance(view).visible, _usual(view)], [false, [1.0, 1.0]])
	for i in ceili(EnemyView.STARTLE_S / STEP) + 1:
		_show(c, 1.2)
	eq([_dance(view).visible, _usual(view)], [true, [0.0, 0.0]], "poi riprende")
	_end()


## La corda lo tira via con il disegno di sempre; la musica continua, e torna ballando con il casco rotto.
func test_pulled_away_and_back() -> void:
	var c := await _start()
	var boss := c.enemies[0]
	var old := _view(c)
	_show(c, 1.0)
	c.damage(boss, 1e6, &"becchino")
	eq(_show(c, 1.1), BossDance.SONGS[&"palombaro"])
	eq([old.is_dancing(), _usual(old)], [false, [1.0, 1.0]])
	var view := _view(c)
	ok(view != old)
	eq([view.look, view.is_dancing()], [&"palombaro_rotto", true])
	eq(_dance(view).get_child(0).texture.resource_path, BossDance.ART_PATH % [&"palombaro_rotto", "corpo"])
	_end()


func test_he_dies_as_always() -> void:
	var c := await _start()
	var boss := c.enemies[0]
	boss.act = 1
	_show(c, 1.0)
	var view := _view(c)
	c.damage(boss, 1e9, &"becchino")
	c.step()
	eq(_show(c, 1.1), &"", "la musica finisce")
	for i in 60:
		_show(c, 1.2)
	eq([view.is_dancing(), view.body.visible, view.eyes.visible], [false, false, false], "si vede solo la sua morte")
	_end()


## A partita persa resta com'è di solito, e la musica finisce.
func test_when_the_fight_is_over() -> void:
	var c := await _start()
	_show(c, 1.0)
	c.finished = true
	eq(_show(c, 1.1), &"")
	eq([_view(c).is_dancing(), _usual(_view(c))], [false, [1.0, 1.0]])
	_end()


func _view(c: Combat) -> EnemyView:
	return _arena.views[c.enemies[0].uid]


## Quanto si vedono il corpo e gli occhi di sempre.
func _usual(view: EnemyView) -> Array:
	return [view.body.self_modulate.a, view.eyes.self_modulate.a]


func _dance(view: EnemyView) -> BossDance:
	return view.get_children().filter(func(node: Node) -> bool: return node is BossDance and not node.is_queued_for_deletion())[0]


## Un combattimento con il solo boss, che balla o no.
func _start(on := true, kind := &"palombaro", r := 5.0) -> Combat:
	BossDance.always = on
	var tree := Engine.get_main_loop() as SceneTree
	_arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(_arena)
	# Nel primo fotogramma del processo la scena non è ancora pronta.
	await tree.process_frame
	_arena.set_process(false)
	var c := Combat.new(RunState.new_run(1), {groups = [], bosses = []})
	c.state.char_order.assign([&"becchino", &"veggente", &"guardiano"])
	c.attackers_enabled = false
	c.state.hp = 1e6
	c.spawn(kind, 0.7 if kind != Wreck.SHIP else -PI / 2.0, r)
	if kind == Wreck.SHIP:
		c.wreck = Wreck.new(c)
		c.wreck.begin_alone(c.enemies[0])
	_arena.bind(c)
	_arena.sync(1.0)
	return c


## Un fotogramma, come fa la partita. Restituisce il brano che si dovrebbe sentire.
func _show(c: Combat, song_s: float) -> StringName:
	_arena.react(c.events)
	c.events.clear()
	_arena.sync(1.0)
	_arena.advance(STEP)
	return BossDance.follow(c, _arena.views, song_s)


func _end() -> void:
	BossDance.always = false
	_arena.free()
