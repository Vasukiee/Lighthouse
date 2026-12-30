extends TestCase
## Il Lungo, Nemesi del Guardiano: gira finché il raggio lo guarda, si mette in fila quando guarda altrove.

const TEAM: Array[StringName] = [&"guardiano", &"becchino", &"veggente"]
## Più di quanto aspetti mai, con il giro di frusta in mezzo e il tempo di raccogliersi.
const LONG_S := 8.0


func _state(run_seed := 7) -> RunState:
	var s := RunState.new_run(run_seed)
	s.char_order.assign(TEAM)
	s.round = 5
	s.phase = &"combat"
	s.duel = &"lungo"
	return s


func _open(s := _state()) -> Lungo:
	var d := Duel.create(s) as Lungo
	while not d.is_open():
		d.step()
	return d


func _pose(d: Lungo) -> StringName:
	return d.pose_of(d.main).pose


func _point(d: Lungo, angle: float) -> void:
	d.attacks.obey({kind = &"direction", angle = angle})


## Fa passi finché `done` è vera, al massimo per `most_s` secondi.
func _until(d: Lungo, done: Callable, most_s := LONG_S) -> bool:
	for i in roundi(most_s / Combat.TICK):
		if done.call():
			return true
		if d.finished:
			return false
		d.step()
	return done.call()


## Guarda sempre dalla parte opposta finché non è in fila.
func _line_up(d: Lungo) -> bool:
	return _until(d, func() -> bool:
		if _pose(d) == &"gira":
			_point(d, d.main.angle + PI)
		return _pose(d) == &"fila", 12.0)


func _types(d: Lungo) -> Array:
	return d.events.map(func(e: Dictionary) -> StringName: return e.type)


## Finché il raggio lo segue gira al bordo della luce e frusta, e non si avvicina mai.
func test_followed_it_only_circles() -> void:
	var d := _open()
	var edge := d.main.r
	var from := d.main.angle
	for i in roundi(10.0 / Combat.TICK):
		d.step()
		if d.main.r != edge or _pose(d) != &"gira":
			ok(false, "si è avvicinato")
			return
	ok(absf(d.main.angle - from) > 1.0, "gira")
	ok(edge > 0.8 * d.light and edge <= d.light, "ai bordi della luce")
	ok(_types(d).count(&"tower_hit") >= 2, "frusta")
	eq(d.successes, 0)


## Lasciato solo, l'eroe perde.
func test_auto_loses() -> void:
	var d := _open()
	ok(_until(d, func() -> bool: return d.finished, 200.0))
	eq([d.lost, d.successes], [true, 0])


## Prima di ogni frustata c'è un avviso, sempre lungo uguale.
func test_whip_is_announced() -> void:
	var d := _open()
	var announced := -1.0
	var hits := 0
	for i in roundi(15.0 / Combat.TICK):
		d.events.clear()
		d.step()
		if &"whip" in _types(d):
			announced = d.t
		if &"tower_hit" in _types(d):
			hits += 1
			near(d.t - announced, d.data.frusta_avviso_s, Combat.TICK + 0.001)
			near(d.events.filter(func(e: Dictionary) -> bool: return e.type == &"tower_hit")[0].amount,
					d.data.frusta * d.health_at_open)
	ok(hits > 2)


## Guardando altrove si raccoglie, si mette in fila e viene dritto, senza più cambiare lato.
func test_unwatched_it_lines_up() -> void:
	var d := _open()
	_point(d, d.main.angle + PI)
	ok(_line_up(d))
	eq(d.pose_of(d.main).spread, 0.0, "se ne vede uno solo")
	var side := d.main.angle
	var before := d.main.r
	_until(d, func() -> bool: return _pose(d) == &"colpisce")
	eq(d.main.angle, side)
	ok(d.main.r < before and is_equal_approx(d.main.r, d.data.arrivo_m), "è arrivato al faro")


