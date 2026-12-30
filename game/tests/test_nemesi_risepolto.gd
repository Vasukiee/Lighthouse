extends TestCase
## Il Risepolto: ciò che fa, come si prende, come si perde. Le regole comuni a tutti i duelli stanno in test_duel_base.

const BUTTON := {kind = &"fossa", x = 0.0, y = 0.0}
const LONG_S := 240.0


func _duel(seed := 7, team: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]) -> Duel:
	var s := RunState.new_run(seed)
	s.char_order.assign(team)
	s.round = 5
	s.phase = &"combat"
	s.duel = &"risepolto"
	var d := Duel.create(s)
	while not d.is_open():
		d.step()
	return d


func _pose(d: Duel) -> StringName:
	return d.pose_of(d.main).pose


func _until(d: Duel, pose: StringName) -> bool:
	while not d.finished and d.t < LONG_S:
		if _pose(d) == pose:
			return true
		d.step()
	return false


## Senza la Fossa automatica, che gli farebbe cambiare strada.
func _by_hand(d: Duel) -> Duel:
	d.state.standing_order = {kind = &"fossa"}
	return d


func _wait(d: Duel, seconds: float) -> void:
	for i in roundi(seconds / Combat.TICK):
		d.step()


## Dove si muove la terra adesso.
func _ground(d: Duel) -> Vector2:
	return Vector2.from_angle(d.main.angle) * d.main.r


func _tap(d: Duel, at: Vector2) -> void:
	d.attacks.obey({kind = &"fossa", x = at.x, y = at.y})
	d.step()


## Cammina, scava, sparisce, si muove la terra e riesce più vicino.
func test_walks_digs_and_comes_out_closer() -> void:
	for seed in range(1, 9):
		var d := _by_hand(_duel(seed))
		var seen: Array[StringName] = [_pose(d)]
		ok(d.main.r > d.light, "parte dal buio")
		while _pose(d) != &"scava":
			d.step()
		var from := d.main.r
		while _pose(d) != &"cammina":
			d.step()
			if seen.back() != _pose(d):
				seen.append(_pose(d))
		eq(seen, [&"cammina", &"scava", &"sotto", &"terra", &"esce", &"cammina"] as Array[StringName])
		ok(d.main.r <= from - d.data.avanza_min_m + 0.05, "più vicino")


## La terra si muove per un secondo e mezzo proprio dove uscirà.
func test_ground_tells_where() -> void:
	var d := _by_hand(_duel())
	ok(_until(d, &"terra"))
	ok(d.is_right_moment())
	var at := _ground(d)
	var since := d.t
	ok(_until(d, &"esce"))
	near(d.t - since, d.data.terra_s, 0.051)
	eq(_ground(d), at)


## Sotto terra non si dice né dove uscirà né quando.
func test_no_secrets_underground() -> void:
	var d := _by_hand(_duel())
	ok(_until(d, &"scava"))
	var at := _ground(d)
	ok(_until(d, &"sotto"))
	eq(d.pose_of(d.main).length_s, 0.0)
	while _pose(d) == &"sotto":
		eq(_ground(d), at)
		d.step()


func test_fossa_catches_him_on_the_moving_ground() -> void:
	for by_button in [true, false]:
		var d := _by_hand(_duel())
		ok(_until(d, &"terra"))
		var before := d.main.hp
		_tap(d, Vector2.ZERO if by_button else _ground(d) + Vector2(2.0, 0.0))
		eq([_pose(d), d.successes, d.is_stuck(d.main)], [&"preso", 1, true])
		var since := d.t
		ok(_until(d, &"scava"))
		near(d.t - since, d.data.preso_s, 0.051)
		near((before - d.main.hp) / d.main.max_hp, 1.0 / d.data.momenti, 0.03, "un momento giusto intero")
		ok(_until(d, &"cammina"))
		ok(d.main.r > d.light - 0.1, "ricomincia da lontano")


## Troppo lontano dalla terra che si muove la Fossa si apre a vuoto, e si ricarica.
func test_fossa_must_be_near() -> void:
	var d := _by_hand(_duel())
	ok(_until(d, &"terra"))
	d.events.clear()
	_tap(d, _ground(d) + Vector2(d.data.fossa_raggio_m + 0.1, 0.0))
	eq([_pose(d), d.successes, d.attacks.fossa_ready()], [&"terra", 0, false])
	ok(d.events.any(func(e: Dictionary) -> bool: return e.type == &"fossa_empty"))
	_tap(d, _ground(d))
	eq(d.successes, 0, "ormai è scarica")


