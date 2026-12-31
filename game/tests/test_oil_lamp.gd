extends TestCase
## La lampada assetata: la luce che si paga, il Centro che si sposta, le sue sfide e l'Ampolla d'olio.

const MAP := &"lampada_assetata"
const NIGHT := 102
const TEAM: Array[StringName] = [&"becchino", &"guardiano"]


func test_map() -> void:
	eq([Maps.number(&"luce_falsa"), Maps.number(MAP)], [101, NIGHT], "i salvataggi tengono il numero")
	eq(Nights.bosses(NIGHT), [&"banco", &"soffio"] as Array[StringName])
	eq(Play.rule_lines(NIGHT).size(), 3)
	for number in 40:
		var s := _run(number)
		for round in range(1, 11):
			s.round = round
			for group: Dictionary in RoundGen.generate(s).groups:
				ok(&"granchio" not in group.enemies, "niente Granchi")


func test_price() -> void:
	var s := _run(1)
	eq([1, 3, 5, 6, 8, 10].map(func(round: int) -> int: return OilLamp.price(s, &"media", round)), [1, 7, 20, 29, 51, 80])
	eq([1, 3, 5, 6, 8, 10].map(func(round: int) -> int: return OilLamp.price(s, &"larga", round)), [2, 14, 40, 58, 102, 160])
	eq(OilLamp.price(s, &"stretta", 10), 0)
	s.upgrades[&"lente"] = 5
	eq([OilLamp.price(s, &"media", 10), OilLamp.price(s, &"larga", 10)], [80, 240], "anche i metri della Lente")
	for night: int in [0, 9, 101]:
		eq(OilLamp.price(RunState.new_run(1, night), &"larga", 10), 0)


func test_pays_once() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _at(5, store)
	c.state.oil = 100
	c.set_light(&"media")
	eq(c.state.oil, 100, "scegliere non costa")
	c.ignite()
	eq([c.state.oil, c.state.light_mode], [80, &"media"])
	eq(c.ignite(), false)
	for steps: int in [0, 60]:
		for i in steps:
			c.combat.step()
		c.save_fight()
		var again := RunController.new(SaveStore.new(temp_dir()))
		eq(again.resume(RunState.Kind.MAP), true, store.last_error)
		eq(again.state.to_dict(), c.state.to_dict(), "ripresa dopo %d passi" % steps)


## Chi vuole una luce che non può pagare ne accende una più stretta, ma al round dopo torna a volere la sua.
func test_steps_down_and_comes_back() -> void:
	var c := _at(5)
	for case: Array in [[40, &"larga", 0], [39, &"media", 19], [20, &"media", 0], [19, &"stretta", 19], [0, &"stretta", 0]]:
		c = _at(5)
		c.state.oil = case[0]
		eq([c.state.light_mode, OilLamp.affordable(c.state)], [&"larga", case[1]])
		c.ignite()
		eq([c.state.light_mode, c.state.oil], [case[1], case[2]])
	near(c.combat.light, 4.0)
	_win_round(c)
	eq([c.state.lights_used, c.state.light_mode, c.state.map.wanted], [[&"stretta"] as Array[StringName], &"larga", &""])
	c = _at(5)
	c.state.oil = 10
	c.set_light(&"media")
	c.ignite()
	_win_round(c)
	eq(c.state.light_mode, &"media")


func test_centre_moves_to_the_last_lit_band() -> void:
	var s := _run(1)
	s.char_order.assign([&"veggente", &"guardiano"])
	s.phase = &"prep"
	for case: Array in [[&"stretta", &"cuore"], [&"media", &"bordo"], [&"larga", &""]]:
		s.light_mode = case[0]
		eq(Bands.stand_in(s), case[1])
		var homes: Array[StringName] = [&"centro"]
		if case[1] != &"":
			homes.append(case[1])
		eq(Abilities.home_bands(s, &"veggente"), homes)
		s.char_order.reverse()
		eq([Abilities.is_passive_on(s, &"veggente"), Abilities.helping_band(s, &"veggente")], [true, homes[-1]])
		s.char_order.reverse()
	s.light_mode = &"stretta"
	eq(Abilities.is_passive_on(s, &"guardiano"), false, "il Bordo resta il Bordo")
	# Una carta che dà il Centro dà anche la sua vece.
	s.char_order.assign([&"cerusico", &"guardiano"])
	s.char_card = &"ricucire"
	s.light_mode = &"media"
	eq(&"bordo" in Abilities.home_bands(s, &"cerusico"), &"centro" in Abilities.home_bands(s, &"cerusico"))
	var free := RunState.new_run(1)
	free.char_order.assign([&"veggente", &"guardiano", &"becchino"])
	free.light_mode = &"media"
	eq([Bands.stand_in(free), Abilities.home_bands(free, &"veggente")], [&"", [&"centro"] as Array[StringName]])