## Guardarlo mentre si raccoglie lo rimanda a girare: bisogna aspettare di vederne uno solo.
func test_too_early() -> void:
	var d := _open()
	_point(d, d.main.angle + PI)
	ok(_until(d, func() -> bool: return d.is_gathering()))
	_point(d, d.main.angle)
	d.step()
	eq([d.is_gathering(), _pose(d), d.main.r], [false, &"gira", d.data.giro * d.light])
	ok(&"scatter" in _types(d))


## Un attimo di anticipo si perdona: quando è quasi in fila ha già deciso.
func test_a_little_early_is_fine() -> void:
	var d := _open()
	_point(d, d.main.angle + PI)
	ok(_until(d, func() -> bool: return d.is_gathering()))
	for i in ceili((d.data.raccoglie_s - d.data.anticipo_s) / Combat.TICK) + 1:
		_point(d, d.main.angle + PI)
		d.step()
	_point(d, d.main.angle)
	ok(_until(d, func() -> bool: return _pose(d) == &"fila", 0.5))
	eq(_types(d).count(&"scatter"), 0)


## In fila, guardarlo non lo ferma: lo attraversa il primo colpo, e torna indietro.
func test_hit_in_line() -> void:
	var d := _open()
	ok(_line_up(d))
	_point(d, d.main.angle)
	var before := d.main.hp
	var health := d.state.hp
	ok(_until(d, func() -> bool: return d.successes == 1, 1.5))
	eq(_pose(d), &"trapassato")
	near(before - d.main.hp, d.data.in_fila * d.reference_hit())
	var close := d.main.r
	_until(d, func() -> bool: return _pose(d) == &"gira")
	ok(d.main.r > close, "torna indietro")
	_until(d, func() -> bool: return d.main.r == d.data.giro * d.light, 3.0)
	eq(d.main.r, d.data.giro * d.light)
	eq(d.state.hp, health, "il colpo non è arrivato")


## Fuori dal momento giusto un colpo toglie poco.
func test_little_while_circling() -> void:
	var d := _open()
	var before := d.main.hp
	ok(_until(d, func() -> bool: return d.main.hp < before))
	near(before - d.main.hp, Db.duel_rules().fuori_momento * d.reference_hit())


## Se nessuno lo colpisce arriva al faro e colpisce forte, dopo un attimo per accorgersene.
func test_hits_the_tower() -> void:
	var d := _open()
	ok(_line_up(d))
	ok(_until(d, func() -> bool: return _pose(d) == &"colpisce"))
	var since := d.t
	d.events.clear()
	var before := d.state.hp
	ok(_until(d, func() -> bool: return &"tower_hit" in _types(d)))
	near(before - d.state.hp, d.data.colpo * d.health_at_open)
	near(d.t - since, d.data.colpo_avviso_s, Combat.TICK + 0.001)
	eq(d.is_right_moment(), false, "ormai è tardi")
	ok(_until(d, func() -> bool: return _pose(d) == &"gira"))


## Il raggio lasciato fermo non vale, nemmeno largo e con lui addosso al faro: serve entro mira_gradi.
func test_a_wide_beam_is_not_enough() -> void:
	var s := _state()
	s.cards.append(&"cristallo")
	s.hero_upgrades[&"raggio_lungo"] = 3
	var d := _open(s)
	ok(_line_up(d))
	_point(d, d.main.angle + deg_to_rad(d.data.mira_gradi + 2.0))
	var before := d.main.hp
	var hits := 0
	while _pose(d) != &"gira":
		d.events.clear()
		d.step()
		hits += _types(d).count(&"hit")
	eq(d.successes, 0)
	ok(hits > 0, "il raggio lo tocca")
	near(before - d.main.hp, hits * Db.duel_rules().fuori_momento * d.reference_hit(), 0.01)