## Chi la chiede prima che la terra si muova la spreca.
func test_too_early_is_wasted() -> void:
	var d := _by_hand(_duel())
	ok(_until(d, &"sotto"))
	_tap(d, Vector2.ZERO)
	ok(_until(d, &"terra"))
	_tap(d, Vector2.ZERO)
	eq(d.successes, 0)


## Chi tocca di continuo il pulsante, senza guardare, non vince mai: ogni Fossa a vuoto si ricarica con calma.
func test_tapping_without_looking_loses() -> void:
	for seed in range(1, 9):
		var d := _duel(seed)
		while not d.finished and d.t < LONG_S:
			d.attacks.obey(BUTTON)
			d.step()
		eq(d.won, false, "seme %d" % seed)
	var d := _by_hand(_duel())
	_tap(d, Vector2.ZERO)
	_wait(d, d.data.fossa_vuota_s - 0.1)
	eq(d.attacks.fossa_ready(), false)
	_wait(d, 0.1)
	eq(d.attacks.fossa_ready(), true)


## Chi preme a ritmo fisso, o conta i secondi da quando cambia posa, non vince: bisogna guardare la terra.
func test_counting_seconds_does_not_win() -> void:
	for player: Array in [[&"", 4.8, 9.5], [&"", 4.8, 9.0], [&"", 4.8, 10.5], [&"sotto", 1.5, 0.0], [&"sotto", 3.2, 0.0],
			[&"cammina", 4.6, 0.0], [&"cammina", 5.4, 0.0], [&"", 5.4, 10.2]]:
		var won := 0
		for seed in range(1, 41):
			won += int(_counts(_duel(seed), player[0], player[1], player[2]))
		ok(won <= 6, "%s: %d vittorie su 40" % [player, won])


## Preme il pulsante `after` secondi da quando prende quella posa. Senza posa, dall'apertura degli occhi e poi ogni
## `every` secondi. Vero se vince.
func _counts(d: Duel, pose: StringName, after: float, every: float) -> bool:
	var due := after if pose == &"" else INF
	var was := &""
	while not d.finished and d.t < LONG_S:
		if _pose(d) != was:
			was = _pose(d)
			if was == pose:
				due = d.t + after
		if d.t >= due - Combat.EPSILON:
			d.attacks.obey(BUTTON)
			due = due + every if pose == &"" else INF
		d.step()
	return d.won


## Chi ha toccato per l'ultimo nemico del round, nel silenzio, trova carica la Fossa alla prima terra.
func test_a_tap_in_the_silence_keeps_the_first_occasion() -> void:
	var s := _duel().state
	var d := Duel.create(s)
	d.step()
	d.attacks.obey(BUTTON)
	while not d.is_open():
		d.step()
	ok(_until(d, &"terra"))
	_tap(d, Vector2.ZERO)
	eq(d.successes, 1)


## Una Fossa evitata si ricarica con calma, come una a vuoto.
func test_dodged_fossa_recharges_slowly() -> void:
	var d := _by_hand(_duel())
	while d.main.r > d.light:
		d.step()
	_tap(d, Vector2.ZERO)
	eq([_pose(d), d.successes], [&"scava", 0])
	_wait(d, d.data.fossa_vuota_s - 0.1)
	eq(d.attacks.fossa_ready(), false)
	_wait(d, 0.1)
	eq(d.attacks.fossa_ready(), true)


## Con Fossa luminosa chi è bloccato soffre di più, e la salute ne tiene conto: servono le stesse prese.
func test_same_catches_with_fossa_luminosa() -> void:
	var s := RunState.new_run(7)
	s.char_order.assign([&"becchino", &"guardiano", &"veggente"])
	s.round = 5
	s.phase = &"combat"
	s.duel = &"risepolto"
	s.cards.append(&"fossa_luminosa")
	ok(s.synergy_on(&"fossa_luminosa"))
	var d := _by_hand(Duel.create(s))
	while not d.is_open():
		d.step()
	ok(_until(d, &"terra"))
	var before := d.main.hp
	_tap(d, Vector2.ZERO)
	ok(_until(d, &"scava"))
	near((before - d.main.hp) / d.main.max_hp, 1.0 / d.data.momenti, 0.001)


## Ogni tanto, e solo ogni tanto, esce lontano: scava ancora, e c'è una seconda occasione.
func test_sometimes_a_short_trip() -> void:
	var short := 0
	const DUELS := 400
	for seed in range(1, DUELS + 1):
		var d := _by_hand(_duel(seed))
		ok(_until(d, &"terra"))
		if d.main.r > d.data.vicino_m:
			short += 1
			ok(d.main.r >= d.data.uscita_corta_m[0])
	near(float(short) / DUELS, _short_share(), 0.05)


func _short_share() -> float:
	return Db.nemesis(&"risepolto").corta


