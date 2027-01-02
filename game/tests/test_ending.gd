extends PlayCase
## La scena con cui finisce la partita: quando comincia, che cosa muove e che cosa lascia fermo, e come si salta.
## Le immagini le fa tools/shot.gd.

const HEROES: Array[StringName] = [&"becchino", &"veggente", &"guardiano", &"cerusico", &"cieco"]


func test_everything_stays_still_first() -> void:
	for won: bool in [true, false]:
		var play := await _ended(won)
		var tower := play.arena.tower.texture
		eq(play.get_node("%Banner").text, "", "nessuna scritta sul campo")
		_run(play, Play.STILL_S - 0.1)
		eq(play.get_node("%Bottom").modulate.a, 1.0)
		_run(play, 0.1 + Play.PANEL_S + 0.05)
		eq(play.get_node("%Bottom").modulate.a, 0.0, "il pannello sparisce prima della scena")
		eq(play.get_node("%Hud").modulate.a, 1.0, "la barra in alto resta")
		eq(play.arena.tower.texture, tower)
		eq(play.arena.tower.visible, true)
		eq(_ending(play).done, false)
		_free()


func test_no_notice_covers_the_scene() -> void:
	var play := await _ended(true)
	play.notice.waiting.append(Db.ids(&"obiettivi")[0])
	for i in 60 * 5:
		play.advance(FRAME_S)
		eq(play.notice.visible, false)
	eq(play.notice.unread().size(), 1, "lo dice il resoconto")
	_free()


func test_nothing_can_be_touched_meanwhile() -> void:
	var play := await _ended(false)
	var skip: Control = play.get_node("%Skip")
	eq(skip.visible, true)
	eq(skip.get_global_rect().encloses(play.get_node("%Bottom").get_global_rect()), true)
	ok(skip.get_index() > play.get_node("Safe").get_index(), "sta sopra i comandi")
	_free()


func test_lasts_as_long_as_it_says() -> void:
	for won: bool in [true, false]:
		var play := await _ended(won)
		var left: Array[StringName] = []
		play.left.connect(left.append)
		var length := Play.ending_s(_ending(play).kind)
		_run(play, length - 0.2)
		eq(left.size(), 0)
		_run(play, 0.4)
		eq(left, [&"won" if won else &"lost"] as Array[StringName])
		eq(_ending(play).done, true)
		_free()


func test_a_tap_skips_the_scene() -> void:
	for won: bool in [true, false]:
		var play := await _ended(won)
		var left: Array[StringName] = []
		play.left.connect(left.append)
		_press(play)
		_run(play, Play.SCENE_AT_S + 0.1)
		_press(play)
		eq(left.size(), 0, "chi stava dando ordini tocca ancora")
		_run(play, Play.SKIP_AFTER_S)
		_press(play)
		eq(left.size(), 1)
		eq(_ending(play).done, true, "il campo è come alla fine")
		_press(play)
		_run(play, 3.0)
		eq(left.size(), 1, "una volta sola")
		_free()


func test_pause_waits() -> void:
	var play := await _ended(false)
	_run(play, Play.SCENE_AT_S + 0.5)
	play.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	eq(play.get_node("%Pause").visible, true)
	var before: float = _ending(play)._t
	_run(play, 5.0)
	eq(_ending(play)._t, before)
	play.get_node("%Resume").pressed.emit()
	_run(play, 0.2)
	ok(_ending(play)._t > before)
	_free()


## La sconfitta: chi c'era non fa più un passo, ma i suoi occhi vivono.
func test_enemies_stay_where_they_are() -> void:
	var play := await _ended(false)
	var views: Array = play.arena.views.values()
	eq(views.size(), 4)
	var before := views.map(func(view: EnemyView) -> Vector2: return view.position)
	var bodies := {}
	var eyes := {}
	for i in 240:
		play.advance(FRAME_S)
		for view: EnemyView in views:
			bodies[view.body.position] = true
			eyes[[view.eyes.position, view.eyes.frame]] = true
	eq(views.map(func(view: EnemyView) -> Vector2: return view.position), before)
	eq(bodies.size(), 1, "il corpo è fermo")
	ok(eyes.size() > 1, "gli occhi no")
	_free()


