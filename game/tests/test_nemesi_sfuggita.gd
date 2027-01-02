extends TestCase
## La Sfuggita, Nemesi del Pescatore: l'amo la prende da solo, e a ogni strappo la lenza va mollata.

const TEAM: Array[StringName] = [&"pescatore", &"becchino", &"veggente"]
const LONG_S := 20.0


func _state(run_seed := 7) -> RunState:
	var s := RunState.new_run(run_seed)
	s.char_order.assign(TEAM)
	s.round = 5
	s.phase = &"combat"
	s.duel = &"sfuggita"
	return s


func _open(s := _state()) -> Sfuggita:
	var d := Duel.create(s) as Sfuggita
	while not d.is_open():
		d.step()
	return d


func _pose(d: Duel) -> StringName:
	return d.pose_of(d.main).pose


func _release(d: Duel) -> void:
	d.attacks.obey({kind = &"amo", uid = 0})


## Fa passi finché `done` è vera, al massimo per `most_s` secondi.
func _until(d: Duel, done: Callable, most_s := LONG_S) -> bool:
	for i in roundi(most_s / Combat.TICK):
		if done.call():
			return true
		if d.finished:
			return false
		d.step()
	return done.call()


func _until_pose(d: Duel, pose: StringName, most_s := LONG_S) -> bool:
	return _until(d, func() -> bool: return _pose(d) == pose, most_s)


## Molla a ogni tremito finché non arriva in secca.
func _land(d: Duel) -> bool:
	return _until(d, func() -> bool:
		if _pose(d) == &"trema" and d.line() == Sfuggita.TAUT:
			_release(d)
		return _pose(d) == &"secca", 40.0)


func _types(d: Duel) -> Array:
	return d.events.map(func(e: Dictionary) -> StringName: return e.type)


## L'amo la prende da solo, e da lì lui la tira a sé.
func test_the_hook_takes_her_alone() -> void:
	var d := _open()
	eq(d.line(), &"")
	ok(_until_pose(d, &"tirata"))
	ok(&"line_taken" in _types(d))
	eq(d.line(), Sfuggita.TAUT)
	var from := d.main.r
	for i in 15:
		d.step()
	near(d.main.r, from - 15.0 * Combat.TICK * d.data.riavvolge_m_s, 0.001)


## Lasciato solo non molla mai: a ogni strappo la lenza si spezza, e lei colpisce.
func test_auto_loses() -> void:
	var d := _open()
	ok(_until(d, func() -> bool: return d.finished, 200.0))
	eq([d.lost, d.successes], [true, 0])
	eq(_types(d).count(&"line_breaks"), _types(d).count(&"tower_hit"))
	eq(&"line_runs" in _types(d), false)


## Il primo colpo è più leggero; dopo che la si è portata in secca fa più male.
func test_how_hard_she_strikes() -> void:
	for landed: bool in [false, true]:
		var d := _open()
		if landed:
			ok(_land(d))
			ok(_until_pose(d, &"nuota"))
		var before := d.state.hp
		ok(_until(d, func() -> bool: return d.state.hp < before))
		near(before - d.state.hp, (d.data.colpo if landed else d.data.colpo_prima) * d.health_at_open, 0.001)


## Mollata mentre trema, strappa a vuoto. Arrivata vicino resta in secca, e lì la fiocina la prende in pieno tre volte.
func test_released_in_time() -> void:
	for run_seed in range(1, 9):
		var d := _open(_state(run_seed))
		ok(_land(d), "seme %d" % run_seed)
		eq([d.successes, &"line_breaks" in _types(d), &"tower_hit" in _types(d)], [1, false, false])
		near(d.main.r, d.data.secca_m, 0.001)
		ok(d.main.stun_t > 0.0, "bloccata")
		var before := d.main.hp
		var hit := d.reference_hit()
		ok(_until_pose(d, &"torna"))
		near((before - d.main.hp) / hit, 3.0, 0.001, "tre colpi pieni")
		eq(d.main.stun_t, 0.0)


## Chi non sbaglia vince.
func test_never_wrong_wins() -> void:
	var d := _open()
	while not d.finished and d.t < 200.0:
		if _pose(d) == &"trema" and d.line() == Sfuggita.TAUT:
			_release(d)
		d.step()
	eq([d.won, d.state.hp], [true, d.state.max_hp()])


## Prima di ogni strappo trema sempre uguale; da quanto la si tira, invece, cambia, e non lo dice nessuno.
func test_the_warning_is_always_as_long() -> void:
	var pulls := {}
	for run_seed in range(1, 13):
		var d := _open(_state(run_seed))
		ok(_until_pose(d, &"tirata"))
		for i in 3:
			var from := d.t
			ok(_until(d, func() -> bool:
				if _pose(d) == &"tirata":
					eq(d.pose_of(d.main).length_s, 0.0, "un segreto")
				return _pose(d) != &"tirata"))
			if _pose(d) != &"trema":
				break
			pulls[snappedf(d.t - from, 0.1)] = true
			from = d.t
			_release(d)
			ok(_until_pose(d, &"strappa"))
			near(d.t - from, d.data.trema_s, 0.001)
			ok(_until(d, func() -> bool: return _pose(d) != &"strappa"))
			if _pose(d) != &"tirata":
				break
	ok(pulls.size() > 8, str(pulls.keys()))