## La Veggente che aiuta segna sul Bordo con la Media e nel Cuore con la Stretta.
func test_marks_where_the_centre_is() -> void:
	for case: Array in [[&"stretta", 3.0, true], [&"media", 5.0, true], [&"media", 3.0, false], [&"larga", 5.0, true], [&"larga", 7.0, false]]:
		var e := _combat_at(case[0], case[1], [&"guardiano", &"veggente"])
		e.c.step()
		eq(e.c.is_marked(e.e), case[2], str(case))


func test_challenges() -> void:
	var s := _run(3)
	s.phase = &"prep"
	eq(_states(s), [&"open", &"open", &"open"])
	s.upgrades[&"riserva"] = 1
	eq(_states(s), [&"open", &"failed", &"open"])
	s.upgrades[&"riserva"] = 0
	s.round = 10
	s.light_mode = &"media"
	eq(_states(s)[2], &"open", "si può ancora scegliere")
	s.phase = &"combat"
	eq(_states(s)[2], &"failed")
	s.light_mode = &"larga"
	eq(_states(s)[2], &"open")
	s.phase = &"won"
	eq(_states(s), [&"done", &"done", &"done"])
	s.phase = &"lost"
	eq(_states(s), [&"failed", &"failed", &"failed"])


## Volerla non basta: conta quella che l'olio ha pagato.
func test_wide_must_be_really_lit() -> void:
	for case: Array in [[159, &"failed"], [160, &"done"]]:
		var c := _at(10)
		c.state.oil = case[0]
		c.ignite()
		_win_round(c)
		eq([c.state.phase, Maps.progress(c.state, &"larga_finale").state], [&"won", case[1]])


func test_impossible_saves() -> void:
	var c := _at(5)
	c.ignite()
	var good := c.state.to_dict()
	eq(Maps.is_possible(good), true)
	for wrong: Callable in [
			func(d: Dictionary) -> void: d.map.wanted = &"altra",
			func(d: Dictionary) -> void: d.phase = &"prep",
			func(d: Dictionary) -> void: d.night = 101]:
		var data := good.duplicate(true)
		wrong.call(data)
		eq(Maps.is_possible(data), false)
	# Una prova cominciata prima che la luce si pagasse.
	var old := _run(1).to_dict()
	old.map.erase("wanted")
	RunState.fill_later(old)
	eq(old.map.wanted, &"")


func test_ampolla_is_in_hand_from_the_start() -> void:
	var c := RunController.new()
	c.start(4, NIGHT)
	eq([c.state.artifact, c.state.seen_artifacts], [&"ampolla", [] as Array[StringName]])
	for night: int in [0, 101]:
		c.start(4, night)
		eq(c.state.artifact, &"")
	var offered := {}
	for number in 60:
		var s := _run(number)
		s.round = 8
		s.artifact = &"campana"
		Artifacts.offer(s)
		offered[&"ampolla" in s.offered_artifacts] = true
		var free := RunState.new_run(number)
		free.char_order.assign([&"becchino", &"guardiano", &"veggente"])
		free.round = 3
		Artifacts.offer(free)
		ok(&"ampolla" not in free.offered_artifacts, "non ancora vinta")
	ok(true in offered, "lasciata, può tornare")


func test_ampolla_lights_the_dark() -> void:
	var x := _combat_at(&"stretta", 7.0, [&"becchino", &"guardiano"])
	x.c.step()
	eq([x.e.lit, x.c.use_artifact()], [false, true])
	for i in roundi(6.0 / Combat.TICK) - 1:
		x.c.step()
		near(x.c.light, 8.0)
	eq([x.e.lit, x.c.attacks.can_trap(x.e)], [true, true])
	near(x.c.state.light_strength(), 2.0)
	x.c.step()
	x.c.step()
	near(x.c.light, 4.0)
	eq(x.c.use_artifact(), false, "una volta per round")