## Un nemico solo, con cinque pezzi lungo il giro: la testa davanti, il corpo intero sotto lo sguardo.
func test_five_humps_one_enemy() -> void:
	var d := _open()
	eq(d.enemies.size(), 1)
	var pose := d.pose_of(d.main)
	eq(pose.angles.size(), 5)
	for angle: float in pose.angles:
		ok(absf(angle_difference(angle, d.main.angle)) <= deg_to_rad(d.data.sguardo_gradi), "guardando un pezzo guardi lui")
	var ahead := angle_difference(d.main.angle, pose.angles[0])
	var before := d.main.angle
	d.step()
	ok(ahead * angle_difference(before, d.main.angle) > 0.0, "la testa sta davanti")
	ok(_line_up(d))
	for angle: float in d.pose_of(d.main).angles:
		near(angle_difference(angle, d.main.angle), 0.0)
	ok(_until(d, func() -> bool: return d.successes == 1 or _pose(d) == &"colpisce"))
	ok(d.most_in_line <= 1, "non vale come fila")


## Mai due segnali insieme: niente fruste mentre si raccoglie, viene o torna.
func test_one_signal_at_a_time() -> void:
	for run_seed in 6:
		var d := _open(_state(run_seed))
		for i in roundi(40.0 / Combat.TICK):
			if _pose(d) == &"gira" and d.main.r == d.data.giro * d.light:
				_point(d, d.main.angle + PI)
			elif _pose(d) == &"fila":
				_point(d, d.main.angle)
			d.step()
			if d.finished:
				break
			var pose := d.pose_of(d.main)
			if pose.whip > 0.0 and (pose.pose != &"gira" or d.is_gathering() or pose.spread < 1.0):
				ok(false, "frusta e fila insieme")
				return
	ok(true)


## Ogni posa si vede, è annunciata da un evento, e nessuno esce mai dalla luce.
func test_every_pose_and_always_lit() -> void:
	var d := _open()
	var seen := {}
	var told := {}
	var last := _pose(d)
	for i in roundi(60.0 / Combat.TICK):
		if d.finished:
			break
		if _pose(d) == &"gira":
			_point(d, d.main.angle + PI)
		elif _pose(d) == &"fila" and d.successes == 0:
			_point(d, d.main.angle)
		d.events.clear()
		d.step()
		if _pose(d) != last:
			told[_pose(d)] = d.events.any(func(e: Dictionary) -> bool: return e.type == &"pose" and e.pose == _pose(d))
			last = _pose(d)
		seen[_pose(d)] = true
		if d.main.r > d.light or not d.main.lit or d.main.r <= 0.0:
			ok(false, "fuori dalla luce")
	for pose in [&"gira", &"fila", &"colpisce", &"trapassato"]:
		ok(pose in seen, pose)
		ok(told.get(pose, false), "evento di " + pose)


## Non è un metronomo: attese, lati e versi cambiano.
func test_variety() -> void:
	var waits := {}
	var ways := {}
	for run_seed in 8:
		var d := _open(_state(run_seed))
		ways[signf(angle_difference(d.main.angle, d.pose_of(d.main).angles[0]))] = true
		ok(_line_up(d))
		waits[snappedf(d.t, 0.05)] = true
	ok(waits.size() >= 5)
	eq(ways.size(), 2)


## Gli stessi ordini rifanno lo stesso duello.
func test_same_orders_same_duel() -> void:
	var results: Array = []
	for i in 2:
		var d := Duel.create(_state())
		var player := DuelPlayer.create(&"lungo", &"hint", 3)
		var story: Array = []
		while not d.finished:
			var order := player.order(d)
			if not order.is_empty():
				d.attacks.obey(order)
				story.append([d.tick, order])
			d.step()
		results.append([d.won, d.t, d.state.hp, d.main.hp, story, d.events.size()])
	eq(results[0], results[1])


## Chi non sbaglia vince, e resta in piedi.
func test_good_player_wins() -> void:
	var d := Duel.create(_state())
	var player := DuelPlayer.create(&"lungo", &"good", 3)
	while not d.finished:
		var order := player.order(d)
		if not order.is_empty():
			d.attacks.obey(order)
		d.step()
	eq([d.won, d.is_open()], [true, true])
	ok(d.successes >= 3)


