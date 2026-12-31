extends BandsCase
## Le tre fasce di luce, il bonus di chi ci combatte e le barre: spec delle fasce, sezioni 2, 3 e 5.

## Eroe → la carta che gli dà una seconda fascia.
const ALSO := {&"becchino": &"fame_di_terra", &"veggente": &"presagio", &"guardiano": &"stoppino_corto"}


func test_borders() -> void:
	var expected := {
		8.0: {0.5: &"cuore", 4.0: &"cuore", 4.01: &"centro", 6.0: &"centro", 6.01: &"bordo", 8.0: &"bordo", 8.01: &""},
		6.0: {4.0: &"cuore", 4.01: &"bordo", 6.0: &"bordo", 6.01: &""},
		4.0: {0.5: &"cuore", 4.0: &"cuore", 4.01: &""},
		3.0: {3.0: &"cuore", 3.01: &""},
	}
	for light: float in expected:
		for r: float in expected[light]:
			eq(Bands.at(r, light), expected[light][r], "a %s m con luce %s" % [r, light])


func test_shrunk_light_hides_bands() -> void:
	eq(Bands.span(&"centro", 6.0), Vector2.ZERO)
	eq(Bands.span(&"bordo", 5.0), Vector2(4, 5))
	eq(Bands.ALL.map(func(band: StringName) -> Vector2: return Bands.span(band, 8.0)),
			[Vector2(0, 4), Vector2(4, 6), Vector2(6, 8)])
	eq(Bands.ALL.map(func(band: StringName) -> Vector2: return Bands.span(band, 3.0)),
			[Vector2(0, 3), Vector2.ZERO, Vector2.ZERO])


## Il combattimento guarda la luce com'è adesso, non quella scelta.
func test_combat_knows_which_bands_are_lit_now() -> void:
	var c := _combat(&"becchino")
	var expected := {8.0: [&"cuore", &"centro", &"bordo"], 6.0: [&"cuore", &"bordo"], 5.0: [&"cuore", &"bordo"],
			4.0: [&"cuore"], 3.0: [&"cuore"]}
	for light: float in expected:
		c.light = light
		eq(Bands.ALL.filter(c.is_band_lit), expected[light], "luce %s" % light)


## Ogni punto alla luce sta in una fascia sola, la stessa per at() e per span().
func test_every_lit_point_is_in_one_band() -> void:
	for light: float in [3.0, 4.0, 4.5, 6.0, 7.3, 8.0, 10.0]:
		for i in range(1, 110):
			var r := i * 0.1 + 0.05
			var inside := Bands.ALL.filter(func(band: StringName) -> bool:
				return r > Bands.span(band, light).x and r <= Bands.span(band, light).y)
			eq(inside, [Bands.at(r, light)] if r <= light else [], "a %s m con luce %s" % [r, light])


func test_strength() -> void:
	for mode in Db.LIGHT_MODES:
		eq(Bands.strength(mode), Db.rules().luce.modi[mode].forza, mode)
	Db.override("regole.luce.modi.media.forza", 1.75)
	eq(Bands.strength(&"media"), 1.75, "letta dai dati")
	Db.reset()
	eq(Bands.lit_in(&"stretta"), [&"cuore"])
	eq(Bands.lit_in(&"media"), [&"cuore", &"bordo"])
	eq(Bands.lit_in(&"larga"), [&"cuore", &"centro", &"bordo"])


