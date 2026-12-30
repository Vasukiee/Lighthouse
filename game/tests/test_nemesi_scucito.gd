extends TestCase
## Lo Scucito, la Nemesi del Cerusico.

const TICK := Combat.TICK
const TEAM: Array[StringName] = [&"cerusico", &"veggente", &"guardiano"]


## Aperto, con la squadra che si vuole. `change` ritocca lo stato prima di cominciare.
func _duel(change := Callable(), seed_value := 7) -> Scucito:
	var s := RunState.new_run(seed_value)
	s.char_order.assign(TEAM)
	s.round = 5
	s.phase = &"combat"
	s.duel = &"scucito"
	if change.is_valid():
		change.call(s)
	var d: Scucito = Duel.create(s)
	while not d.is_open():
		d.step()
	return d


## Avanza finché `done` è vera, al massimo per `most_s` secondi. Vero se lo è diventata.
func _until(d: Duel, done: Callable, most_s := 60.0) -> bool:
	for i in roundi(most_s / TICK):
		if done.call():
			return true
		if d.finished:
			return false
		d.step()
	return done.call()


func _until_open(d: Scucito) -> void:
	ok(_until(d, d.is_right_moment), "gli occhi si aprono tutti")


func _until_shut(d: Scucito) -> void:
	ok(_until(d, func() -> bool: return not d.is_right_moment()), "si richiude")


func _pieces(d: Scucito, pose := &"") -> Array[Enemy]:
	return d.enemies.filter(func(e: Enemy) -> bool: return e != d.main and pose in [&"", d.pose_of(e).pose])


func _hit_body(d: Duel) -> void:
	d.attacks.obey({kind = &"target", uid = d.main.uid})


func _types(d: Duel, type: StringName) -> Array[Dictionary]:
	return d.events.filter(func(e: Dictionary) -> bool: return e.type == type)


## Gioca un duello intero e restituisce tutti gli eventi, con il loro istante.
func _play(kind: StringName, seed_value := 7) -> Array:
	var d := _duel(Callable(), seed_value)
	var player := DuelPlayer.create(&"scucito", kind, 3)
	var told := []
	while not d.finished and d.t < 200.0:
		var order := player.order(d)
		if not order.is_empty():
			d.attacks.obey(order)
		d.step()
		for event in d.events:
			var copy := event.duplicate()
			copy.erase("enemy")
			told.append([d.tick, copy])
		d.events.clear()
	return [d.won, d.t, told]


## Sta fermo al limite della luce, e gli occhi si aprono a due a due.
func test_stands_still_and_opens_two_eyes_at_a_time() -> void:
	var d := _duel()
	var place := Vector2(d.main.r, d.main.angle)
	ok(d.main.r < d.light and d.main.r > d.light - 1.5, "al limite della luce")
	eq(d.pose_of(d.main).pose, &"chiuso")
	d.events.clear()
	_until_open(d)
	eq(_types(d, &"eyes").map(func(e: Dictionary) -> int: return e.eyes), [2, 4, 6, 8])
	eq([d.pose_of(d.main).pose, d.pose_of(d.main).eyes], [&"aperto", 8])
	eq(Vector2(d.main.r, d.main.angle), place)


## A corpo scoperto danno pieno, chiuso quasi niente.
func test_share() -> void:
	var d := _duel()
	eq(d.share(d.main), d.data.chiuso)
	ok(d.data.chiuso <= Db.duel_rules().fuori_momento)
	eq(d.is_right_moment(), false)
	_until_open(d)
	eq([d.share(d.main), d.is_right_moment()], [1.0, true])


func test_stays_open_for_its_time() -> void:
	var d := _duel()
	_until_open(d)
	var from := d.t
	eq(d.pose_of(d.main).closing, false)
	_until(d, func() -> bool: return d.pose_of(d.main).closing)
	near(d.t - from, d.data.aperto_s - d.data.trema_s, TICK * 1.5, "avvisa prima di chiudersi")
	_until_shut(d)
	near(d.t - from, d.data.aperto_s, TICK * 1.5)
	eq([d.eyes, d.pose_of(d.main).open_s], [0, -1.0])