func test_the_light_dies_with_the_tower() -> void:
	for gentle: bool in [false, true]:
		var play := await _ended(false, 0, &"guardiano", gentle)
		var fog: ShaderMaterial = play.arena.fog.material
		var before: float = fog.get_shader_parameter("burning")
		eq(before, 1.0)
		_run(play, Play.SCENE_AT_S)
		var biggest := 0.0
		for i in 60 * 3:
			play.advance(FRAME_S)
			var now: float = fog.get_shader_parameter("burning")
			ok(now <= before + 0.0001, "non si riaccende")
			biggest = maxf(biggest, before - now)
			before = now
		eq(before, 0.0)
		eq(EnemyView.BODY_MATERIAL.get_shader_parameter("burning"), 0.0, "anche i corpi restano al buio")
		if gentle:
			ok(biggest < 0.03, "con meno lampi cala piano: %.3f" % biggest)
		eq(play.arena.tower.visible, false)
		_free()


## I due crolli sono alla pari, li sceglie il caso e non il combattimento.
func test_falls_either_way() -> void:
	var play := await _ended(false)
	var state := play.controller.state
	var aside := 0
	seed(7)
	var expected := randi()
	seed(7)
	for i in 24:
		var arena: Arena = load("res://view/arena.tscn").instantiate()
		_viewport.add_child(arena)
		aside += int(Ending.open(arena, state, 6.0).sideways)
		arena.free()
	ok(aside > 0 and aside < 24, "%d di lato su 24" % aside)
	eq(randi(), expected, "non tocca il caso di tutti")
	_free()


## Nel buio guardano solo creature già arrivate in questa partita: il resto è una sorpresa.
func test_only_eyes_already_met() -> void:
	for number: int in [1, 5, 6]:
		for with_boss: bool in [false, true]:
			if with_boss and number != 5:
				continue
			var play := await _ended(false, 0, &"guardiano", false, number, with_boss)
			var state := play.controller.state
			var allowed: Array[StringName] = [&"naufrago"]
			var past := RunState.new_run(state.seed)
			past.boss_order = state.boss_order
			for round_number in range(1, number):
				past.round = round_number
				for group: Dictionary in RoundGen.generate(past).groups:
					allowed.append_array(group.enemies)
			if number == 6:
				allowed.append(state.boss_order[0])
			var more := _ending(play)._more_eyes
			ok(more.size() > 20, "%d occhi" % more.size())
			for view in more:
				ok(view.kind in allowed, "round %d, boss in campo %s: %s" % [number, with_boss, view.kind])
				eq(view.body.visible, false)
				eq(view.eyes.visible, false, "non subito")
			_run(play, play._ending_at + Ending.LENGTHS[Ending.Kind.FALL])
			for view in more:
				eq(view.eyes.visible, true)
				eq(view.eyes.modulate.a, 1.0)
			_free()


func test_lost_with_nobody_around() -> void:
	var play := await _ended(false, 0, &"guardiano", false, 1)
	play.arena.ending.free()
	var arena: Arena = load("res://view/arena.tscn").instantiate()
	_viewport.add_child(arena)
	eq(Ending.still(arena, play.controller.state, false).done, true)
	play.arena.ending = null
	_free()


## Il mare rallenta, non accelera, anche se intanto muore un boss.
func test_the_sea_stops() -> void:
	var play := await _ended(false, 0, &"guardiano", false, 9)

	play._ending_at += 2.0
	var before := 1.0
	for i in 60 * 4:
		play.advance(FRAME_S)
		ok(play.arena.calm <= before and play.arena.calm >= 0.0, "%.2f dopo %.2f" % [play.arena.calm, before])
		before = play.arena.calm
	eq(before, 0.0)
	_free()


## Chi ha chiuso la partita esce, si ferma, e rientra: alla fine non c'è più.
func test_who_closed_the_last_round_goes_out() -> void:
	for hero in HEROES:
		var play := await _ended(true, 0, hero)
		var ending := _ending(play)
		ok(ending._hero.texture.resource_path.ends_with("scena_%s.png" % hero), hero)
		eq(ending._pits.size(), Ending.PIT_PLACES.size() if &"becchino" in play.controller.state.char_order else 0)
		eq(ending._hero.visible, false)
		ending.advance(Ending.GESTURE_S.x + 0.1)
		eq(ending._hero.visible, true)
		eq(ending._hero.position + Vector2(Ending.HERO_AXIS, ending._hero.texture.get_height()), Ending.STOP)
		eq(ending._hero.frame, Ending.Pose.GESTURE_A)
		ending.advance(Ending.FIRST_POSE_S)
		eq(ending._hero.frame, Ending.Pose.GESTURE_B)
		ending.advance(Ending.BACK_S.y - ending._t)
		eq(ending._hero.visible, false)
		_free()


