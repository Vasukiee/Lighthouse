extends TestCase
## Le fasi della partita. I valori attesi sono quelli decisi per il gioco.
## Quasi tutti i combattimenti si chiudono d'ufficio: qui conta ciò che succede intorno.

const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const GUARDIANO_FIRST: Array[StringName] = [&"guardiano", &"becchino", &"veggente"]
const GUARDIANO_SECOND: Array[StringName] = [&"becchino", &"guardiano", &"veggente"]


func test_full_run_phases() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	c.start(4)
	eq(c.state.phase, &"order")
	_check_saved(store, c)
	eq(c.choose_order(ORDER), true)
	for number in range(1, 16):
		eq(c.state.round, number)
		if number in [1, 6, 11]:
			eq(c.state.phase, &"card", "round %d" % number)
			eq(c.state.offered.size(), 3)
			_check_saved(store, c)
			eq(c.choose_card(c.state.offered[number % 3]), true)
		eq(c.state.phase, &"prep", "round %d" % number)
		eq(c.combat, null)
		_check_saved(store, c)
		eq(c.ignite(), true)
		eq(c.state.phase, &"combat", "round %d" % number)
		_check_saved(store, c)
		_win(c)
	eq(c.state.phase, &"won")
	eq(c.state.round, 15)
	eq(c.combat, null)
	eq(store.load_run(), {})
	eq(store.last_error, "")
	eq(store.history(), [{
		outcome = &"won", order = ORDER, cards = c.state.stats.cards_taken, stats = c.state.stats,
	}])
	eq(c.state.stats.cards_taken.size(), 3)


func test_defeat() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(ORDER, store)
	c.state.hp = 1.0
	c.ignite()
	c.combat.attackers_enabled = false
	_play(c)
	eq(c.combat.won, false)
	eq(c.finish_combat(), true)
	eq(c.state.phase, &"lost")
	eq(c.state.oil, 20, "niente olio di fine round")
	near(c.state.hp, 0.0)
	eq(store.load_run(), {})
	eq(store.history().size(), 1)
	eq(store.history()[0].outcome, &"lost")
	eq(store.profile().diary, [], "il round non è finito")
	eq(c.finish_combat(), false)
	eq(store.history().size(), 1)


func test_wrong_phase_does_nothing() -> void:
	var c := RunController.new()
	eq(_accepted(c, []), [], "prima di iniziare")
	c.start(4)
	eq(_accepted(c, ["choose_order"]), [], "order")
	c.choose_order(ORDER)
	eq(_accepted(c, ["choose_card"]), [], "card")
	c.choose_card(c.state.offered[0])
	eq(_accepted(c, ["buy", "set_light", "ignite"]), [], "prep")
	c.ignite()
	c.state.oil = 100
	eq(_accepted(c, ["buy"]), [], "combat non ancora finito")
	c.combat.finished = true
	eq(_accepted(c, ["finish_combat"]), [], "combat finito")
	c.finish_combat()
	eq(c.state.phase, &"lost")
	eq(_accepted(c, []), [], "lost")
	c.abandon()
	eq(_accepted(c, []), [], "abbandonata")


func test_double_tap() -> void:
	var c := RunController.new()
	c.start(4)
	c.choose_order(ORDER)
	var card := c.state.offered[0]
	eq(c.choose_card(card), true)
	eq(c.choose_card(card), false)
	eq(c.state.stats.cards_taken, [card])
	c.state.oil = 100
	eq(c.buy(&"mura", 0), true)
	eq(c.buy(&"mura", 0), false)
	eq(c.state.upgrades[&"mura"], 1)
	eq(c.state.oil, 80)
	eq(c.state.stats.upgrades_bought, [&"mura"])
	eq(c.ignite(), true)
	var combat := c.combat
	eq(c.ignite(), false)
	ok(c.combat == combat, "il combattimento non ricomincia")