## I modi furbi non bastano: toccare a caso in fretta, un raggio lasciato fermo, un ritmo contato senza guardarlo.
func test_silly_ways_lose() -> void:
	var won := {random = 0, still = 0, rhythm = 0}
	for how: String in won:
		for run_seed in 8:
			var d := _open(_state(run_seed))
			var rng := RandomNumberGenerator.new()
			rng.seed = run_seed
			var n := 0
			while not d.finished:
				if how == "random" and n % 5 == 0 or how == "still" and n == 10:
					_point(d, rng.randf_range(-PI, PI))
				elif how == "rhythm" and n % 110 == 0:
					_point(d, d.main.angle + PI)
				elif how == "rhythm" and n % 110 == 80:
					_point(d, d.main.angle)
				n += 1
				d.step()
			won[how] += int(d.won)
	for how: String in won:
		ok(won[how] <= 1, how)


## Con il danno più basso possibile i conti restano finiti.
func test_smallest_damage() -> void:
	Db.override("personaggi.guardiano.danno", 0)
	var d := _open()
	ok(d.main.max_hp >= 1.0 and is_finite(d.main.max_hp))
	for i in 400:
		d.step()
	ok(is_finite(d.main.hp) and is_finite(d.main.r) and is_finite(d.main.angle))
	Db.reset()


## Puntato su di lui il raggio lo segue da solo, come in automatico: toccare solo lui non basta mai.
func test_pointed_at_it_the_beam_follows() -> void:
	var d := _open()
	var off := deg_to_rad(d.data.sguardo_gradi - 5.0)
	_point(d, d.main.angle + off)
	var from := d.main.angle
	for i in roundi(20.0 / Combat.TICK):
		d.step()
		if _pose(d) != &"gira" or d.is_gathering():
			ok(false, "si è avvicinato")
			return
	ok(absf(angle_difference(from, d.main.angle)) > 0.5, "intanto gira")
	near(angle_difference(d.main.angle, d.state.standing_order.angle), off, 0.001)
	# Puntato altrove, resta dov'è.
	var away := wrapf(d.main.angle + PI, -PI, PI)
	_point(d, away)
	for i in 20:
		d.step()
	near(d.state.standing_order.angle, away, 0.0001)


## Anche dopo il colpo riuscito il raggio è rimasto su di lui: bisogna guardare di nuovo altrove.
func test_after_a_hit_it_is_still_watched() -> void:
	var d := _open()
	ok(_line_up(d))
	_point(d, d.main.angle)
	ok(_until(d, func() -> bool: return d.successes == 1))
	eq(_until(d, func() -> bool: return d.is_gathering(), 15.0), false)


## Chi guarda altrove ma davanti a lui, e lo rifà ogni volta che lui finisce sotto il raggio, non aspetta per sempre:
## il conto si ferma e poi riprende. Sotto il raggio però non si raccoglie mai.
func test_a_beam_ahead_only_delays() -> void:
	for ahead: float in [45.0, 60.0, 90.0]:
		for run_seed in 6:
			var d := _open(_state(run_seed))
			_point(d, d.main.angle + d.pose_of(d.main).way * deg_to_rad(ahead))
			# Un elenco, perché la funzione qui sotto possa cambiarlo.
			var under := [0]
			var gathered := _until(d, func() -> bool:
				under[0] = under[0] + 1 if d.is_watched() else 0
				if under[0] == 10:
					_point(d, d.main.angle + d.pose_of(d.main).way * deg_to_rad(ahead))
				return d.is_gathering(), 14.0)
			ok(gathered, "%d gradi, seme %d" % [ahead, run_seed])
			ok(not d.is_watched())


