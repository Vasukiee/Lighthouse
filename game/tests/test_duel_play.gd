extends PlayCase
## Il duello nella schermata di gioco: il silenzio, il nome, i suggerimenti, la velocità, gli ordini, la fine e la ripresa.

const TEAMS := {
	&"risepolto": [&"becchino", &"veggente", &"guardiano"], &"riflessa": [&"veggente", &"becchino", &"guardiano"],
	&"lungo": [&"guardiano", &"becchino", &"veggente"], &"scucito": [&"cerusico", &"becchino", &"veggente"],
	&"sfuggita": [&"pescatore", &"becchino", &"veggente"],
}
const SMALL := Vector2i(360, 640)


class SpyMusic extends Music:
	var themes := []

	func start_theme(number: int, nemesis: StringName) -> void:
		super(number, nemesis)
		themes.append([number, nemesis])


class SpySfx extends Sfx:
	var started: Array[StringName] = []
	var vibrations := 0

	func _init() -> void:
		vibrate = func(_ms: int) -> void: vibrations += 1

	func play(id: StringName, _pan := 0.0, _db := 0.0, _pitch := 1.0) -> void:
		started.append(id)


var _music: SpyMusic
var _spy: SpySfx


func _controller(id: StringName, number := 5) -> RunController:
	var team: Array[StringName] = []
	team.assign(TEAMS[id])
	# Combatte sempre il suo eroe, a qualunque round.
	@warning_ignore("integer_division")
	var place := (number - 1) / 5
	team.erase(team[0])
	team.insert(place, Db.nemesis(id).eroe)
	var c := Play.debug_controller(number, team)
	c.state.nemeses.rolls = [0.0, 0.0, 0.0]
	return c


func _show(c: RunController, canvas := CANVASES[1], speed := 1) -> Play:
	_open_viewport(canvas)
	_spy = SpySfx.new()
	_viewport.add_child(_spy)
	_music = SpyMusic.new()
	_music.sfx = _spy
	_viewport.add_child(_music)
	await (Engine.get_main_loop() as SceneTree).process_frame
	_music.set_process(false)
	_music.follow(c.state)
	var play: Play = load("res://ui/play.tscn").instantiate()
	play.controller = c
	play.sfx = _spy
	play.music = _music
	play.ticker.speed = speed
	_viewport.add_child(play)
	await _settle()
	play.set_process(false)
	return play


## Il duello appena cominciato, senza giocare il round.
func _duel(id: StringName, canvas := CANVASES[1], speed := 1) -> Play:
	var c := _controller(id)
	c.skip_to_duel()
	var play := await _show(c, canvas, speed)
	_run(play, Play.START_S + 0.1)
	return play


func _open_eyes(play: Play) -> void:
	for i in 400:
		if (play.controller.combat as Duel).is_open():
			return
		play.advance(FRAME_S)
	ok(false, "gli occhi non si aprono")


## La Nemesi muore, o cade il faro, al passo dopo.
func _finish(play: Play, victory: bool) -> void:
	var duel: Duel = play.controller.combat
	if victory:
		duel.damage(duel.main, 1e12, duel.state.active())
	else:
		duel.state.hp = 0.0
	_run(play, 0.1)


func _harmless(id: StringName) -> void:
	Db.override("nemesi.%s.momenti" % id, 1e9)
	for field: String in ["colpo", "colpo_prima", "frusta"]:
		if field in Db.nemesis(id):
			Db.override("nemesi.%s.%s" % [id, field], 0.0)


func _name(id: StringName) -> String:
	return Db.text("nemesi.%s.nome" % id)


func _all_texts(play: Play) -> String:
	return "\n".join(play.find_children("*", "Control", true, false) \
			.filter(func(c: Control) -> bool: return c is Label or c is Button) \
			.map(func(c: Control) -> String: return c.text))


