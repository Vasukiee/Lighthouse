extends FlowCase
## I duelli nell'app intera, con tocchi veri: ogni Nemesi vinta e persa a ogni blocco, chiudendo l'app nel mezzo.

const TEAM: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]


func test_risepolto() -> void:
	await _all_ends(&"risepolto")


func test_riflessa() -> void:
	await _all_ends(&"riflessa")


func test_lungo() -> void:
	await _all_ends(&"lungo")


func test_scucito() -> void:
	await _all_ends(&"scucito")


func test_sfuggita() -> void:
	await _all_ends(&"sfuggita")


func _all_ends(id: StringName) -> void:
	_hide_texts = true
	for number: int in [5, 10, 15]:
		for victory: bool in [true, false]:
			await _play_one(id, number, victory, "%s %d %s" % [id, number, "vinta" if victory else "persa"])


func _play() -> Play:
	return _main.screen as Play


func _duel() -> Duel:
	return _main.controller.combat as Duel


## Dal round al duello, fino alla schermata dopo.
func _play_one(id: StringName, number: int, victory: bool, label: String) -> void:
	# Ogni volta un profilo nuovo.
	for file in DirAccess.get_files_at(temp_dir()):
		DirAccess.remove_absolute(temp_dir().path_join(file))
	await _open()
	await _to_first_preparation()
	var s := _main.controller.state
	var hero: StringName = Db.nemesis(id).eroe
	var team: Array[StringName] = TEAM.duplicate()
	team.erase(hero)
	@warning_ignore("integer_division")
	team.insert((number - 1) / 5, hero)
	s.char_order = team.slice(0, 3)
	s.char_card = &""
	# Chi è uscito dalla squadra si porta via le sue carte.
	s.stats.cards_taken.clear()
	s.seen_cards.clear()
	s.lose_hero_upgrades()
	s.round = number
	s.nemeses.rolls = [0.0, 0.0, 0.0]
	eq(s.active(), hero, label)
	_play().show_phase()
	await _ready_to_tap()
	await _tap_on(_play().get_node("%Panel").get_node("%Ignite"))
	_frames(Play.START_S + 0.2)
	_main.controller.combat.enemies.clear()
	_main.controller.combat.finished = true
	_main.controller.combat.won = true
	_frames(0.1)
	ok(_duel() != null, label + ": comincia")
	eq(_main.music.mode, Music.Mode.SILENCE)
	# Chiusa nel silenzio, e poi a occhi aperti.
	await _reopen_and_continue()
	eq(_duel().is_open(), false)
	_until(func() -> bool: return _duel().is_open())
	_frames(1.0)
	eq(_play().get_node("%Banner").text, Db.text("nemesi.%s.nome" % id), label)
	_frames(1.5)
	_touch_her(id, label)
	_frames(0.2)
	var tick := _duel().tick
	_play().pause()
	await _reopen_and_continue()
	ok(_duel() != null and _duel().is_open() and _duel().tick == tick, label + ": ripreso da dov'era")
	ok(_main.music.is_theme_on(), "il tema riprende")
	_frames(Play.START_S + 0.3)
	_touch_her(id, label)
	_frames(0.3)
	var play := _play()
	if victory:
		_duel().damage(_duel().main, 1e12, hero)
	else:
		_duel().state.hp = 0.0
	_frames(0.1)
	eq(play._moment, Play.Moment.END, label)
	var hold := play._verdict_at
	ok(hold >= play.arena.deaths_left_s(), "la si guarda andare via")
	var light: float = Db.duel_rules().luce_m * Arena.PX_PER_M
	_frames(0.2)
	if victory:
		near(_light(play), light, 0.01, "la luce resta com'è")
	_frames(hold)
	eq(play.get_node("%Banner").text, Db.text("nemesi.vinto" if victory else "nemesi.perso"), label)
	near(_light(play), light, 0.5, "la luce è di nuovo piena")
	eq(play.arena._leaving.size(), 0)
	var known: Dictionary = _main.store.profile().nemesi
	eq([known.met, known.beaten, known.rematch], [[id], [id] if victory else [], [] if victory else [id]], label)
	if number < 15:
		_frames(Play.END_S + 0.2)
		ok(_main.screen is CardsScreen, label)
		eq(_main.music.mode, Music.Mode.MUSIC)
	else:
		eq(_main.controller.state.phase, &"won", label)
		_frames(Play.END_S + 0.2)
		ok(play._ending != null, "la scena finale")
		for i in 3000:
			if not _main.screen is Play:
				break
			_play().advance(FRAME_S)
		ok(_main.screen is ResultScreen, label)
	await _close()


func _light(play: Play) -> float:
	return play.arena.fog.material.get_shader_parameter("light_px")


func _frames(seconds: float) -> void:
	for i in ceili(seconds / FRAME_S):
		if not _main.screen is Play:
			return
		_play().advance(FRAME_S)


func _until(condition: Callable) -> void:
	for i in 3000:
		if condition.call():
			return
		_play().advance(FRAME_S)
	ok(false, "non succede")


## Un tocco dov'è lei, o il pulsante della Fossa: l'ordine arriva.
func _touch_her(id: StringName, label: String) -> void:
	var play := _play()
	if id == &"sfuggita":
		# Un tocco dovunque molla la lenza, e non resta un ordine.
		_until(func() -> bool: return _duel().line() == Sfuggita.TAUT)
		_tap(play.arena.global_position + Vector2(20, 70))
		_frames(0.1)
		eq([_duel().line(), _main.controller.has_order()], [Sfuggita.LOOSE, false], label)
		return
	if id == &"risepolto":
		_tap(play.get_node("%Panel").get_node("%Commands").get_node("%Fossa").get_global_rect().get_center())
	else:
		_until(func() -> bool: return _duel().attacks.can_hit(_duel().main))
		_tap(play.arena.global_position + play.arena.views[_duel().main.uid].position)
	eq(_main.controller.has_order(), true, label + ": il tocco è un ordine")