## Le fosse si scoprono con la luce che si allarga: mentre il boss sta ancora morendo non se ne vede nessuna.
func test_the_pits_wait_for_the_light() -> void:
	var play := await _ended(true, 1, &"becchino")
	var ending: Ending = play.arena.ending
	eq([ending.kind, ending._pits.size()], [Ending.Kind.GLOW, Ending.PIT_PLACES.size()])
	eq(ending._pits.map(func(pit: Sprite2D) -> float: return pit.modulate.a).max(), 0.0, "prima della scena")
	ending.finish()
	eq(ending._pits.map(func(pit: Sprite2D) -> float: return pit.modulate.a).min(), 1.0, "alla fine")
	_free()


## Con l'aspetto nuovo esce vestito così, e solo chi lo porta.
func test_who_goes_out_wears_the_chosen_look() -> void:
	Looks.worn.assign([&"guardiano"])
	for hero: StringName in [&"guardiano", &"becchino"]:
		var play := await _ended(true, 0, hero)
		ok(_ending(play)._hero.texture.resource_path.ends_with(
				"scena_guardiano_nuovo.png" if hero == &"guardiano" else "scena_becchino.png"), hero)
		_free()
	Looks.worn.clear()


## I passi: il disegno sta sempre su un pixel intero, e non salta mai.
func test_the_walk_is_smooth() -> void:
	var play := await _ended(true)
	var ending := _ending(play)
	ending.advance(Ending.OUT_S.x)
	var before := ending._hero.position
	while ending._t < Ending.BACK_S.y - Ending.SHUT_S - FRAME_S:
		ending.advance(FRAME_S)
		var way := ending._hero.position - before
		eq(way, way.round())
		ok(ending._hero.position.distance_to(before) < 5.5, "%.2f" % ending._t)
		before = ending._hero.position
	_free()


func test_kinds() -> void:
	for expected: Array in [[0, &"won", Ending.Kind.DAWN], [0, &"lost", Ending.Kind.FALL], [1, &"won", Ending.Kind.GLOW],
			[1, &"lost", Ending.Kind.FALL], [Nights.total(), &"won", Ending.Kind.DAWN]]:
		var state := RunState.new_run(3, expected[0])
		state.phase = expected[1]
		eq(Ending.kind_of(state), expected[2])


func test_the_last_night_stops_halfway() -> void:
	var play := await _ended(true, Nights.total())
	var ending := _ending(play)
	var left: Array[StringName] = []
	play.left.connect(left.append)
	_run(play, Play.SCENE_AT_S + Ending.BACK_S.y + Play.HUD_S + 0.2)
	eq(left, [&"won"] as Array[StringName])
	eq([ending.done, ending.is_waiting()], [false, true])
	ending.finish()
	eq(ending.done, false, "saltando ci si ferma lì")
	ending.go_on()
	ending.advance(1.0)
	near(ending._t, Ending.BACK_S.y + Ending.SLOW)
	ending.finish()
	eq(ending.done, true)
	_free()


## Il campo rifatto dal resoconto è uguale a quello lasciato dalla partita.
func test_still_shows_the_end() -> void:
	for how: Array in [[true, 0], [false, 0], [true, 1]]:
		var play := await _ended(how[0], how[1])
		_ending(play).finish()
		var fog: ShaderMaterial = play.arena.fog.material
		var looks: Array = Ending.LOOKS.keys().map(func(look: String) -> float: return fog.get_shader_parameter(look))
		var again: Arena = load("res://view/arena.tscn").instantiate()
		_viewport.add_child(again)
		eq(Ending.LOOKS.keys().map(func(look: String) -> float: return fog.get_shader_parameter(look)),
				Ending.LOOKS.values(), "un campo nuovo comincia di notte e acceso")
		var ending := Ending.still(again, play.controller.state, false)
		eq(ending.done, true)
		ok(again.ending == ending)
		eq(Ending.LOOKS.keys().map(func(look: String) -> float: return fog.get_shader_parameter(look)), looks)
		# Si continua a guardarlo: non deve muoversi più niente della scena.
		again.advance(1.0)
		ending.advance(1.0)
		eq(ending.done, true)
		_free()