## I pezzi nascono lontani dal corpo e dentro la luce, e non ne escono mai.
func test_pieces_are_born_apart_and_in_the_light() -> void:
	for seed_value in 4:
		var d := _duel(Callable(), seed_value + 1)
		var seen := {}
		while not d.finished and d.t < 40.0:
			d.step()
			for e in _pieces(d):
				ok(e.r <= d.light, "fuori dalla luce")
				if e.uid not in seen:
					seen[e.uid] = true
					var far := (Vector2.from_angle(e.angle) * e.r).distance_to(Vector2.from_angle(d.main.angle) * d.main.r)
					ok(far >= 1.4, "nato a %s m dal corpo" % far)
		ok(seen.size() > 15)


## Un pezzo che arriva si alza, colpisce, torna e ricuce: salute, e due occhi.
func test_a_piece_strikes_goes_back_and_sews() -> void:
	var d := _duel()
	d.attacks = NoAttacks.new(d)
	var before := d.state.hp
	d.main.hp *= 0.5
	ok(_until(d, func() -> bool: return _pieces(d).any(func(e: Enemy) -> bool: return d.pose_of(e).strike > 0.0)))
	eq(d.state.hp, before, "prima del colpo c'è un avviso")
	var rising := d.t
	ok(_until(d, func() -> bool: return d.state.hp < before))
	near(d.t - rising, d.data.carica_s, TICK * 2.5)
	eq(_pieces(d, &"torna").size(), 1)
	var health := d.main.hp
	d.events.clear()
	ok(_until(d, func() -> bool: return not _types(d, &"sewn").is_empty()))
	near(d.main.hp - health, d.data.ricuce * d.main.max_hp, 0.001)
	var counts := _types(d, &"eyes").map(func(e: Dictionary) -> int: return e.eyes)
	eq(counts[-1], maxi(0, counts[-2] - 2), "due occhi in meno")


class NoAttacks extends DuelAttacks:
	func step() -> void:
		pass


## Senza nessuno che li ferma non riesce più ad aprirsi, e il faro cade prima della marea.
func test_nobody_stops_them() -> void:
	var d := _duel()
	d.attacks = NoAttacks.new(d)
	ok(_until(d, func() -> bool: return d.finished))
	eq([d.lost, d.t < Db.rules().marea.inizio_s], [true, true])


## Quando si apre perde lo sciame, che non fa in tempo ad arrivare finché il corpo è scoperto.
func test_swarm() -> void:
	var d := _duel()
	_until_open(d)
	d.attacks = NoAttacks.new(d)
	var swarm := _pieces(d).filter(func(e: Enemy) -> bool: return d.pose_of(e).loose)
	eq(swarm.size(), int(d.data.sciame))
	ok(_until(d, func() -> bool: return not d.is_right_moment()))
	for e: Enemy in swarm:
		ok(d.pose_of(e).pose == &"striscia", "lo sciame non ha ancora colpito")


## Colpito mentre è scoperto, chiudendosi lascia cadere tutti i pezzi: si disfano, e intanto non si possono colpire.
func test_a_right_moment_undoes_the_pieces() -> void:
	var d := _duel()
	_until_open(d)
	_hit_body(d)
	d.events.clear()
	_until_shut(d)
	eq([d.successes, _types(d, &"right_moment").size()], [1, 1])
	var undone := _pieces(d)
	ok(undone.size() >= d.data.sciame - 1)
	for e in undone:
		eq([d.pose_of(e).pose, d.attacks.can_hit(e)], [&"si_disfa", false])
	var hp := d.state.hp
	for i in roundi(d.data.disfa_s / TICK) + 1:
		d.step()
	ok(undone.all(func(e: Enemy) -> bool: return e not in d.enemies))
	eq(d.state.hp, hp)


## Se in quel momento nessuno lo colpisce, lo sciame arriva fino in fondo.
func test_a_missed_moment_lets_the_swarm_go() -> void:
	var d := _duel()
	_until_open(d)
	d.events.clear()
	_until_shut(d)
	eq([d.successes, _pieces(d, &"si_disfa").size()], [0, 0])
	ok(_pieces(d).size() > 2)
	ok(_until(d, func() -> bool: return not _types(d, &"tower_hit").is_empty(), 5.0))