func test_lens_widens_only_wide() -> void:
	var s := RunState.new_run(1)
	eq(s.light_mode, &"larga", "si comincia così")
	s.upgrades[&"lente"] = Db.COST_COUNT
	var modes: Dictionary = Db.rules().luce.modi
	var expected := {&"stretta": modes.stretta.raggio_m, &"media": modes.media.raggio_m,
			&"larga": modes.larga.raggio_m + Db.COST_COUNT * Db.upgrade(&"lente").raggio_m}
	for mode: StringName in expected:
		near(s.light_radius(mode), expected[mode], 0.001, mode)
		s.light_mode = mode
		near(s.light, expected[mode], 0.001, mode)
	for mode: StringName in expected:
		var c := RunController.new()
		c.start(4)
		c.choose_order(HEROES)
		c.choose_card(c.state.offered[0])
		eq(c.set_light(mode), true)
		c.ignite()
		c.state.oil = 500
		var before := c.combat.light
		eq(c.buy(&"lente", 0), true)
		near(c.combat.light - before, Db.upgrade(&"lente").raggio_m if mode == &"larga" else 0.0, 0.001, "subito, " + mode)


## La luce si sceglie per nome: un numero non si può più scrivere.
func test_light_is_read_only() -> void:
	expect_error("sola lettura")
	var s := RunState.new_run(1)
	s.light = 5.0
	near(s.light, s.light_radius(&"larga"))


func test_home_bands() -> void:
	for id in HEROES:
		var s := _combat(id).state
		var other: StringName = {&"guardiano": &"cuore"}.get(id, &"bordo")
		eq(Abilities.home_bands(s, id), [Db.character(id).fascia], id)
		s.char_card = ALSO[id]
		eq(Abilities.home_bands(s, id), [Db.character(id).fascia, other], ALSO[id])
		near(Abilities.home_damage(s, other), Db.rules().fasce.bonus_danno * s.light_strength())
		s.round = 6
		ok(s.active() != id)
		eq(Abilities.home_bands(s, id), [Db.character(id).fascia], "%s: solo mentre combatte" % ALSO[id])


## Lo stesso colpo, a parità di tutto, dentro e fuori dalla fascia di chi combatte.
func test_home_damage() -> void:
	for id in HEROES:
		for mode: StringName in [&"stretta", &"media", &"larga"]:
			for with_card: bool in [false, true]:
				var c := _combat(id, mode, [ALSO[id]] if with_card else [])
				# Così si può colpire anche al buio, e la mira non dipende da dove sta il nemico.
				if id != &"becchino":
					c.state.cards.append(&"occhio_nel_buio")
				var homes := Abilities.home_bands(c.state, id)
				for r: float in [3.0, 5.0, 7.0, 9.0]:
					var e := _dummy(c, r)
					c.attacks = Attacks.new(c)
					var hits := _hits(c)
					var label := "%s, %s, carta %s, a %s m" % [id, mode, with_card, r]
					var band := Bands.at(r, c.state.light)
					eq(hits.size(), 1 if c.attacks.can_hit(e) else 0, label)
					if not hits.is_empty():
						var bonus: float = Db.rules().fasce.bonus_danno * Bands.strength(mode) if band in homes else 0.0
						near(hits[0].amount, Db.character(id).danno * (1.0 + bonus), 0.001, label)
					c.enemies.erase(e)


## Il bonus dipende da dove sta ognuno dei colpiti, non da chi si è mirato.
func test_home_damage_is_for_each_enemy() -> void:
	var bonus: float = Db.rules().fasce.bonus_danno
	var c := _combat(&"becchino", &"larga", [&"doppia_pala"])
	_dummy(c, PLACES.cuore)
	_dummy(c, PLACES.centro)
	var hits := _hits(c)
	near(hits[0].amount, Db.character(&"becchino").danno * (1.0 + bonus))
	near(hits[1].amount, Db.character(&"becchino").danno * Db.card(&"doppia_pala").quota_danno)
	c = _combat(&"guardiano")
	_dummy(c, PLACES.centro)
	_dummy(c, PLACES.bordo)
	hits = _hits(c)
	var blade := Abilities.blade_damage(c.state, 2)
	# Per primo chi ha scelto, sul Bordo.
	near(hits[0].amount, Db.character(&"guardiano").danno * (1.0 + blade + bonus))
	near(hits[1].amount, Db.character(&"guardiano").danno * (1.0 + blade))


