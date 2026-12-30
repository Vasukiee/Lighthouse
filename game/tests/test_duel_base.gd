extends TestCase
## Le regole comuni a tutti i duelli, con una Nemesi che sta ferma. Ciò che fa ognuna sta nei suoi test.

const TEAM: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]


class Still extends Duel:
	func share(_e: Enemy) -> float:
		return 1.0


func _state(team := TEAM, mode := &"media") -> RunState:
	var s := RunState.new_run(7)
	s.char_order.assign(team)
	s.round = 5
	s.phase = &"combat"
	s.light_mode = mode
	s.duel = Db.nemesis_of(team[0])
	return s


func _open(d: Duel) -> Duel:
	for i in roundi(Db.duel_rules().silenzio_s / Combat.TICK):
		d.step()
	return d


## Tre secondi in cui non succede niente, poi gli occhi.
func test_silence_first() -> void:
	var d := Still.new(_state())
	var silence := roundi(Db.duel_rules().silenzio_s / Combat.TICK)
	for i in silence - 1:
		d.step()
	eq([d.is_open(), d.enemies.size(), d.events.size(), d.t], [false, 0, 0, 0.0])
	d.step()
	eq(d.is_open(), true)
	ok(d.events.any(func(e: Dictionary) -> bool: return e.type == &"open"))
	eq(d.t, 0.0, "la marea si conta da qui")


## La luce scelta non conta: stesso raggio, e la salute segue il danno dell'eroe.
func test_same_light_for_everyone() -> void:
	for mode in Db.LIGHT_MODES:
		var d := _open(Still.new(_state(TEAM, mode)))
		eq(d.light, Db.duel_rules().luce_m)
		near(d.main.max_hp, d.data.momenti * d.right_moment_damage(), 0.001)


func test_every_hero_has_one() -> void:
	for hero in Db.ids(&"personaggi"):
		var id := Db.nemesis_of(hero)
		ok(id != &"", hero)
		var team: Array[StringName] = [hero]
		team.append_array(TEAM.filter(func(other: StringName) -> bool: return other != hero).slice(0, 2))
		var d := _open(Duel.create(_state(team)))
		ok(d.is_open() and d.main.max_hp > 1.0, id)


## Non entra nei conti dei nemici comuni.
func test_out_of_the_usual_counts() -> void:
	var s := _state()
	var d := _open(Still.new(s))
	d.damage(d.main, 1e9, s.active())
	d.step()
	eq([d.finished, d.won, d.lost], [true, true, false])
	eq([d.tally, s.stats.kill_times, s.oil], [{}, {}, RunState.new_run(7).oil])


func test_losing() -> void:
	var s := _state()
	var d := _open(Still.new(s))
	d.hit_tower(d.main, 2.0)
	d.step()
	eq([d.finished, d.won, d.lost, s.hp], [true, false, true, 0.0])


## Gli ordini restano, e il raggio a vuoto parte lo stesso.
func test_orders_stay() -> void:
	var team: Array[StringName] = [&"guardiano", &"becchino", &"veggente"]
	var d := _open(Still.new(_state(team)))
	var away := d.main.angle + PI
	d.attacks.obey({kind = &"direction", angle = away})
	var before := d.main.hp
	d.events.clear()
	for i in 100:
		d.step()
	eq(d.main.hp, before, "guarda altrove")
	ok(d.events.any(func(e: Dictionary) -> bool: return e.type == &"beam_idle"))
	eq(d.state.standing_order, {kind = &"direction", angle = away})


## I colpi contano anche la salute ridata durante il duello, comprata o riparata: chi arriva con poca salute e poi si
## cura non deve diventare intoccabile. La marea invece non li rende più leggeri.
func test_strikes_count_health_given_back() -> void:
	for given: float in [0.0, 50.0]:
		var s := _state()
		s.hp = 10.0
		var d := _open(Still.new(s))
		d.hit_tower(d.main, 0.4)
		near(s.hp, 6.0)
		s.hp += given
		d.hit_tower(d.main, 0.4)
		near(s.hp, 6.0 + given - 0.4 * (10.0 + given), 0.001)
	var worn := _state()
	var under_tide := _open(Still.new(worn))
	worn.hp -= 20.0
	var before := worn.hp
	under_tide.hit_tower(under_tide.main, 0.4)
	near(before - worn.hp, 0.4 * under_tide.health_at_open, 0.001)