## Dal round al duello: nessuna scritta di fine round, tre secondi di niente, poi il nome, il tema e una vibrazione.
func test_from_the_round_to_the_name() -> void:
	var c := _controller(&"risepolto")
	var play := await _show(c, CANVASES[1], 4)
	_ignite(play)
	_run(play, Play.START_S + 0.2)
	_spy.started.clear()
	play.notice.waiting.append(&"alba")
	c.combat.enemies.clear()
	_win(play)
	ok(c.combat is Duel, "è cominciato il duello")
	eq([play.ticker.speed, play.chosen_speed()], [1, 4])
	eq(_music.mode, Music.Mode.SILENCE)
	eq(play._moment, Play.Moment.FIGHT)
	for i in 160:
		play.advance(FRAME_S)
		var texts := _all_texts(play)
		if i == 0 or i == 159:
			for word: String in [_name(&"risepolto"), "superato", "Round 5\n"]:
				ok(word not in texts.replace("Round 5 di", ""), "si legge %s" % word)
	ok(not (c.combat as Duel).is_open(), "ancora silenzio")
	eq([_spy.started, _spy.vibrations, _music.themes], [[] as Array[StringName], 0, []])
	eq(play.notice.visible, false, "l'avviso aspetta")
	_open_eyes(play)
	_run(play, 0.1)
	eq(play.get_node("%Banner").text, _name(&"risepolto"))
	eq(_spy.started, [&"nemesi/verso_risepolto"] as Array[StringName])
	eq(_spy.vibrations, 1)
	eq(_music.themes.size(), 1)
	ok(_music.is_theme_on())
	_run(play, Play.NAME_S)
	eq(play.get_node("%Banner").text, "")
	eq(play.get_node("%Speed4").visible, false)
	eq(play.get_node("%Speed2").visible, true)
	_free()


## Finché gli occhi sono chiusi i comandi rispondono come in un round qualunque, e la pausa non dice niente.
func test_the_silence_tells_nothing() -> void:
	for id: StringName in TEAMS:
		var play := await _duel(id)
		play.controller.state.artifact = &"campana"
		play.arena.upgrades.show_levels(play.controller.state.upgrades)
		play._tap_field(Vector2(40, 0))
		play._ask_fossa(Vector2.ZERO)
		play._tap_artifact()
		_run(play, 0.2)
		eq(play.arena.effects._marks.size(), 0, "nessun segno")
		play.pause()
		var texts := _all_texts(play)
		for word: String in [_name(id), Db.text("nemesi.%s.suggerimento" % id), Db.text("ordini.fossa.vuota")]:
			ok(word not in texts, "%s: si legge già %s" % [id, word])
		eq(play.get_node("%PauseHints").visible, false)
		eq(play.controller.has_order(), false, id)
		_free()


## Sei secondi veri, anche a ×2, senza prendere i tocchi. In pausa si rileggono.
func test_hints() -> void:
	for id: StringName in TEAMS:
		_harmless(id)
		for speed in 2:
			var play := await _duel(id)
			_open_eyes(play)
			var hint: Label = play.get_node("%DuelHint")
			play.get_node("%%Speed%d" % (speed + 1)).pressed.emit()
			eq(play.ticker.speed, speed + 1)
			_run(play, 0.5)
			eq(hint.visible, false)
			_run(play, 3.0 / (speed + 1) - 0.3)
			eq([hint.visible, hint.text], [true, Db.text("nemesi.%s.suggerimento" % id)], id)
			eq(hint.mouse_filter, Control.MOUSE_FILTER_IGNORE)
			_run(play, 5.5)
			eq(hint.visible, true, "%s: ancora a ×%d" % [id, speed + 1])
			_run(play, 0.6)
			eq(hint.visible, false)
			play.pause()
			eq(play.get_node("%PauseHints").text, Db.text("nemesi.%s.suggerimento" % id))
			play._resume()
			_run(play, (20.5 - play.controller.combat.t) / (speed + 1))
			if (play.controller.combat as Duel).successes == 0:
				eq([hint.visible, hint.text], [true, Db.text("nemesi.%s.suggerimento.chiaro" % id)], id)
				play.pause()
				eq(play.get_node("%PauseHints").text.split("\n").size(), 2)
			_free()
		Db.reset()