## Da solo il Cerusico resta sui pezzi. L'ordine sul corpo dura finché è scoperto, poi torna ai pezzi da solo.
func test_the_order_ends_when_he_shuts() -> void:
	var d := _duel()
	_until_open(d)
	d.step()
	ok(d.attacks.targets()[0] != d.main, "in automatico insegue i pezzi")
	_hit_body(d)
	d.step()
	eq(d.attacks.targets()[0], d.main)
	_until_shut(d)
	eq([d.attacks.has_order(), d.attacks.targets().has(d.main)], [false, _pieces(d, &"striscia").is_empty()])


## Un tocco arrivato un attimo tardi non costa niente; insistere sul corpo chiuso invece vale.
func test_late_and_stubborn_orders() -> void:
	var d := _duel()
	_until_open(d)
	_until_shut(d)
	_hit_body(d)
	d.step()
	eq(d.attacks.has_order(), false, "tardi")
	for i in roundi(d.data.tardi_s / TICK) + 1:
		d.step()
	_hit_body(d)
	for i in 20:
		d.step()
	eq(d.attacks.ordered_target(), d.main, "resta")


## Vicino al corpo scoperto il dito sceglie lui. Mai nel silenzio, né a occhi chiusi.
func test_preferred_target() -> void:
	var s := RunState.new_run(7)
	s.char_order.assign(TEAM)
	s.duel = &"scucito"
	eq(Duel.create(s).preferred_target(), null, "nel silenzio")
	Duel.create(s).attacks.obey({kind = &"target", uid = 1})
	var d := _duel()
	eq(d.preferred_target(), null)
	_until_open(d)
	eq(d.preferred_target(), d.main)
	_until_shut(d)
	eq(d.preferred_target(), null)
	for hero in Db.ids(&"personaggi"):
		if hero != &"cerusico":
			s.duel = Db.nemesis_of(hero)
			eq(Duel.create(s).preferred_target(), null, hero)


## Ogni pezzo ucciso ripara il faro con la Sutura, e niente altro: né olio, né Occhi, né uccisioni, né barre.
func test_killed_pieces_repair_the_tower() -> void:
	var d := _duel(func(s: RunState) -> void:
		s.hp = 40.0
		s.cards.assign([&"epitaffio"]))
	var oil := [d.state.oil, d.state.eyes, d.state.growth.duplicate(), d.state.stats.kill_times.duplicate()]
	ok(_until(d, func() -> bool: return not _types(d, &"suture").is_empty()))
	near(d.state.hp, 40.0 + Abilities.suture_repair(d.state), 0.001)
	_until_open(d)
	eq([d.state.oil, d.state.eyes, d.state.growth, d.state.stats.kill_times], oil)
	eq([d.tally, _types(d, &"explosion").size()], [{}, 0])


## Un pezzo resiste agli stessi colpi con ogni squadra, anche se il corpo subisce danni in più.
func test_pieces_last_the_same_for_everyone() -> void:
	for card: StringName in [&"", &"mano_ferma", &"emostasi", &"ricucire"]:
		for others: Array in [[], [&"sangue_amaro", &"olio_nero", &"vetro_incrinato"]]:
			var d := _duel(func(s: RunState) -> void:
				s.char_card = card
				s.cards.assign(others)
				s.growth[&"cerusico"] = 1.0)
			d.main.hp = d.main.max_hp * 0.4
			d.events.clear()
			ok(_until(d, func() -> bool: return not _pieces(d).is_empty()))
			var first := _pieces(d)[0].uid
			ok(_until(d, func() -> bool: return _types(d, &"die").size() > 0))
			eq(_types(d, &"hit").filter(func(e: Dictionary) -> bool: return e.uid == first).size(), int(d.data.pezzo_colpi), card)


## In automatico, e con un ordine solo, si perde.
func test_doing_nothing_loses() -> void:
	for seed_value in 3:
		for kind: StringName in [&"auto", &"once"]:
			eq(_play(kind, seed_value + 1)[0], false, kind)


func test_playing_well_wins() -> void:
	for seed_value in 3:
		var result := _play(&"good", seed_value + 1)
		ok(result[0] and result[1] > 35.0 and result[1] < 65.0, "%s in %s s" % [result[0], result[1]])


## Stesso seme e stessi ordini, stesso duello. Semi diversi, duelli diversi.
func test_same_orders_same_duel() -> void:
	var one := _play(&"hint")
	eq(_play(&"hint"), one)
	ok(_play(&"hint", 8) != one)