## Lo stesso comprando davvero le Mura a duello cominciato.
func test_walls_bought_in_the_duel() -> void:
	var c := RunController.new()
	c.state = _state()
	c.state.hp = 1.0
	c.state.oil = 999
	var d := _open(Still.new(c.state))
	c.combat = d
	while c.state.can_buy(&"mura"):
		c._purchase(&"mura")
	var health := c.state.hp
	ok(health > 20.0)
	d.hit_tower(d.main, 0.5)
	near(c.state.hp, health * 0.5, 0.001)


## Un tocco nel silenzio, quando non c'è ancora nessuno, non spreca la Fossa.
func test_a_tap_in_the_silence_wastes_nothing() -> void:
	var d := Still.new(_state())
	d.step()
	d.attacks.obey({kind = &"fossa", x = 0.0, y = 0.0})
	_open(d)
	d.step()
	eq([d.is_open(), d.attacks.fossa_ready()], [true, true])
	eq(d.events.any(func(e: Dictionary) -> bool: return e.type == &"fossa_empty"), false)


## Nemmeno le riparazioni rendono leggeri i colpi. Il Rattoppo di chi aiuta.
func test_patches_count_too() -> void:
	var s := _state([&"becchino", &"cerusico", &"guardiano"] as Array[StringName])
	s.hp = 10.0
	var d := _open(Still.new(s))
	for i in 40:
		d.step()
	_half_is_half(d, 10.0)


## La Sutura del Cerusico, quando uccide un pezzo.
func test_sutures_count_too() -> void:
	var s := _state([&"cerusico", &"becchino", &"guardiano"] as Array[StringName])
	s.hp = 10.0
	var d := _open(Still.new(s))
	var piece := d.add_foe(0.0, 3.0, 1.0, Duel.PIECE)
	d.damage(piece, 99.0, &"cerusico")
	_half_is_half(d, 10.0)


## Il Catrame, anche dopo un colpo già preso.
func test_tar_counts_too() -> void:
	var s := _state()
	s.hp = 10.0
	s.artifact = &"catrame"
	var d := _open(Still.new(s))
	d.hit_tower(d.main, 0.5)
	ok(d.use_artifact())
	var health := s.hp
	near(health, 5.0 + Db.artifact(&"catrame").salute)
	d.hit_tower(d.main, 0.5)
	near(health - s.hp, (10.0 + Db.artifact(&"catrame").salute) / 2.0)


## Mezza salute è mezza anche di quella ridata, se finora non è arrivato nessun colpo.
func _half_is_half(d: Duel, start: float) -> void:
	var health := d.state.hp
	ok(health > start, "si è curato")
	d.hit_tower(d.main, 0.5)
	near(d.state.hp, health / 2.0, 0.001)


## L'apertura degli occhi non dice alla grafica quale figura è quella vera.
func test_opening_tells_nothing() -> void:
	var d := _open(Still.new(_state()))
	eq(d.events.filter(func(e: Dictionary) -> bool: return e.type == &"open").map(
			func(e: Dictionary) -> int: return e.uid), [0])


## La grafica ammorbidisce anche il giro attorno al faro: serve il lato del passo prima, fin dalla nascita.
func test_remembers_the_side() -> void:
	var d := _open(Still.new(_state()))
	var e := d.add_foe(2.0, 3.0, 1e6)
	eq(e.prev_angle, 2.0)
	d.step()
	e.angle = 2.5
	eq(e.prev_angle, 2.0)
	d.step()
	eq(e.prev_angle, 2.5)
	eq(d.spawn(&"naufrago", 1.5, 6.0).prev_angle, 1.5, "anche i nemici comuni")


