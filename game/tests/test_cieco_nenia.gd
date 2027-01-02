extends BandsCase
## Il Cieco contro la Nenia: il buio che fa lui, il canto che ferma tutto, e chi si rialza.

const ME := &"cieco"
const HER := Veil.SINGER

var _arena: Arena


## Il canto ferma anche la lampada: resta spenta quanto manca, e l'attesa non va avanti. Spegni chiesto adesso vale dopo.
func test_the_song_stops_the_lamp() -> void:
	var c := _with_her(5.0)
	c.attacks.obey({kind = &"spegni"})
	_advance(c, 1.0)
	eq(c.attacks.is_lamp_off(), true)
	var left := c.attacks._lamp_off_ticks
	_sing(c)
	eq([c.attacks.is_lamp_off(), c.light], [true, 0.0])
	left = c.attacks._lamp_off_ticks
	_advance(c, 2.0)
	eq([c.attacks._lamp_off_ticks, c.light], [left, 0.0], "il buio non passa")
	_advance(c, 0.5 + left * TICK + TICK)
	eq(c.attacks.is_lamp_off(), false)
	c = _with_her(5.0)
	_sing(c)
	eq(c.attacks.can_obey({kind = &"spegni"}), true)
	c.attacks.obey({kind = &"spegni"})
	_advance(c, 2.0)
	eq(c.attacks.is_lamp_off(), false)
	_advance(c, 0.5 + TICK)
	eq(c.attacks.is_lamp_off(), true, "appena il mondo riparte")
	c = _with_her(5.0)
	c.attacks._lamp_t = 10.0
	_sing(c)
	var wait := c.attacks._lamp_t
	_advance(c, 2.0)
	eq(c.attacks._lamp_t, wait, "la ricarica aspetta")


## A lampada spenta si volta e si allontana come gli altri boss, ma il canto arriva quando deve: spegnere non lo annulla.
func test_she_walks_back_but_still_sings() -> void:
	var c := _with_her(5.0)
	c.attacks.obey({kind = &"spegni"})
	_advance(c, 2 * TICK)
	var her := c.veil.singer
	var at := her.r
	_advance(c, 1.0)
	near(her.r - at, her.data.velocita * 1.0, 0.03)
	c.veil.fallen.append(&"naufrago")
	c.veil.sing_in(0.5)
	_advance(c, 0.5)
	eq(her.is_singing, true)
	at = her.r
	_advance(c, 2.0)
	eq(her.r, at, "canta ferma")
	_advance(c, 1.0)
	eq([her.songs, c.attacks.is_lamp_off()], [1, true])
	ok(her.r > at, "poi torna ad allontanarsi")


## Chi si è rialzato ha già pagato: morendo ancora nel buio non riempie il Silenzio e non fa scattare le carte.
func test_the_risen_pay_nothing_in_the_dark() -> void:
	var cards: Array[StringName] = [&"sepolti_al_buio", &"bende_nere", &"pesca_notturna"]
	for card in cards:
		var partner: StringName = Db.card(card).di.filter(func(id: StringName) -> bool: return id != ME)[0]
		var c := _with_team([ME, partner, &"veggente"], &"stretta", [card])
		c.attacks._attack_t = INF
		c.state.hp = 50.0
		for has_risen: bool in [false, true]:
			var before := [c.state.growth[ME], c.state.growth[partner], c.state.oil, c.state.hp]
			for i in 3:
				var e := _dummy(c, 8.5)
				e.has_risen = has_risen
				_kill(c, e)
			var after := [c.state.growth[ME], c.state.growth[partner], c.state.oil, c.state.hp]
			if has_risen:
				eq(after, before, "%s: niente da chi si è rialzato" % card)
			else:
				ok(after[0] > before[0] and after != before, card)


## Nel buio che fa lui si vedono i suoi occhi, le crepe e chi è nel velo, e niente a quadretti. Mentre canta guarda il faro.
func test_she_shows_in_the_dark() -> void:
	var c := _with_her(5.0)
	for i in 4:
		c.veil.fallen.append(&"naufrago")
	c.veil.singer.songs = 1
	var tree := Engine.get_main_loop() as SceneTree
	_arena = load("res://view/arena.tscn").instantiate()
	tree.root.add_child(_arena)
	await tree.process_frame
	_arena.set_process(false)
	_arena.bind(c)
	c.attacks.obey({kind = &"spegni"})
	for i in 30:
		if i % 3 == 0:
			c.step()
		_show(c)
	var view: EnemyView = _arena.views[c.veil.singer.uid]
	eq([c.light, view.is_turned_away()], [0.0, true])
	for part: CanvasItem in [view._wax._light, _arena._veil]:
		ok(part.is_visible_in_tree() and part.material != EnemyView.BODY_MATERIAL and part.self_modulate.a == 1.0, "si vede anche al buio")
	eq([view.eyes.self_modulate.a, view._aside, view._wax.flipped], [0.0, null, view.position.x < 0.0], "si gira tutta intera")
	c.veil.sing_in(0.0)
	c.step()
	_show(c)
	eq(view.is_turned_away(), false)
	# Anche chi si rialza nel buio si volta: gli occhi, a metà, solo da quando è in piedi.
	_advance(c, c.veil.singer.data.canta.dura_s + 2 * TICK)
	_show(c)
	var risen: EnemyView = _arena.views[c.enemies[-1].uid]
	ok(c.enemies[-1].has_risen and risen.is_veiled())
	for i in 15:
		_arena.advance(1.0 / 60.0)
	eq(risen.eyes.self_modulate.a, 0.0)
	_arena.free()


## Il simulatore fa gli stessi conti in fretta: con tutti e due deve dare lo stesso combattimento.
func test_fast_combat_is_the_same() -> void:
	for team: Array in [[ME, &"becchino", &"veggente"], [&"cerusico", ME, &"pescatore"], [ME, &"guardiano", &"cerusico"]]:
		var results: Array = []
		for fast: bool in [false, true]:
			var s := RunState.new_run(12)
			s.char_order.assign(team)
			s.boss_order.assign([&"banco", HER, &"soffio"])
			s.round = 10
			for card in Db.ids(&"carte"):
				if Db.card(card).tipo == &"sincronia" and Db.card(card).di.all(func(hero: StringName) -> bool: return hero in team):
					s.cards.append(card)
			var c: Combat = FastController.FastCombat.new(s, RoundGen.generate(s)) if fast else Combat.new(s, RoundGen.generate(s))
			while not c.finished:
				c.step()
			results.append([c.tick, c.t, s.hp, s.growth, s.eyes, s.oil, c.repaired, c.won])
		eq(results[0], results[1], str(team))


# --- Aiuti ---

func _with_her(r: float) -> Combat:
	var c := _with_team([ME, &"becchino", &"veggente"], &"larga", [])
	c.attacks._attack_t = INF
	c.spawn(HER, 0.7, r)
	c.step()
	return c


func _sing(c: Combat) -> void:
	c.veil.fallen.append(&"naufrago")
	c.veil.sing_in(0.0)
	c.step()
	eq(c.veil.is_hushed(), true)


func _show(c: Combat) -> void:
	_arena.react(c.events)
	c.events.clear()
	_arena.sync(1.0)
	_arena.advance(1.0 / 60.0)