func test_order_must_be_the_three_characters() -> void:
	var c := RunController.new()
	c.start(4)
	var wrong: Array = [
		[], [&"becchino"], [&"becchino", &"veggente"], [&"becchino", &"veggente", &"veggente"],
		[&"becchino", &"veggente", &"palombaro"], [&"becchino", &"veggente", &"guardiano", &"becchino"],
	]
	for ids: Array in wrong:
		eq(c.choose_order(Array(ids, TYPE_STRING_NAME, &"", null)), false, str(ids))
		eq(c.state.phase, &"order")
		eq(c.state.char_order, [])
	eq(c.choose_order(GUARDIANO_SECOND), true)
	eq(c.state.char_order, GUARDIANO_SECOND)


func test_card_must_be_offered() -> void:
	var c := RunController.new()
	c.start(4)
	c.choose_order(ORDER)
	var other := Db.ids(&"carte").filter(func(id: StringName) -> bool: return id not in c.state.offered)
	eq(c.choose_card(other[0]), false)
	eq(c.state.phase, &"card")
	eq(c.state.stats.cards_taken, [])


func test_buy() -> void:
	var c := _in_prep(ORDER)
	c.state.oil = 19
	eq(c.buy(&"mura", 0), false, "olio insufficiente")
	eq(c.state.oil, 19)
	c.state.oil = 20
	c.state.hp = 95.0
	eq(c.buy(&"mura", 0), true)
	eq(c.state.oil, 0)
	near(c.state.hp, 115.0)
	c.state.oil = 500
	eq(c.buy(&"mura", 2), false, "livello diverso da quello mostrato")
	for level: int in [-1, 0, 5]:
		eq(c.buy(&"torre", level), false, "id sconosciuto, livello %d" % level)
	c.state.upgrades[&"mura"] = 5
	eq(c.buy(&"mura", 5), false, "livello massimo")
	eq(c.state.oil, 500)
	eq(c.buy(&"lente", 0), true)
	near(c.state.max_light(), 6.6)


func test_mura_with_vetro_incrinato() -> void:
	var c := _in_prep(ORDER)
	c.state.cards.append(&"vetro_incrinato")
	c.state.hp = 60.0
	c.state.oil = 20
	eq(c.buy(&"mura", 0), true)
	near(c.state.hp, 72.0, 0.001, "mai oltre il massimo")


func test_light_is_clamped() -> void:
	var c := _in_prep(ORDER)
	eq(c.set_light(2.0), true)
	near(c.state.light, 4.0)
	eq(c.set_light(99.0), true)
	near(c.state.light, c.state.max_light())
	eq(c.set_light(5.3), true)
	near(c.state.light, 5.3)
	c.state.light = 99.0
	c.ignite()
	near(c.state.light, 6.0)
	near(c.combat.light, 6.0)


func test_end_of_round() -> void:
	var c := _in_prep(ORDER)
	c.state.upgrades[&"riserva"] = 2
	c.state.upgrades[&"riparazione"] = 1
	c.state.hp = 50.0
	c.state.oil = 3
	_win_round(c)
	eq(c.state.oil, 35)
	near(c.state.hp, 59.0)
	eq(c.state.round, 2)
	c.state.hp = 97.0
	_win_round(c)
	near(c.state.hp, 100.0, 0.001, "mai oltre il massimo")


func test_debito_lasts_five_rounds() -> void:
	var c := RunController.new()
	c.start(4)
	c.choose_order(ORDER)
	c.state.offered[2] = &"debito"
	c.choose_card(&"debito")
	eq(c.state.oil, 100)
	c.state.upgrades[&"riserva"] = 1
	for number in range(1, 6):
		_win_round(c)
		eq(c.state.oil, 100, "round %d" % number)
		eq(c.state.debt_rounds, 5 - number)
	c.choose_card(c.state.offered[0])
	var oil := c.state.oil
	_win_round(c)
	eq(c.state.oil, oil + 26)
	eq(c.state.debt_rounds, 0)


func test_olio_nero_end_of_round() -> void:
	var c := _in_prep(ORDER)
	c.state.cards.append(&"olio_nero")
	c.state.upgrades[&"riparazione"] = 3
	c.state.hp = 50.0
	_win_round(c)
	near(c.state.hp, 50.0)
	eq(c.state.oil, 40, "l'olio arriva lo stesso")
	eq(c.buy(&"mura", 0), true)
	near(c.state.hp, 70.0)