## Chi l'ha appena preso trova la Fossa pronta per la terra dopo, sempre.
func test_every_ground_is_an_occasion() -> void:
	for seed in range(1, 9):
		var d := _by_hand(_duel(seed))
		while _until(d, &"terra"):
			ok(d.attacks.fossa_ready())
			_tap(d, Vector2.ZERO)
			ok(d.finished or _pose(d) == &"preso")
			ok(d.t < LONG_S)
		eq([d.won, d.state.hp], [true, d.health_at_open], "senza un graffio")


func test_fossa_recharges_within_his_round() -> void:
	var d := _by_hand(_duel())
	ok(_until(d, &"terra"))
	_tap(d, Vector2.ZERO)
	_wait(d, d.data.fossa_ricarica_s - 0.1)
	eq(d.attacks.fossa_ready(), false)
	_wait(d, 0.1)
	eq(d.attacks.fossa_ready(), true)
	ok(_until(d, &"terra"))
	_tap(d, Vector2.ZERO)
	eq(d.successes, 2)


## In automatico scatta quando lo vede camminare, e lui va subito sotto.
func test_automatic_fossa_never_catches_him() -> void:
	for seed in range(1, 6):
		var d := _duel(seed)
		var dodged := false
		while not d.finished and d.t < LONG_S:
			d.events.clear()
			var was := _pose(d)
			d.step()
			if d.events.any(func(e: Dictionary) -> bool: return e.type == &"fossa"):
				ok(was in [&"esce", &"cammina"] and _pose(d) == &"scava", "appena lo vede in piedi")
				dodged = true
		eq([d.lost, d.successes, dodged], [true, 0, true])


## Se esce vicino va dritto al faro, alza le mani e poi colpisce: più forte se è già stato preso. Poi torna lontano.
func test_reaches_the_tower_and_strikes() -> void:
	for caught in [false, true]:
		var d := _by_hand(_duel())
		if caught:
			ok(_until(d, &"terra"))
			_tap(d, Vector2.ZERO)
		ok(_until(d, &"colpisce"))
		near(d.main.r, d.data.braccio_m)
		ok(d.events.any(func(e: Dictionary) -> bool: return e.type == &"strike_ready"))
		var before := d.state.hp
		_wait(d, d.data.carica_s - 0.05)
		eq(d.state.hp, before, "prima si vede arrivare")
		_wait(d, 0.05)
		near(before - d.state.hp, (d.data.colpo if caught else d.data.colpo_prima) * d.health_at_open, 0.001)
		ok(_until(d, &"cammina"))
		ok(d.main.r > d.light - 0.1)


## Fuori dal momento giusto ne resta poco, e sotto terra niente.
func test_damage_only_when_stuck() -> void:
	var d := _by_hand(_duel())
	eq(d.share(d.main), Db.duel_rules().fuori_momento)
	for pose: StringName in [&"sotto", &"terra"]:
		ok(_until(d, pose))
		var before := d.main.hp
		while true:
			d.step()
			if _pose(d) != pose:
				break
			eq(d.main.hp, before, pose)


func test_never_a_target_in_the_dark() -> void:
	var d := _by_hand(_duel())
	while not d.finished and d.t < LONG_S:
		if d.main.r > d.light:
			eq(d.attacks.targets().size(), 0)
		d.step()


func test_every_pose_and_same_orders_same_duel() -> void:
	var first := _played()
	eq(first, _played())
	for pose: StringName in [&"cammina", &"scava", &"sotto", &"terra", &"esce", &"preso", &"colpisce"]:
		ok(first.poses.has(pose), pose)
	eq(first.won, true)


## Un'occasione sì e tutte le altre pure, tranne la prima.
func _played() -> Dictionary:
	var d := _by_hand(_duel(11))
	var poses := {_pose(d): 1}
	var was := &""
	var grounds := 0
	while not d.finished and d.t < LONG_S:
		if _pose(d) == &"terra" and was != &"terra":
			grounds += 1
			if grounds > 2:
				d.attacks.obey(BUTTON)
		was = _pose(d)
		d.step()
		poses[_pose(d)] = poses.get(_pose(d), 0) + 1
	return {won = d.won, t = d.t, hp = d.main.hp, tower = d.state.hp, poses = poses, events = d.events.size()}


## Con il danno più basso che esista la salute resta un numero sensato.
func test_smallest_damage() -> void:
	Db.override("personaggi.becchino.danno", 0.0)
	var d := _duel()
	ok(is_finite(d.main.max_hp) and d.main.max_hp >= 1.0)
	_wait(d, 20.0)
	ok(is_finite(d.main.hp / d.main.max_hp))
	Db.reset()