## L'ordine dato nel round non passa nel duello.
func test_round_orders_are_forgotten() -> void:
	var s := _state([&"guardiano", &"becchino", &"veggente"] as Array[StringName])
	s.standing_order = {kind = &"direction", angle = 1.0}
	var d := _open(Still.new(s))
	eq([d.is_open(), s.standing_order], [true, {}])


## Una squadra con davanti l'eroe di questa Nemesi, e gli Occhi per comprare tutto.
func _facing(id: StringName) -> RunState:
	var team: Array[StringName] = [Db.nemesis(id).eroe]
	for hero: StringName in [&"cerusico", &"veggente", &"guardiano"]:
		if hero not in team and team.size() < 3:
			team.append(hero)
	var s := _state(team)
	s.cards.assign([&"sangue_amaro"])
	s.eyes = 999
	return s


func _buy_all(s: RunState) -> void:
	for id in Db.hero_upgrades_of(s.active()):
		s.hero_upgrades[id] = Db.hero_upgrade(id).costi.size()


func _healths(d: Duel) -> Array:
	return d.enemies.map(func(e: Enemy) -> Array: return [e.uid, e.max_hp, e.hp, e.r, e.angle])


## Il danno comprato appena aperti gli occhi non accorcia il duello: è come averlo comprato prima.
func test_buying_after_opening_is_like_before() -> void:
	for id in Db.nemesis_ids():
		var plain := _open(Duel.create(_facing(id)))
		var early_state := _facing(id)
		_buy_all(early_state)
		var early := _open(Duel.create(early_state))
		var late := _open(Duel.create(_facing(id)))
		_buy_all(late.state)
		for i in 200:
			early.step()
			late.step()
			for e in early.enemies.size():
				near(late.enemies[e].max_hp / early.enemies[e].max_hp, 1.0, 0.0001, id)
				near(late.enemies[e].hp / early.enemies[e].max_hp, early.enemies[e].hp / early.enemies[e].max_hp, 0.0001, id)
		ok(late.main.max_hp > plain.main.max_hp * 1.1, id)
		near(late.main.hp / late.right_moment_damage(), early.main.hp / early.right_moment_damage(), 0.001, id)


## A metà duello resta ferita quanto era. Sangue amaro, che da lì in poi vale, non le ridà niente.
func test_buying_keeps_the_wounds() -> void:
	for id in Db.nemesis_ids():
		var d := _open(Duel.create(_facing(id)))
		var full := d.main.max_hp
		d.main.hp = full * 0.4
		var moments := d.main.hp / d.right_moment_damage()
		d._follow_purchases()
		eq(d.main.max_hp, full, id)
		_buy_all(d.state)
		d._follow_purchases()
		ok(d.main.max_hp > full * 1.1, id)
		near(d.main.hp / d.main.max_hp, 0.4, 0.0001, id)
		near(d.main.hp / d.right_moment_damage(), moments, 0.001, id)
		for e in d.enemies:
			if e.kind == id:
				near(e.max_hp, d.main.max_hp, 0.001, "le figure restano uguali")
				ok(e == d.main or e.hp == e.max_hp, id)


## Ripreso dopo gli acquisti, il duello è lo stesso, e continua uguale.
func test_resumed_after_buying() -> void:
	for id in Db.nemesis_ids():
		var c := RunController.new()
		c.state = _facing(id)
		c._begin_combat()
		_open(c.combat)
		for upgrade in Db.hero_upgrades_of(c.state.active()):
			for level in 2:
				eq(c.buy(upgrade, level), true, upgrade)
				for i in 15:
					c.combat.step()
		var again := RunController.new()
		eq(again.restore(c._saved().duplicate(true)), true)
		eq(again.combat.tick, c.combat.tick)
		for i in 100:
			eq(_healths(again.combat), _healths(c.combat), id)
			c.combat.step()
			again.combat.step()
		eq(again.state.to_dict(), c.state.to_dict(), id)