func test_light_after_stoppino() -> void:
	var c := _in_prep(GUARDIANO_FIRST)
	c.state.char_card = &"stoppino_corto"
	c.state.round = 5
	c.set_light(3.0)
	near(c.state.light, 3.0)
	_win_round(c)
	eq(c.state.round, 6)
	eq(c.state.phase, &"card")
	near(c.state.light, 4.0)
	eq(c.state.char_card, &"", "la carta di chi esce non vale più")


func test_disciplina() -> void:
	# [luce, carta, crescita attesa]
	for case: Array in [[5.0, &"", 0.25], [5.1, &"", 0.0], [5.0, &"turno_di_notte", 0.5], [5.1, &"turno_di_notte", 0.0]]:
		var c := _in_prep(GUARDIANO_FIRST)
		c.state.char_card = case[1]
		c.set_light(case[0])
		_win_round(c)
		near(c.state.growth[&"guardiano"], case[2], 0.001, str(case))
	var full := _in_prep(GUARDIANO_FIRST)
	full.state.growth[&"guardiano"] = 0.9
	full.set_light(4.0)
	_win_round(full)
	near(full.state.growth[&"guardiano"], 1.0)
	var support := _in_prep(ORDER)
	support.set_light(4.0)
	_win_round(support)
	near(support.state.growth[&"guardiano"], 0.0, 0.001, "in supporto non cresce")
	near(support.state.growth[&"becchino"], 0.0)


## L'ultimo round di un blocco conta ancora per chi sta uscendo.
func test_disciplina_on_last_round_of_block() -> void:
	var c := _in_prep(GUARDIANO_FIRST)
	c.state.char_card = &"turno_di_notte"
	c.state.round = 5
	c.set_light(4.0)
	_win_round(c)
	near(c.state.growth[&"guardiano"], 0.5)


func test_diary() -> void:
	var store := SaveStore.new(temp_dir())
	store.save_profile({diary = [&"naufrago"], settings = {volume = 0.5}})
	var c := _in_prep(ORDER, store)
	c.state.round = 5
	c.state.boss_order = [&"banco", &"soffio", &"palombaro"]
	c.ignite()
	var expected := {&"naufrago": true, &"banco": true, &"larva": true}
	for group: Dictionary in RoundGen.generate(c.state).groups:
		for id: StringName in group.enemies:
			expected[id] = true
	eq(store.profile().diary, [&"naufrago"], "solo a round finito")
	_win(c)
	var diary: Array = store.profile().diary
	for id: StringName in expected:
		eq(diary.count(id), 1, id)
	eq(diary.size(), expected.size())
	eq(store.profile().settings, {volume = 0.5})


## Le larve di un Grappolo contano come comparse.
func test_diary_grappolo() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(ORDER, store)
	c.state.round = 4
	_win_round(c)
	ok(&"grappolo" in store.profile().diary)
	ok(&"larva" in store.profile().diary)


func test_resume_everywhere() -> void:
	var store := SaveStore.new(temp_dir())
	var c := RunController.new(store)
	eq(c.resume(), false, "niente da riprendere")
	c.start(8)
	_check_resume(store, c, &"order")
	c.choose_order(ORDER)
	_check_resume(store, c, &"card")
	c.choose_card(c.state.offered[1])
	_check_resume(store, c, &"prep")
	c.buy(&"mura", 0)
	_check_resume(store, c, &"prep")
	c.set_light(4.7)
	_check_resume(store, c, &"prep")
	c.ignite()
	_check_resume(store, c, &"combat")
	c.state.round = 5
	_win(c)
	_check_resume(store, c, &"card")


func test_resume_combat_same_result() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(ORDER, store)
	c.state.round = 10
	c.state.upgrades[&"mura"] = 5
	c.state.hp = 200.0
	c.set_light(4.0)
	c.ignite()
	var at_ignite := c.state.to_dict()
	for i in 400:
		c.combat.step()
	ok(c.state.to_dict() != at_ignite, "a metà qualcosa è già cambiato")
	at_ignite.fight = {tick = 0, purchases = []}
	eq(store.load_run(), at_ignite, "da solo il combattimento in corso non si salva")
	var resumed := RunController.new(store)
	eq(resumed.resume(), true)
	near(resumed.combat.t, 0.0)
	for controller: RunController in [resumed, c]:
		_play(controller)
	eq(resumed.combat.won, c.combat.won)
	ok(c.state.hp < 200.0, "il faro è stato colpito")
	near(resumed.state.hp, c.state.hp, 0.0)
	eq(resumed.state.oil, c.state.oil)
	resumed.finish_combat()
	c.finish_combat()
	eq(resumed.state.to_dict(), c.state.to_dict())