## Vinto: i suoi testi, l'aspetto nuovo, la velocità di prima e l'avviso rimasto. La musica riprende con le carte.
func test_the_end_won() -> void:
	for id: StringName in TEAMS:
		var play := await _duel(id, SMALL, 2)
		play.notice.waiting.append(&"alba")
		_open_eyes(play)
		_run(play, 0.3)
		eq(play.notice.visible, false)
		_finish(play, true)
		eq(play._moment, Play.Moment.END)
		eq(play.get_node("%Banner").text, _name(id))
		ok(StringName("nemesi/morte_" + id) in _spy.started, "il verso della morte")
		eq(_music.is_theme_on(), false)
		_run(play, 1.0)
		ok(play.notice.visible, "l'avviso si legge adesso")
		eq(play.arena.deaths_left_s() > 0.0, true, "la si guarda morire")
		_run(play, play._verdict_at - play._moment_t + 0.1)
		eq(play.get_node("%Banner").text, Db.text("nemesi.vinto"))
		ok("Round 5 superato" in play.get_node("%Detail").text)
		ok("+10 Occhi" in play.get_node("%Detail").text)
		ok("aspetto nuovo" in play.get_node("%Detail").text)
		await _settle()
		_check_width(play, id)
		_check_controls(play.get_node("%BannerBox"), Rect2(Vector2.ZERO, SMALL), id)
		eq(play.chosen_speed(), 2)
		_free()


## Perso: il round è superato lo stesso, e all'ultimo la partita è vinta, ma prima si legge com'è andata.
func test_the_end_lost() -> void:
	for number: int in [5, 15]:
		var c := _controller(&"lungo", number)
		c.skip_to_duel()
		var play := await _show(c)
		var phases := []
		play.left.connect(func(phase: StringName) -> void: phases.append(phase))
		_run(play, Play.START_S + 0.1)
		_open_eyes(play)
		_run(play, 2.5)
		_finish(play, false)
		ok(play._verdict_at > Play.DUEL_END_S, "prima se ne va")
		var health := play._hud.get_node("%Bar") as ProgressBar
		eq(health.value, 0.0, "il faro è a zero")
		_run(play, play._verdict_at)
		near(health.value, c.state.hp, 0.01)
		eq(play.get_node("%Banner").text, Db.text("nemesi.perso"))
		ok("Round %d superato" % number in play.get_node("%Detail").text)
		ok("aspetto" not in play.get_node("%Detail").text)
		ok(&"sconfitta" not in _spy.started)
		await _settle()
		_check_width(play, "perso")
		_check_controls(play.get_node("%BannerBox"), Rect2(Vector2.ZERO, CANVASES[1]), "perso")
		if number == 15:
			eq(c.state.phase, &"won")
			_run(play, Play.END_S)
			ok(play._ending != null, "poi la scena della vittoria")
			ok(&"vittoria" in _spy.started)
		else:
			_run(play, Play.END_S + 0.1)
			eq(phases, [&"card"])
		_free()


## Finito il duello a metà blocco si torna alla preparazione con tutto com'era.
func test_back_to_before() -> void:
	var c := _controller(&"risepolto", 3)
	c.skip_to_duel()
	var play := await _show(c, CANVASES[1], 4)
	_run(play, Play.START_S + 0.1)
	eq(play.ticker.speed, 1)
	_open_eyes(play)
	_finish(play, true)
	_run(play, play._verdict_at + Play.END_S + 0.5)
	eq(c.state.phase, &"prep")
	eq([play.ticker.speed, play.get_node("%Speed4").visible, play.get_node("%Speed4").button_pressed], [4, true, true])
	eq(_music.mode, Music.Mode.MUSIC)
	_free()


## Ripreso a occhi aperti: subito il tema, niente verso e niente campana. Nome e suggerimento secondo il momento.
func test_resumed_in_the_middle() -> void:
	for id: StringName in TEAMS:
		_harmless(id)
		for at: float in [0.5, 4.0, 12.0]:
			var c := _controller(id)
			c.skip_to_duel()
			while c.combat.t < at:
				c.combat.step()
			c.combat.events.clear()
			var play := await _show(c, CANVASES[1], 4)
			eq(play.ticker.speed, 1)
			eq(_music.themes.size(), 1)
			_run(play, 0.1)
			eq(play.get_node("%Banner").text, _name(id) if at < Play.NAME_S else "")
			eq(_spy.started, [] as Array[StringName])
			_run(play, Play.START_S + 0.1)
			eq(play.get_node("%DuelHint").visible, at == 4.0)
			_free()
		Db.reset()