## Si sente guardato entro sguardo_gradi, e non oltre.
func test_how_wide_is_its_gaze() -> void:
	eq(Db.nemesis(&"lungo").sguardo_gradi, 25.0)
	var d := _open()
	for side: float in [-1.0, 1.0]:
		_point(d, d.main.angle + side * deg_to_rad(24.0))
		eq([d.is_watched(), d.pose_of(d.main).watched], [true, true])
		_point(d, d.main.angle + side * deg_to_rad(26.0))
		eq([d.is_watched(), d.pose_of(d.main).watched], [false, false])
	d.attacks.obey({kind = &"auto"})
	eq(d.pose_of(d.main).watched, true, "da solo l'eroe lo guarda sempre")


## `time_s` riparte a ogni posa, e la frusta sale fino a 1 nel passo del colpo.
func test_what_the_view_reads() -> void:
	var d := _open()
	var last := _pose(d)
	var since := d.t
	var before := 0.0
	var whips := 0
	for i in roundi(30.0 / Combat.TICK):
		if i > 200 and _pose(d) == &"gira" and not d.is_gathering():
			_point(d, d.main.angle + PI)
		before = d.pose_of(d.main).whip
		d.events.clear()
		d.step()
		if d.finished:
			break
		var pose := d.pose_of(d.main)
		if pose.pose != last:
			last = pose.pose
			since = d.t
		near(pose.time_s, d.t - since, 0.001)
		if &"tower_hit" in _types(d) and pose.pose == &"gira":
			whips += 1
			ok(before > 0.9, "la frusta era alzata")
			eq(pose.whip, 0.0)
	ok(whips > 1)


## Appena disteso respira, prima di alzare la frusta.
func test_breath_before_the_whip() -> void:
	for run_seed in 12:
		var d := _open(_state(run_seed))
		ok(_line_up(d))
		ok(_until(d, func() -> bool: return _pose(d) == &"gira"))
		ok(_until(d, func() -> bool: return d.main.r == d.data.giro * d.light and d.pose_of(d.main).spread == 1.0))
		var since := d.t
		d.attacks.obey({kind = &"auto"})
		ok(_until(d, func() -> bool: return d.pose_of(d.main).whip > 0.0))
		ok(d.t - since >= d.data.dopo_frusta_s - Combat.TICK - 0.001, "seme %d: %.2f" % [run_seed, d.t - since])


## Quando muore non prende un'altra posa: la grafica sta già mostrando la morte.
func test_no_pose_after_death() -> void:
	var d := _open()
	ok(_line_up(d))
	d.main.hp = 1.0
	_point(d, d.main.angle)
	d.events.clear()
	ok(_until(d, func() -> bool: return d.finished))
	var types := _types(d)
	ok(d.won)
	eq(types.slice(types.find(&"die")).filter(func(type: StringName) -> bool: return type != &"beam_idle"),
			[&"die", &"right_moment", &"duel_end"])


## Un tocco sul faro o lì accanto non deve prenderlo mai: si vincerebbe martellando quel punto senza guardare.
func test_out_of_reach_of_a_tap_on_the_tower() -> void:
	var d := _open()
	ok(_line_up(d))
	while _pose(d) != &"gira":
		ok(d.main.r * Arena.PX_PER_M > Play.FINGER_PX)
		d.step()
	for point: Vector2 in [Vector2(1, 0), Vector2(1.5, 0)]:
		var won := 0
		for run_seed in 6:
			won += int(_hammer(_open(_state(run_seed)), point))
		eq(won, 0)


## Tocca lo stesso punto cinque volte al secondo, con la regola del tocco di Play: chi è sotto il dito, se no il lato.
func _hammer(d: Lungo, at: Vector2) -> bool:
	while not d.finished:
		if d.tick % 4 == 0:
			var it := Vector2.from_angle(d.main.angle) * d.main.r
			_point(d, d.main.angle if it.distance_to(at) * Arena.PX_PER_M <= Play.FINGER_PX else at.angle())
		d.step()
	return d.won