func test_home_damage_within_the_cap() -> void:
	var c := _combat(&"becchino", &"stretta")
	Db.override("regole.fasce.bonus_danno", 5.0)
	_dummy(c, PLACES.cuore)
	near(_hits(c)[0].amount, Db.character(&"becchino").danno * Db.rules().limiti.moltiplicatore_colpo)
	Db.reset()


## La barra di chi combatte sale solo nella sua fascia, moltiplicata dalla forza.
func test_bars() -> void:
	var amounts := {&"becchino": Db.character(&"becchino").crescita.per_morte,
			&"veggente": Db.character(&"veggente").crescita.per_colpo,
			&"guardiano": Db.character(&"guardiano").crescita.per_morte}
	for id in HEROES:
		for mode: StringName in [&"stretta", &"media", &"larga"]:
			for with_card: bool in [false, true]:
				for r: float in [3.0, 5.0, 7.0, 9.0]:
					var c := _combat(id, mode, [ALSO[id]] if with_card else [])
					var home := Bands.at(r, c.state.light) in Abilities.home_bands(c.state, id)
					_fill_bar(c, r)
					var label := "%s, %s, carta %s, a %s m" % [id, mode, with_card, r]
					near(c.state.growth[id], amounts[id] * Bands.strength(mode) if home else 0.0, 0.0001, label)
					for other in HEROES:
						if other != id:
							eq(c.state.growth[other], 0.0, label + ": chi aiuta non cresce")


## Chiunque uccida: qui è un'esplosione, che firma con chi è attivo, su una larva appena nata.
func test_deaths_count_for_newborns_and_not_after_leaving_the_light() -> void:
	var c := _combat(&"becchino")
	var larva := c.spawn(&"larva", 0.0, PLACES.cuore)
	eq(larva.lit, false, "non c'è ancora stato un passo")
	_kill(c, larva)
	near(c.state.growth[&"becchino"], Abilities.anime_per_death(c.state), 0.0001)
	# La luce accorciata dal nemico conta: a 3,5 m con 3 m di luce è buio.
	c.light = 3.0
	_kill(c, _dummy(c, 3.5))
	near(c.state.growth[&"becchino"], Abilities.anime_per_death(c.state), 0.0001)


## Solo i colpi dati nel Centro contano, ma la serie continua anche fuori.
func test_visioni_follow_the_target() -> void:
	var c := _combat(&"veggente")
	var e := _dummy(c, PLACES.bordo)
	_advance(c, 1.05)
	eq(e.hits_in_row, 3)
	eq(c.state.growth[&"veggente"], 0.0)
	e.r = PLACES.centro
	_advance(c, 0.5)
	eq(e.hits_in_row, 4)
	near(c.state.growth[&"veggente"], Abilities.visioni_per_hit(c.state), 0.0001, "la serie era già cominciata")


func test_turno_di_notte_multiplies_veglia() -> void:
	for mode: StringName in [&"media", &"larga"]:
		var c := _combat(&"guardiano", mode, [&"turno_di_notte"])
		var on_edge := c.state.light - 0.5
		_kill(c, _dummy(c, on_edge))
		near(c.state.growth[&"guardiano"], Db.character(&"guardiano").crescita.per_morte * Bands.strength(mode)
				* Db.card(&"turno_di_notte").moltiplicatore, 0.0001, mode)
		_kill(c, _dummy(c, PLACES.cuore))
		near(c.state.growth[&"guardiano"], Abilities.veglia_per_death(c.state), 0.0001, "nel Cuore no")


## Una morte per chi cresce con le morti, due colpi di seguito per la Veggente.
func _fill_bar(c: Combat, r: float) -> void:
	if c.state.active() != &"veggente":
		_kill(c, _dummy(c, r))
		return
	# Anche al buio: lì si colpisce, ma non è una fascia.
	c.state.cards.append(&"occhio_nel_buio")
	_dummy(c, r)
	_advance(c, 0.55)