## Dove arriva solo l'Ampolla chi aiuta non agisce, e non spreca la sua volta: la Risacca scatta poi sul Bordo vero.
func test_helpers_wait_for_the_real_light() -> void:
	var x := _combat_at(&"media", 7.0, [&"becchino", &"guardiano"])
	x.c.step()
	x.c.use_artifact()
	x.c.step()
	eq([x.e.lit, x.e.was_pushed, x.e.bands_entered], [true, false, [] as Array[StringName]])
	x.e.r = 5.5
	x.c.step()
	eq([x.e.was_pushed, x.e.bands_entered], [true, [&"bordo"] as Array[StringName]])
	var y := _combat_at(&"media", 7.0, [&"guardiano", &"veggente"])
	y.c.step()
	y.c.use_artifact()
	y.c.step()
	eq(y.c.is_marked(y.e), false)


func test_ampolla_is_kept_when_useless() -> void:
	var x := _combat_at(&"larga", 9.0, [&"becchino", &"guardiano"])
	x.c.step()
	eq([x.c.use_artifact(), x.c.artifact_used, Artifacts.why_not(x.c)], [false, false, "artefatti.ampolla.inutile.larga"])
	var y := _combat_at(&"media", 5.0, [&"becchino", &"guardiano"])
	y.c.step()
	eq([y.c.use_artifact(), Artifacts.why_not(y.c)], [false, "artefatti.ampolla.inutile"])
	# Il Soffio accorcia la Larga: adesso serve, e torna a 8 metri.
	var z := _combat_at(&"larga", 7.0, [&"becchino", &"guardiano"])
	var boss: Enemy = z.c.spawn(&"soffio", 2.0, 7.5)
	boss.is_blowing = true
	z.c.refresh_light()
	ok(z.c.light < 7.0, "accorciata a %.1f" % z.c.light)
	eq(z.c.use_artifact(), true)
	z.c.refresh_light()
	near(z.c.light, 8.0)


func test_ampolla_works_alone_when_in_danger() -> void:
	var x := _combat_at(&"stretta", 6.0, [&"becchino", &"guardiano"])
	x.c.state.hp = 0.29 * x.c.state.max_hp()
	x.c.step()
	eq(x.c.artifact_used, true)


## Luce pulita, se i suoi due aiutano e basta, resta sul Bordo della luce scelta.
func test_helpers_card_stays_on_the_real_edge() -> void:
	var s := RunState.new_run(1)
	s.char_order.assign([&"becchino", &"guardiano", &"cerusico"])
	s.cards.append(&"luce_pulita")
	s.light_mode = &"media"
	s.artifact = &"ampolla"
	s.phase = &"combat"
	var c := Combat.new(s, {groups = [], bosses = []})
	var near_e := c.spawn(&"naufrago", 0.0, 5.5)
	var far_e := c.spawn(&"naufrago", 2.0, 7.6)
	for e: Enemy in [near_e, far_e]:
		e.was_pushed = true
		e.max_hp = 1e6
		e.hp = 1e6
	c.step()
	eq(c.use_artifact(), true)
	c.step()
	ok(near_e.slow > 0.2, "sul Bordo vero")
	eq(far_e.slow, 0.0)
	s.char_order.assign([&"guardiano", &"becchino", &"cerusico"])
	eq([c._slow(near_e), c._slow(far_e) > 0.2], [0.0, true], "chi combatte segue la luce")


func _combat_at(mode: StringName, r: float, team: Array) -> Dictionary:
	var s := _run(1)
	s.char_order.assign(team)
	s.light_mode = mode
	s.artifact = &"ampolla"
	s.phase = &"combat"
	var c := Combat.new(s, {groups = [], bosses = []})
	var e := c.spawn(&"naufrago", 0.0, r)
	e.max_hp = 1e6
	e.hp = 1e6
	return {c = c, e = e}


func _run(number: int) -> RunState:
	var s := RunState.new_run(number, NIGHT)
	s.char_order = TEAM.duplicate()
	return s


func _at(round: int, store: SaveStore = null) -> RunController:
	var c := RunController.new(store)
	c.start(1, NIGHT)
	c.choose_order(TEAM)
	c.choose_card(c.state.offered[0])
	c.state.round = round
	return c


func _win_round(c: RunController) -> void:
	c.combat.won = true
	c.combat.finished = true
	c.finish_combat()


func _states(s: RunState) -> Array:
	return Maps.challenges(MAP).map(func(challenge: StringName) -> StringName: return Maps.progress(s, challenge).state)