## Nel duello la Fossa non dice "nessuno": si apre dove si muove la terra, e a vuoto dice che non ha preso.
func test_the_fossa() -> void:
	_harmless(&"risepolto")
	var play := await _duel(&"risepolto")
	_open_eyes(play)
	var duel: Duel = play.controller.combat
	var note: Label = play.get_node("%Panel").get_node("%Commands").get_node("%FossaNote")
	for i in 6000:
		if duel.pose_of(duel.main).pose == &"terra" and duel.attacks.fossa_ready():
			break
		play.advance(FRAME_S)
	eq(duel.pose_of(duel.main).pose, &"terra")
	play._panel.fossa_requested.emit()
	ok(note.text != Db.text("ordini.fossa.nessuno"), note.text)
	_run(play, 0.6)
	eq(duel.pose_of(duel.main).pose, &"preso")
	for i in 6000:
		if duel.pose_of(duel.main).pose == &"sotto" and duel.attacks.fossa_ready():
			break
		play.advance(FRAME_S)
	play._panel.fossa_requested.emit()
	_run(play, 0.1)
	eq(note.text, Db.text("ordini.fossa.vuota"))
	play._panel.fossa_requested.emit()
	_run(play, 0.1)
	eq(note.text, Db.text("ordini.fossa.vuota"), "il secondo tocco è lo stesso")
	_free()
	Db.reset()


## Con la Sfuggita il pulsante dell'amo molla la lenza, e la riga dice sempre com'è. Mai che sta per dare uno strappo.
func test_the_line() -> void:
	_harmless(&"sfuggita")
	var play := await _duel(&"sfuggita")
	_open_eyes(play)
	var duel: Duel = play.controller.combat
	var row := play.get_node("%Panel").get_node("%Commands")
	var title: Label = row.get_node("%FossaTitle")
	eq([title.text, row.get_node("%Auto").visible], [Db.text("ordini.lenza.attesa"), false])
	var wait := func(pose: StringName) -> void:
		for i in 3000:
			if duel.pose_of(duel.main).pose == pose:
				break
			play.advance(FRAME_S)
		eq(duel.pose_of(duel.main).pose, pose)
	wait.call(&"tirata")
	_run(play, 0.1)
	eq(title.text, Db.text("ordini.lenza.tesa"))
	wait.call(&"trema")
	_run(play, 0.1)
	eq(title.text, Db.text("ordini.lenza.tesa"), "non lo dice")
	ok(&"nemesi/lenza_trema" in _spy.started)
	play._panel.fossa_requested.emit()
	_run(play, 0.1)
	eq([title.text, row.get_node("%Auto").visible], [Db.text("ordini.lenza.molle"), false])
	ok(&"nemesi/lenza_corre" in _spy.started)
	wait.call(&"strappa")
	_run(play, 0.5)
	ok(duel.pose_of(duel.main).pose in [&"tirata", &"secca"], "ha strappato a vuoto")
	eq(&"nemesi/lenza_spezzata" in _spy.started, false)
	wait.call(&"corre")
	_run(play, 0.1)
	ok(&"nemesi/lenza_spezzata" in _spy.started)
	eq(title.text, Db.text("ordini.lenza.attesa"))
	_free()
	Db.reset()


## La lenza si molla toccando il campo dovunque, su una finestra larga anche lontano dal centro.
func test_the_line_from_the_whole_field() -> void:
	for canvas: Vector2i in [Vector2i(1280, 720), SMALL]:
		for part: float in [0.03, 0.3, 0.5, 0.7, 0.97]:
			_harmless(&"sfuggita")
			var play := await _duel(&"sfuggita", canvas)
			_open_eyes(play)
			var duel: Duel = play.controller.combat
			for i in 3000:
				if duel.line() == Sfuggita.TAUT:
					break
				play.advance(FRAME_S)
			_tap(Vector2(canvas.x * part, play.arena.global_position.y + 30.0))
			_run(play, 0.1)
			eq(duel.line(), Sfuggita.LOOSE, "%s, %.2f" % [canvas, part])
			_free()
	Db.reset()