## Chi molla appena trema non ci rimette: finché trema nessuno guadagna terreno, e la lenza resta molle fino allo strappo.
func test_early_in_the_warning_costs_nothing() -> void:
	var places := []
	for wait: int in [0, 20]:
		var d := _open()
		ok(_until_pose(d, &"trema"))
		var from := d.main.r
		for i in wait:
			d.step()
		_release(d)
		ok(_until_pose(d, &"strappa"))
		eq(d.main.r, from)
		ok(_until_pose(d, &"tirata"))
		places.append(d.main.r)
	eq(places[0], places[1])


## Mollata prima che tremi corre via per un po', poi lui riprende da solo.
func test_too_early_loses_ground() -> void:
	var d := _open()
	ok(_until_pose(d, &"tirata"))
	_release(d)
	d.step()
	eq(d.line(), Sfuggita.LOOSE)
	var from := d.main.r
	ok(_until(d, func() -> bool: return d.line() == Sfuggita.TAUT, 2.0))
	ok(d.main.r > from + 0.5, "%f %f" % [from, d.main.r])


## Chi preme di continuo non vince mai: lei arriva al bordo della luce e si libera.
func test_hammering_loses() -> void:
	for every: int in [4, 14, 24, 40]:
		for run_seed in 5:
			var d := _open(_state(run_seed))
			while not d.finished and d.t < 200.0:
				if d.tick % every == 0:
					_release(d)
				d.step()
			ok(d.lost, "ogni %d passi, seme %d" % [every, run_seed])


## Uno strappo lo dà sempre, anche se è già arrivata vicino.
func test_at_least_one_pull() -> void:
	Db.override("nemesi.sfuggita.riavvolge_m_s", 6.0)
	var d := _open()
	ok(_until_pose(d, &"trema"))
	eq([d.successes, d.main.r], [0, d.data.secca_m])
	Db.reset()


## Fuori dalla secca quasi non soffre.
func test_only_ashore_it_hurts() -> void:
	var d := _open()
	var seen := {}
	while d.t < 40.0 and not d.finished:
		var pose := _pose(d)
		seen[pose] = true
		eq(d.share(d.main), 1.0 if pose == &"secca" else Db.duel_rules().fuori_momento, pose)
		eq(d.is_right_moment(), pose == &"secca")
		if pose == &"trema" and d.line() == Sfuggita.TAUT and d.successes == 0:
			_release(d)
		d.step()
	for pose: StringName in [&"nuota", &"scatta", &"tirata", &"trema", &"strappa", &"secca", &"corre", &"colpisce", &"torna"]:
		ok(pose in seen, pose)


## Un ordine vale una volta sola: da lì l'eroe riprende da solo, e non resta niente da restituirgli.
func test_orders_do_not_stay() -> void:
	var d := _open()
	_release(d)
	eq([d.state.standing_order, d.attacks.has_order()], [{}, false])
	# Chiesto quando la lenza non c'è, non vale per dopo.
	ok(_until_pose(d, &"tirata"))
	d.step()
	eq(d.line(), Sfuggita.TAUT)


## Le carte e i potenziamenti dell'amo qui non servono: la presa non si ricarica.
func test_hook_cards_change_nothing() -> void:
	var plain := _open()
	var s := _state()
	s.hero_upgrades[&"lenza_corta"] = 3
	s.hero_upgrades[&"mani_callose"] = 3
	s.cards.append(&"strappo")
	s.char_card = &"due_ami"
	s.growth[&"pescatore"] = 0.0
	var full := _open(s)
	for i in 900:
		if _pose(plain) == &"trema" and i % 3 == 0:
			_release(plain)
			_release(full)
		plain.step()
		full.step()
		if _pose(full) != _pose(plain) or full.main.r != plain.main.r or full.main.hp != plain.main.hp:
			ok(false, "diversi a %.1f s" % plain.t)
			return
	ok(true)


## La Veglia resta di quattro: chi l'ha già aperta la ritrova, e lei ha solo la sua rivincita.
func test_she_stays_out_of_the_vigil() -> void:
	eq(Db.nemesis_of(&"pescatore"), &"sfuggita")
	eq(Db.vigil_ids(), [&"risepolto", &"riflessa", &"lungo", &"scucito"] as Array[StringName])
	var profile := {nemesi = Nemeses.read({}), veglia = Vigil.read({})}
	profile.nemesi.beaten.append(&"sfuggita")
	eq([Vigil.is_open(profile), Vigil.can_face(&"sfuggita", profile)], [false, true])
	profile.nemesi.beaten.assign(Db.vigil_ids())
	eq([Vigil.is_open(profile), Vigil.can_face(&"sfuggita", profile)], [true, false])
	eq([Vigil.is_order(Db.vigil_ids()), Vigil.is_order(Db.nemesis_ids())], [true, false])