## Il giorno arriva piano e non torna mai indietro.
func test_the_day_comes_slowly() -> void:
	var play := await _ended(true)
	var fog: ShaderMaterial = play.arena.fog.material
	_run(play, Play.SCENE_AT_S)
	var before := 0.0
	for i in 60 * 5:
		play.advance(FRAME_S)
		var now: float = fog.get_shader_parameter("day")
		ok(now >= before and now - before < 0.06, "%.3f dopo %.3f" % [now, before])
		before = now
	eq(before, 1.0)
	_free()


## A notte vinta, in campagna, la luce passa la riva piano, senza tornare indietro e senza scatti, e non viene giorno.
func test_the_light_spreads_slowly() -> void:
	for gentle: bool in [false, true]:
		var play := await _ended(true, 1, &"guardiano", gentle)
		var fog: ShaderMaterial = play.arena.fog.material
		_run(play, Play.SCENE_AT_S)
		var before := 0.0
		var light: float = fog.get_shader_parameter("light_px")
		for i in 60 * 5:
			play.advance(FRAME_S)
			var now: float = fog.get_shader_parameter("spread")
			ok(now >= before and now - before < 0.02, "%.3f dopo %.3f" % [now, before])
			var light_now: float = fog.get_shader_parameter("light_px")
			ok(light_now >= light, "la luce non si stringe")
			eq(fog.get_shader_parameter("day"), 0.0)
			eq(fog.get_shader_parameter("burning"), 1.0, "il faro resta acceso")
			before = now
			light = light_now
		eq(before, 1.0)
		ok(light > Coast.CELLS * Coast.CELL_PX / 2.0, "oltre la riva più lontana: %.0f" % light)
		_free()


## I riflessi sull'acqua sono solo di quella fine: mai in gioco, né nelle altre due.
func test_the_sea_is_lit_only_then() -> void:
	for how: Array in [[true, 0], [false, 0], [true, Nights.total()]]:
		var play := await _ended(how[0], how[1])
		var fog: ShaderMaterial = play.arena.fog.material
		eq(fog.get_shader_parameter("spread"), 0.0, "appena finito di combattere")
		_ending(play).finish()
		_ending(play).go_on()
		_ending(play).finish()
		eq(fog.get_shader_parameter("spread"), 0.0)
		_free()


## Il boss che chiude la partita si guarda morire prima che la scena cominci.
func test_waits_for_the_boss() -> void:
	for boss: StringName in Db.ids(&"boss"):
		if not BossDeath.has(boss):
			continue
		var play := await _play(15)
		_ignite(play)
		_run(play, Play.START_S + 0.1)
		play.controller.combat.spawn(boss, 0.0, 5.0)
		_run(play, FRAME_S)
		play.controller.combat.enemies.clear()
		_win(play)
		_run(play, BossDeath.DURATIONS[boss] - 0.1)
		eq(play.get_node("%Bottom").modulate.a, 1.0, boss)
		eq(_ending(play)._t, 0.0, boss)
		_free()


func _ending(play: Play) -> Ending:
	return play.arena.ending


## Una partita appena finita; persa, con quattro nemici in campo.
func _ended(won: bool, night := 0, hero := &"guardiano", gentle := false, number := 0,
		with_boss := false) -> Play:
	var team: Array[StringName] = [&"becchino" if hero != &"becchino" else &"cerusico",
			&"veggente" if hero != &"veggente" else &"guardiano", hero]
	if night != 0:
		team = Nights.teams(night)[0]
	if number == 0:
		number = Nights.rounds(night) if won else 9
	var play := await _play_with(Play.debug_controller(number, team, night))
	play.arena.gentle = gentle
	_ignite(play)
	_run(play, Play.START_S + 0.1)
	var combat := play.controller.combat
	if won:
		_win(play)
	else:
		combat.enemies.clear()
		for i in 4:
			var e := combat.spawn(&"naufrago", i * TAU / 4.0 + 0.5, 2.0 + 2.0 * i)
			e.hp = 1e6
			e.stun_t = 100.0
		if with_boss:
			combat.spawn(play.controller.state.boss_order[0], 0.0, 6.0)
		play.controller.state.hp = 0.0
		while play.controller.state.phase == &"combat":
			_run(play, FRAME_S)
	eq(play.controller.state.phase, &"won" if won else &"lost")
	return play


func _press(play: Play) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	play.get_node("%Skip").gui_input.emit(event)