## A occhi aperti il dito vicino al corpo prende il corpo, anche se un pezzo è più vicino.
func test_the_body_comes_first() -> void:
	_harmless(&"scucito")
	var play := await _duel(&"scucito")
	_open_eyes(play)
	var duel: Duel = play.controller.combat
	for i in 6000:
		if duel.preferred_target() != null and duel.enemies.size() > 1:
			break
		play.advance(FRAME_S)
	eq(duel.preferred_target(), duel.main)
	var body := play.arena.views[duel.main.uid].position
	eq(play._enemy_near(body + Vector2(40, 0)), duel.main)
	for e in duel.enemies:
		if e != duel.main:
			play.arena.views[e.uid].position = body + Vector2(20, 0)
	eq(play._enemy_near(body + Vector2(20, 0)), duel.main)
	_free()
	Db.reset()


## Il Lungo che arriva non si prende toccando il faro, e un dito accanto a lui punta dov'è il dito.
func test_the_beam_goes_where_the_finger_is() -> void:
	_harmless(&"lungo")
	var play := await _duel(&"lungo")
	_open_eyes(play)
	var duel: Duel = play.controller.combat
	var view := play.arena.views[duel.main.uid]
	for metres: float in [2.8, 3.4, 4.0]:
		view.position = Vector2(metres * Arena.PX_PER_M, 0)
		eq(play._enemy_near(Vector2.ZERO), null, "a %s m" % metres)
	_tap(play.arena.global_position)
	eq(play.controller.has_order(), false, "sul faro non è un ordine")
	view.position = Vector2(80, 0)
	play._tap_field(Vector2(80, 40))
	near(duel.state.standing_order.angle, Vector2(80, 40).angle(), 0.001)
	_free()
	Db.reset()


## La testa di una figura è lontana dal suo mezzo. Il corpo chiuso dello Scucito invece non ruba i tocchi.
func test_how_far_a_finger_reaches() -> void:
	for id: StringName in [&"riflessa", &"scucito"]:
		var play := await _duel(id)
		_open_eyes(play)
		var duel: Duel = play.controller.combat
		# Appena arrivate le figure non si possono ancora fissare.
		for i in 600:
			if duel.attacks.can_hit(duel.main):
				break
			play.advance(FRAME_S)
		var at := Vector2(80, 0)
		for e in duel.enemies:
			play.arena.views[e.uid].position = at if e == duel.main else Vector2(-300, 0)
		eq(play._enemy_near(at + Vector2(0, -40)), duel.main if id == &"riflessa" else null, id)
		_free()


func test_artifacts_say_they_do_not_serve() -> void:
	for id: StringName in Db.ids(&"artefatti"):
		var c := _controller(&"lungo")
		c.state.artifact = id
		c.skip_to_duel()
		var play := await _show(c)
		_run(play, Play.START_S + 0.1)
		_open_eyes(play)
		play._tap_artifact()
		var text: String = play.get_node("%Panel").get_node("%Commands").get_node("%Hint").text
		var why := Db.text("artefatti.catrame.inutile" if id == &"catrame" else "nemesi.artefatto")
		ok(why.substr(1) in text, "%s: %s" % [id, text])
		eq(c.combat.artifact_used, false)
		_free()


## Tutto sta nello schermo più piccolo, anche la pausa con i due suggerimenti e la riga degli ordini.
func test_layout() -> void:
	for id: StringName in TEAMS:
		_harmless(id)
		for canvas: Vector2i in [SMALL, CANVASES[1], CANVASES[2]]:
			var c := _controller(id)
			c.state.artifact = &"campana"
			c.skip_to_duel()
			while c.combat.t < 20.5:
				c.combat.step()
			c.combat.events.clear()
			var play := await _show(c, canvas)
			_run(play, Play.START_S + 0.2)
			play._say_name()
			for order: Dictionary in [{}, {kind = &"target", uid = c.combat.main.uid}, {kind = &"direction", angle = 1.0},
					{kind = &"amo", uid = 0}]:
				if not order.is_empty():
					play._give_order(order)
				await _settle()
				_check_width(play, id)
				_check_controls(play.get_node("%Safe"), Rect2(Vector2.ZERO, canvas), "%s %s" % [id, canvas])
			play.pause()
			await _settle()
			_check_controls(play.get_node("%Pause"), Rect2(Vector2.ZERO, canvas), "pausa %s %s" % [id, canvas])
			_free()
		Db.reset()