func test_abandon() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(ORDER, store)
	c.ignite()
	c.abandon()
	eq(c.state, null)
	eq(c.combat, null)
	eq(store.load_run(), {})
	eq(store.history(), [], "una partita abbandonata non ha un esito")
	eq(c.resume(), false)


func test_changed_after_every_accepted_action() -> void:
	var c := RunController.new()
	var phases: Array[StringName] = []
	var note := func() -> void: phases.append(c.state.phase)
	c.changed.connect(note)
	c.start(4)
	c.choose_order(ORDER)
	c.choose_order(ORDER)
	c.choose_card(c.state.offered[0])
	c.set_light(5.0)
	c.buy(&"mura", 0)
	c.buy(&"mura", 0)
	c.ignite()
	c.finish_combat()
	_win(c)
	eq(phases, [&"order", &"card", &"prep", &"prep", &"prep", &"combat", &"prep"])
	# La funzione tiene in vita il controller, che tiene in vita lei.
	c.changed.disconnect(note)


## Un round giocato davvero, senza carte: con la luce stretta il Becchino uccide abbastanza vicino.
func test_anime_grow_from_first_round() -> void:
	var growth: Array[float] = []
	for light: float in [5.0, 6.0]:
		var c := _in_prep(ORDER)
		c.set_light(light)
		c.ignite()
		_play(c)
		eq(c.combat.won, true, "luce a %s m" % light)
		c.finish_combat()
		growth.append(c.state.growth[&"becchino"])
	ok(growth[0] > 0.1, "luce a 5 m: %s" % growth[0])
	ok(growth[1] < growth[0], "luce a 6 m: %s, a 5 m: %s" % [growth[1], growth[0]])


## Una partita in preparazione al round 1, senza carte.
func _in_prep(order: Array[StringName], store: SaveStore = null) -> RunController:
	var c := RunController.new(store)
	c.start(4)
	c.choose_order(order)
	c.choose_card(c.state.offered[0])
	c.state.char_card = &""
	return c


func _win_round(c: RunController) -> void:
	eq(c.ignite(), true)
	_win(c)


## Chiude il combattimento con una vittoria, senza giocarlo.
func _win(c: RunController) -> void:
	c.combat.finished = true
	c.combat.won = true
	eq(c.finish_combat(), true)


func _play(c: RunController) -> void:
	while not c.combat.finished:
		c.combat.step()


func _check_saved(store: SaveStore, c: RunController) -> void:
	var expected := c.state.to_dict()
	if c.state.phase == &"combat":
		expected.fight = {tick = 0, purchases = []}
	eq(store.load_run(), expected, "salvataggio in fase %s" % c.state.phase)


func _check_resume(store: SaveStore, c: RunController, phase: StringName) -> void:
	eq(c.state.phase, phase)
	var resumed := RunController.new(store)
	eq(resumed.resume(), true, phase)
	eq(resumed.state.to_dict(), c.state.to_dict(), phase)
	eq(resumed.combat != null, phase == &"combat", phase)


## Prova le azioni, tranne `allowed`: restituisce quelle accettate o che hanno cambiato qualcosa.
func _accepted(c: RunController, allowed: Array) -> Array[String]:
	var card: StringName = c.state.offered[0] if c.state != null and not c.state.offered.is_empty() else &"debito"
	var actions := {
		"choose_order": c.choose_order.bind(ORDER),
		"choose_card": c.choose_card.bind(card),
		"buy": c.buy.bind(&"mura", 0),
		"set_light": c.set_light.bind(4.5),
		"ignite": c.ignite,
		"finish_combat": c.finish_combat,
	}
	var result: Array[String] = []
	for name: String in actions:
		if name in allowed:
			continue
		var before: Variant = c.state.to_dict() if c.state != null else null
		var accepted: bool = actions[name].call()
		if accepted or (c.state != null and c.state.to_dict() != before):
			result.append(name)
	return result