func test_every_pose_is_seen() -> void:
	var seen := {}
	for kind: StringName in [&"auto", &"good"]:
		for told: Array in _play(kind)[2]:
			if told[1].type == &"pose":
				seen[told[1].pose] = true
	for pose: StringName in [&"chiuso", &"aperto", &"colpito", &"striscia", &"torna", &"si_disfa"]:
		ok(pose in seen, pose)


## Colpito, si vedono ancora gli occhi e da quanto è aperto.
func test_being_hit_hides_nothing() -> void:
	var d := _duel()
	_until_open(d)
	_hit_body(d)
	ok(_until(d, func() -> bool: return d.pose_of(d.main).pose == &"colpito", 3.0))
	eq(d.pose_of(d.main).eyes, 8)
	ok(d.pose_of(d.main).open_s >= 0.0)
	eq(d.pose_of(_pieces(d)[0]).has("strike"), true)


## Con un danno piccolissimo e il faro quasi spento non si divide per zero.
func test_tiny_numbers() -> void:
	var d := _duel(func(s: RunState) -> void: s.hp = 0.01)
	ok(is_finite(d.main.max_hp) and d.main.max_hp >= 1.0)
	_until(d, func() -> bool: return d.finished, 200.0)
	ok(is_finite(d.state.hp) and d.finished)


## Gli si aprono subito gli occhi che mancano.
func _open_now(d: Scucito) -> void:
	d._set_eyes(6)
	d._eye_left = 0.0
	d.step()
	eq(d.is_right_moment(), true)


## Un colpo dato dal test, senza l'eroe: `part` è la parte di un'apertura intera.
func _wound(d: Scucito, part: float) -> void:
	d.damage(d.main, part * d.right_moment_damage(), &"cerusico")


## Da solo l'eroe non picchia il corpo finché c'è un pezzo, nemmeno se è quasi morto. Un ordine vale lo stesso.
func test_alone_he_leaves_a_dying_body_for_last() -> void:
	for card: StringName in [&"", &"mano_ferma"]:
		var d := _duel(func(s: RunState) -> void: s.char_card = card)
		ok(_until(d, func() -> bool: return _pieces(d).size() >= 2))
		d.main.hp = _pieces(d)[0].hp * 0.1
		eq(d.attacks.targets().has(d.main), false, card)
		_hit_body(d)
		eq(d.attacks.targets()[0], d.main, card)
		d.attacks.obey({kind = &"auto"})
		for e in _pieces(d):
			d.remove_foe(e)
		eq(d.attacks.targets(), [d.main] as Array[Enemy], "se non c'è altro")


## Un colpo solo non basta, e due aperture a metà non ne fanno una riuscita.
func test_a_right_moment_needs_enough() -> void:
	var d := _duel()
	_until_open(d)
	d.attacks = NoAttacks.new(d)
	_wound(d, d.data.riuscito * 0.6)
	eq(d.successes, 0)
	_until_shut(d)
	for e in _pieces(d):
		d._pieces.erase(e.uid)
		d.remove_foe(e)
	_open_now(d)
	_wound(d, d.data.riuscito * 0.6)
	eq(d.successes, 0, "non si somma")
	_wound(d, d.data.riuscito * 0.6)
	eq(d.successes, 1)


## Chi tocca il corpo 1,6 secondi dopo l'apertura fa in tempo: riesce, e così vince il duello.
func test_a_slow_touch_is_enough() -> void:
	for seed_value in 5:
		var d := _duel(Callable(), seed_value + 1)
		_until_open(d)
		for i in roundi(1.6 / TICK):
			d.step()
		_hit_body(d)
		_until_shut(d)
		eq(d.successes, 1, "seme %d" % seed_value)
		_until(d, func() -> bool:
			if d.is_right_moment() and d._open_s >= 1.6 and d.attacks.ordered_target() != d.main:
				_hit_body(d)
			return d.finished, 200.0)
		eq(d.won, true, "seme %d" % seed_value)


## Un pezzo tornato a corpo scoperto ridà salute ma non richiude gli occhi.
func test_sewing_an_open_body_shuts_no_eyes() -> void:
	var d := _duel()
	_until_open(d)
	d.main.hp *= 0.5
	var before := d.main.hp
	d._sew_back(_pieces(d)[0])
	eq([d.eyes, d.is_right_moment(), d.main.hp > before], [8, true, true])


## Subito prima di aprirsi non perde pezzi nuovi, e dopo la chiusura quelli dello sciame non sono più tali.
func test_quiet_before_opening_and_swarm_after() -> void:
	for seed_value in 5:
		var d := _duel(Callable(), seed_value + 1)
		var born := [-1.0]
		ok(_until(d, func() -> bool:
			if not d.is_right_moment() and d.events.any(func(e: Dictionary) -> bool: return e.type == &"spawn"):
				born[0] = d.t
			d.events.clear()
			return d.is_right_moment()))
		ok(d.t - born[0] >= d.data.quiete_s - TICK * 1.5, "nato %s s prima" % (d.t - born[0]))
		_until_shut(d)
		ok(_pieces(d).size() > 0)
		eq(_pieces(d).any(func(e: Enemy) -> bool: return d.pose_of(e).loose), false)


## A ogni chiusura i pezzi colpiscono più forte, fino a un limite, e arrivano più fitti.
func test_harder_after_every_closing() -> void:
	var d := _duel()
	d.attacks = NoAttacks.new(d)
	var hits: Array[float] = []
	var waits: Array[float] = []
	for closings in 4:
		d._closings = closings
		d._lose_piece()
		var e := d.enemies[-1]
		e.r = 0.0
		d._pieces[e.uid].strike_left = 0.0
		d.state.hp = d.health_at_open - d._struck
		var before := d.state.hp
		d._crawl(e, d._pieces[e.uid])
		hits.append((before - d.state.hp) / d.health_at_open)
		var total := 0.0
		for i in 200:
			d._eye_left = 100.0
			d._piece_left = 0.0
			d._think()
			total += d._piece_left / 200.0
			for piece in _pieces(d):
				d._pieces.erase(piece.uid)
				d.remove_foe(piece)
		waits.append(total)
	near(hits[0], d.data.colpo, 0.0001)
	near(hits[1], minf(d.data.colpo_max, d.data.colpo * d.data.colpo_cresce), 0.0001)
	ok(hits[1] > hits[0])
	near(hits[3], d.data.colpo_max, 0.0001)
	near(waits[3] / waits[0], pow(d.data.fretta, 3), 0.03)


## Il danno comprato durante il duello fa crescere anche la salute del corpo. Quello che dà Sangue amaro no.
func test_buying_does_not_empty_the_duel() -> void:
	var d := _duel(func(s: RunState) -> void: s.cards.assign([&"sangue_amaro"]))
	d.attacks = NoAttacks.new(d)
	var full := d.main.max_hp
	d.main.hp = full * 0.4
	d.step()
	eq(d.main.max_hp, full, "sotto metà salute")
	var hit := d._plain_hit()
	d.state.hero_upgrades[&"bisturi_affilato"] = 2
	var growth := d._plain_hit() / hit
	ok(growth > 1.1)
	for i in 3:
		d.step()
	near(d.main.max_hp, full * growth, 0.01)
	near(d.main.hp, full * 0.4 * growth, 0.01)


## All'apertura vale l'ordine di chi ha visto quasi tutti gli occhi aperti, non quello dato prima e a caso.
func test_an_order_given_too_early_falls() -> void:
	for eyes: int in [0, 4, 6]:
		var d := _duel()
		d._set_eyes(eyes)
		_hit_body(d)
		_open_now(d)
		eq(d.attacks.ordered_target() == d.main, eyes >= 6, "a %d occhi" % eyes)
	# Chi lo tocca di nuovo quando è il momento non perde l'ordine.
	var again := _duel()
	_hit_body(again)
	again._set_eyes(6)
	_hit_body(again)
	_open_now(again)
	eq(again.attacks.ordered_target(), again.main)


## Quanto ci mette ad aprirsi non si indovina contando i secondi.
func test_opening_is_not_a_clock() -> void:
	var times: Array[float] = []
	for seed_value in 12:
		var d := _duel(Callable(), seed_value + 1)
		_until_open(d)
		times.append(d.t)
	ok(times.max() - times.min() > 2.5, str(times))
