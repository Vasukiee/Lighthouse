extends TestCase
## I giocatori automatici e il giro di partita del simulatore.

const Simulate := preload("res://sim/simulate.gd")
const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]


## Annota quando gli si chiede di comprare: 0 è la preparazione, poi i passi di combattimento.
class ShopLog extends BotReasoned:
	var ticks: Array[int] = []

	func shop(c: RunController) -> void:
		ticks.append(0 if c.combat == null else c.combat.tick)
		super(c)


func test_same_seed_same_outcome() -> void:
	for make: Callable in [
		func() -> RefCounted: return BotReasoned.new(),
		func() -> RefCounted: return BotRandom.new(7),
	]:
		var first := _play(3, make.call())
		eq(_play(3, make.call()).state.to_dict(), first.state.to_dict())
		ok(_play(4, make.call()).state.to_dict() != first.state.to_dict(), "un altro seme dà un'altra partita")


func test_random_depends_on_its_seed() -> void:
	ok(_play(3, BotRandom.new(7)).state.to_dict() != _play(3, BotRandom.new(8)).state.to_dict())


func test_bots_do_not_see_the_round() -> void:
	for file: String in ["bot_random", "bot_reasoned", "bot_attentive", "bot_one_random"]:
		var source := FileAccess.get_file_as_string("res://sim/%s.gd" % file)
		ok(not source.is_empty(), file)
		ok("generate" not in source, file)
		ok(".combat" not in source, file)


func test_reasoned_ranks_every_card() -> void:
	var ranking := BotReasoned.new().ranking.duplicate()
	var cards := Db.ids(&"carte").duplicate()
	ranking.sort()
	cards.sort()
	eq(ranking, cards)


func test_reasoned_picks_best_card() -> void:
	var bot := BotReasoned.new()
	var offered: Array[StringName] = [&"terzo_occhio", &"faro_puntato", &"debito"]
	eq(bot.pick_card(RunState.new_run(1), offered), &"faro_puntato")
	bot.ranking.reverse()
	eq(bot.pick_card(RunState.new_run(1), offered), &"debito")


## La luce del Cieco dipende da chi ha accanto. Chi prova luci a caso tiene quella che ha provato.
func test_light_of_the_blind_man() -> void:
	for case: Array in [[[&"cieco", &"becchino", &"cerusico"], &"stretta"], [[&"cieco", &"veggente", &"becchino"], &"larga"],
			[[&"cieco", &"veggente", &"guardiano"], &"media"]]:
		var s := RunState.new_run(1)
		s.char_order.assign(case[0])
		var bot := BotReasoned.new()
		eq(bot.light(s), case[1], str(case))
		bot.light_by_card.clear()
		eq(bot.light(s), &"stretta", str(case))


func test_reasoned_light() -> void:
	var s := RunState.new_run(1)
	s.char_order = ORDER
	var bot := BotReasoned.new()
	for block in ORDER.size():
		s.round = 1 + 5 * block
		eq(bot.light(s), bot.light_by_character[ORDER[block]], ORDER[block])
	s.char_card = &"stoppino_corto"
	eq(bot.light(s), &"stretta", "la carta cambia la luce migliore")
	s.round = 6
	s.char_card = &"presagio"
	eq(bot.light(s), &"media")
	s.upgrades[&"lente"] = 1
	eq(bot.light(s), &"larga", "con la Lente il Centro si allarga")
	s.char_card = &"terzo_occhio"
	eq(bot.light(s), &"larga")


func test_random_light_uses_every_mode() -> void:
	var s := RunState.new_run(1)
	s.char_order = ORDER
	var bot := BotRandom.new(1)
	var count := {}
	for i in 300:
		var mode := bot.light(s)
		count[mode] = count.get(mode, 0) + 1
	eq(count.size(), 3)
	for mode in Db.LIGHT_MODES:
		ok(count.get(mode, 0) > 70, "%s: %s" % [mode, count])


func test_reasoned_plan() -> void:
	var c := _in_prep(1)
	c.state.cards.append(&"occhi_chiusi")
	eq(_bought(c, 59), [&"riserva", &"riserva"], "si ferma e risparmia")
	eq(_bought(c, 389), [
		&"mura", &"mura", &"riparazione", &"riparazione",
		&"mura", &"riparazione", &"sale", &"lente", &"mura",
	])


func test_reasoned_reserve_until_round_nine() -> void:
	var c := _in_prep(9)
	c.state.cards.append(&"occhi_chiusi")
	eq(_bought(c, 15), [&"riserva"])
	c.state.round = 10
	eq(_bought(c, 25), [&"mura"])


func test_reasoned_skips_useless_repair() -> void:
	var c := _in_prep(10)
	c.state.cards.assign([&"occhi_chiusi", &"olio_nero"])
	eq(_bought(c, 125), [&"mura", &"mura", &"mura", &"sale"])


## Il primo acquisto di ogni preparazione risponde agli occhi visti.
func test_reasoned_reads_preview() -> void:
	var seen := {}
	for number in range(1, 200):
		var c := _in_prep(6 + number % 9, number)
		var kinds: Array = RoundGen.preview(c.state).kinds
		var expected := &"riserva" if c.state.round <= 9 else &"mura"
		if &"polena" in kinds or &"falena" in kinds:
			expected = &"lente"
		elif &"levriero" in kinds:
			expected = &"sale"
		seen[expected] = true
		eq(_bought(c, 100)[0], expected, "%s" % [kinds])
	ok(&"lente" in seen and &"sale" in seen and seen.size() >= 3)


func test_reasoned_preview_purchase_fallback() -> void:
	var c := _in_prep(6)
	while &"polena" not in RoundGen.preview(c.state).kinds:
		c.state.seed += 1
	eq(_bought(c, 15), [&"riserva"], "la Lente costa troppo")
	c.state.upgrades[&"lente"] = 5
	eq(_bought(c, 25), [&"riserva"], "la Lente è al massimo")


## In combattimento quegli occhi hanno già avuto risposta: si segue solo l'elenco.
func test_reasoned_answers_the_preview_once() -> void:
	var c := _in_prep(6)
	while &"polena" not in RoundGen.preview(c.state).kinds:
		c.state.seed += 1
	c.ignite()
	eq(_bought(c, 40), [&"riserva", &"riserva"])


## Oltre che in preparazione, i giocatori automatici provano a comprare ogni 2 secondi di gioco.
func test_bots_shop_during_combat() -> void:
	var bot := ShopLog.new()
	var c := RunController.new()
	var record: Dictionary = Simulate.play(c, 5, ORDER, [&"soffio", &"banco", &"palombaro"] as Array[StringName], bot)
	var first_round: Array[int] = bot.ticks.slice(0, bot.ticks.find(0, 1))
	eq(first_round, range(0, ceili(record.durations[0] / Combat.TICK - Combat.EPSILON), 40))


func test_reasoned_fixed_purchase() -> void:
	var c := _in_prep(6)
	var bot := BotReasoned.new()
	bot.always_first(&"sale")
	c.state.oil = 19
	bot.shop(c)
	eq(c.state.stats.upgrades_bought, [], "aspetta di poterlo comprare")
	c.state.oil = 280
	bot.shop(c)
	eq(c.state.stats.upgrades_bought, [&"sale", &"sale", &"sale", &"sale", &"sale", &"riserva"])


## Spende tutti gli Occhi che può per chi è attivo: il primo della sua lista che riesce a pagare.
func test_reasoned_buys_for_the_hero() -> void:
	var expected := {
		1: [&"pala_affilata", &"fossa_profonda", &"anime_inquiete", &"pala_affilata", &"fossa_profonda",
				&"anime_inquiete", &"pala_affilata", &"fossa_profonda", &"anime_inquiete"],
		6: [&"sguardo_ardente", &"memoria", &"pupilla_fissa", &"sguardo_ardente", &"memoria",
				&"pupilla_fissa", &"sguardo_ardente", &"memoria", &"pupilla_fissa"],
		11: [&"lampada_rovente", &"fuoco_vivo", &"raggio_lungo", &"lampada_rovente", &"fuoco_vivo",
				&"raggio_lungo", &"lampada_rovente", &"fuoco_vivo", &"raggio_lungo"],
	}
	for number: int in expected:
		var c := _in_prep(number)
		c.state.eyes = 480
		eq(_bought(c, 0), expected[number], "round %d" % number)
		eq(c.state.eyes, 0)
		c = _in_prep(number)
		c.state.eyes = 99
		eq(_bought(c, 0), expected[number].slice(0, 3), "non aspetta di avere più Occhi")
		eq(c.state.eyes, 39)
	# Con Terzo occhio al terzo livello Memoria non aggiunge nulla.
	var c := _in_prep(6)
	c.state.char_card = &"terzo_occhio"
	c.state.eyes = 480
	eq(_bought(c, 0).count(&"memoria"), 2)
	eq(c.state.eyes, 90)


func test_saving_mode_waits_for_the_last_hero() -> void:
	for number: int in [1, 10, 11, 15]:
		var c := _in_prep(number)
		c.state.eyes = 20
		Simulate._make_bot("saving", 1).shop(c)
		eq(c.state.eyes, 20 if number < 11 else 0, "round %d" % number)


## Gli acquisti per l'eroe hanno un caso tutto loro: quelli del faro restano com'erano.
func test_random_buys_for_the_hero() -> void:
	var bought := {}
	for number in 30:
		var tower: Array = []
		for eyes: int in [0, 200]:
			var c := _in_prep(6)
			c.state.oil = 300
			c.state.eyes = eyes
			BotRandom.new(number).shop(c)
			var ids: Array = c.state.stats.upgrades_bought
			tower.append(ids.filter(func(id: StringName) -> bool: return id in c.state.upgrades))
			for id: StringName in ids:
				if id in c.state.hero_upgrades:
					bought[id] = true
		eq(tower[0], tower[1])
	eq(bought.size(), 3, "tutti quelli della Veggente, e solo quelli")


## L'attento risponde a ciò che ha visto mezzo secondo prima, e tra due ordini passa almeno un secondo e mezzo.
func test_attentive_is_as_slow_as_a_person() -> void:
	var bot := BotAttentive.new()
	var ordered: Array[int] = []
	for tick in range(1, 200):
		# Al passo 40 compare qualcuno, e da allora il bersaglio cambia di continuo.
		var enemies := [] if tick < 40 else [_seen(tick, 3.0)]
		if not bot.order(_view(&"veggente", enemies, tick)).is_empty():
			ordered.append(tick)
	eq(ordered, [50, 80, 110, 140, 170])
	# Un round nuovo non risponde a ciò che si vedeva in quello prima.
	eq(bot.order(_view(&"veggente", [], 1)), {})


func test_attentive_fossa() -> void:
	var near_boss := _seen(4, 3.5, 1.0, &"palombaro")
	var three := [_seen(1, 3.0), _seen(2, 4.0), _seen(3, 5.0)]
	var by_hand := {kind = &"fossa"}
	for case: Array in [
		# [ordine in corso, pronta, chi si vede, ordine atteso]
		[{}, false, [], _button()], [by_hand, true, [], {}], [by_hand, true, three.slice(0, 2), {}],
		[by_hand, true, three, _button()], [by_hand, false, three, {}],
		[by_hand, true, [_seen(4, 6.0, 1.0, &"palombaro")], {}],
	]:
		eq(_answer(&"becchino", case[2], case[0], case[1]), case[3], str(case))
	var at := Vector2.from_angle(1.0) * 3.5
	eq(_answer(&"becchino", [near_boss], by_hand, true), {kind = &"fossa", x = at.x, y = at.y})
	var other := _seen(3, 3.8, 2.0, &"soffio")
	eq(_answer(&"becchino", [other, near_boss], by_hand, true), {kind = &"fossa", x = at.x, y = at.y}, "il boss più vicino")


## Aperta quella chiesta, la Fossa torna automatica: l'attento la riprende in mano prima che si ricarichi, ogni volta e
## in ogni round. Da sola non se ne apre nessuna.
func test_attentive_takes_every_fossa() -> void:
	var c := _in_prep(2)
	c.state.char_order = [&"becchino", &"veggente", &"guardiano"] as Array[StringName]
	# Con la barra piena si ricarica più in fretta, e chi colpisce piano ha più spesso qualcuno da bloccare.
	Db.override("personaggi.becchino.danno", Db.character(&"becchino").danno / 3.0)
	c.state.growth[&"becchino"] = 1.0
	c.state.hp = 1e5
	Db.override("regole.composizione.per_round.libera", 1.4)
	Db.override("regole.mare.per_punto", 0.0)
	var bot := BotAttentive.new()
	var most := 0
	for number in range(2, 6):
		var opened := 0
		c.state.offered_artifacts.clear()
		eq([c.state.round, c.ignite()], [number, true])
		while not c.combat.finished:
			var asked: bool = c._actions.any(func(a: Dictionary) -> bool:
				return a.get("kind") == &"fossa" and a.tick == c.combat.tick)
			c.combat.step()
			for event in c.combat.events:
				if event.type == &"fossa":
					opened += 1
					eq(asked, true, "round %d, passo %d" % [number, c.combat.tick])
			c.combat.events.clear()
			if not c.combat.finished:
				c.give_order(bot.order(Simulate.seen(c)))
		c.finish_combat()
		most = maxi(most, opened)
	ok(most >= 3, "al massimo %d in un round" % most)
	Db.reset()


func test_attentive_target() -> void:
	var enemies := [_seen(1, 6.0), _seen(2, 2.0), _seen(3, 4.0)]
	eq(_answer(&"veggente", enemies), {kind = &"target", uid = 2}, "a pari creatura, chi arriva prima")
	eq(_answer(&"veggente", enemies, {kind = &"target", uid = 1}), {}, "non cambia finché quello è vivo e alla luce")
	eq(_answer(&"veggente", []), {})


## Il Cerusico da solo finisce i più deboli: gli si indica solo chi sta per entrare nel Cuore, o c'è già.
func test_attentive_keeps_the_heart_clear() -> void:
	var edge: float = Db.rules().fasce.cuore_m + BotAttentive.HEART_NEAR_M
	eq(_answer(&"cerusico", [_seen(1, edge + 0.1), _seen(2, 6.0)]), {})
	eq(_answer(&"cerusico", [_seen(1, edge + 0.1), _seen(2, edge - 0.1), _seen(3, 0.5)]), {kind = &"target", uid = 3})
	eq(_answer(&"cerusico", [_seen(2, 0.5)], {kind = &"target", uid = 1}), {})


## Usa l'artefatto quando serve a più nemici o a un boss: la Campana su chi è addosso al faro, il Catrame quando
## la salute è bassa. Se è già usato torna agli ordini.
func test_attentive_uses_the_artifact() -> void:
	var near_ones := range(3).map(func(_i: int) -> Dictionary: return {boss = false, r = 1.0})
	var far_ones := range(3).map(func(_i: int) -> Dictionary: return {boss = false, r = 2.5})
	for case: Array in [
		[&"cassa_di_sale", far_ones, 1.0, true], [&"cassa_di_sale", far_ones.slice(1), 1.0, false],
		[&"razzo", [{boss = true, r = 7.0}], 1.0, true], [&"campana", far_ones, 1.0, false],
		[&"campana", [{boss = true, r = 2.0, bites = true}], 1.0, true], [&"campana", [{boss = true, r = 2.0, bites = false}], 1.0, false],
		[&"campana", near_ones, 1.0, true], [&"catrame", [], 0.4, true], [&"catrame", [], 0.6, false],
		[&"", [], 0.1, false],
	]:
		var bot := BotAttentive.new()
		var answer := {}
		for tick in BotAttentive.REACTION_TICKS + 1:
			answer = bot.order(_view(&"veggente", [], tick + 1).merged(
					{artifact = case[0], touched = case[1], health = case[2]}, true))
		eq(answer == {kind = RunController.ARTIFACT}, case[3], str(case))


## Il ragionato sceglie secondo chi combatte, la sua luce e il boss, e non cambia uno migliore con uno peggiore.
func test_reasoned_picks_an_artifact() -> void:
	var bot := BotReasoned.new()
	var c := _in_prep(3)
	var s := c.state
	s.boss_order = [&"soffio", &"palombaro", &"banco"] as Array[StringName]
	s.offered_artifacts = [&"catrame", &"razzo"] as Array[StringName]
	eq(bot.pick_artifact(s), &"razzo", "contro il Soffio")
	s.boss_order = [&"palombaro", &"soffio", &"banco"] as Array[StringName]
	s.artifact = &"campana"
	s.offered_artifacts = [&"catrame", &"conchiglia"] as Array[StringName]
	eq(bot.pick_artifact(s), &"", "tiene il suo")
	s.artifact = &"conchiglia"
	s.offered_artifacts = [&"catrame", &"campana"] as Array[StringName]
	eq(bot.pick_artifact(s), &"campana")


func test_attentive_direction() -> void:
	var line := [_seen(1, 2.0), _seen(2, 4.0, 2.0), _seen(3, 5.0, 2.02)]
	eq(_answer(&"guardiano", line), {kind = &"direction", angle = 2.0}, "dove ce ne sono di più")
	eq(_answer(&"guardiano", line, {kind = &"direction", angle = 2.0}), {}, "già puntata")
	eq(_answer(&"guardiano", line.slice(0, 2)), {}, "nessuna fila: fa da solo")
	eq(_answer(&"guardiano", line.slice(0, 2), {kind = &"direction", angle = 2.0}), {kind = &"auto"})


## Con un raggio più largo vede una fila dove prima non c'era.
func test_attentive_knows_how_wide_the_beam_is() -> void:
	var c := _in_prep(11)
	c.set_light(&"media")
	c.ignite()
	c.combat.attackers_enabled = false
	# A 4 m, con 0,2 radianti tra loro, il secondo è a 0,79 m dal centro del raggio.
	for angle: float in [1.0, 1.2]:
		c.combat.spawn(&"naufrago", angle, 4.0)
	c.combat.step()
	for card: StringName in [&"", &"cristallo"]:
		c.state.char_card = card
		var view: Dictionary = Simulate.seen(c)
		near(view.half_width, Abilities.beam_half_width_m(c.state), 0.0)
		var bot := BotAttentive.new()
		var answer := {}
		for tick in BotAttentive.REACTION_TICKS + 1:
			answer = bot.order(view.merged({tick = tick + 1}, true))
		eq(answer.is_empty(), card == &"", "carta '%s': %s" % [card, answer])


## Dell'artefatto si vede se è pronto e chi riguarderebbe. Usato, non più.
func test_view_of_the_artifact() -> void:
	var c := _in_prep(11)
	c.state.artifact = &"campana"
	c.ignite()
	c.combat.attackers_enabled = false
	c.combat.spawn(&"naufrago", 1.0, 2.0)
	c.combat.spawn(&"naufrago", 2.0, 9.0)
	var view: Dictionary = Simulate.seen(c)
	eq([view.artifact, view.touched, view.health], [&"campana", [{boss = false, r = 2.0, bites = false}], 1.0])
	eq(c.use_artifact(), true)
	view = Simulate.seen(c)
	eq([view.artifact, view.touched], [&"", []])


## Riceve solo chi si può colpire: di chi è al buio non sa nulla.
func test_attentive_does_not_see_in_the_dark() -> void:
	var c := _in_prep(6)
	c.ignite()
	c.combat.spawn(&"naufrago", 0.0, 9.0)
	var lit := c.combat.spawn(&"naufrago", 1.0, 3.0)
	c.combat.step()
	eq(Simulate.seen(c).enemies.map(func(e: Dictionary) -> int: return e.uid), [lit.uid])


## Gli stessi acquisti, carte e luce del ragionato: cambiano solo gli ordini.
func test_attentive_mode() -> void:
	var bot: RefCounted = Simulate._make_bot("attentive", 1)
	ok(bot is BotAttentive and bot is BotReasoned)
	ok(not BotReasoned.new().has_method("order"), "il ragionato non dà ordini")


func test_play_record() -> void:
	var bosses: Array[StringName] = [&"soffio", &"banco", &"palombaro"]
	var c := RunController.new()
	var record: Dictionary = Simulate.play(c, 5, ORDER, bosses, BotReasoned.new())
	eq(c.state.boss_order, bosses)
	eq(c.state.char_order, ORDER)
	eq(record.won, c.state.phase == &"won")
	eq(record.round, c.state.round)
	eq(record.durations.size(), 15 if record.won else c.state.round - 1)
	ok(record.durations.all(func(t: float) -> bool: return t > 24.0 and t < 200.0))
	@warning_ignore("integer_division")
	eq(record.growth.size(), record.durations.size() / 5)
	eq(record.eyes.size(), record.growth.size())
	ok(record.eyes.all(func(earned: int) -> bool: return earned > 50), str(record.eyes))
	eq(record.taken, c.state.stats.cards_taken)
	eq(record.offers.size(), record.taken.size())
	for i in record.offers.size():
		eq(record.offers[i].size(), 3)
		ok(record.taken[i] in record.offers[i])
	eq(record.damage, c.state.stats.damage_to_tower_by_enemy)


## Gli Occhi guadagnati non dipendono da quanti se ne spendono, né da quelli che tornano quando un eroe esce.
func test_record_counts_earned_eyes() -> void:
	Db.override("regole.faro.salute", 100000)
	var records := ["saving", "reasoned"].map(func(mode: String) -> Dictionary:
		var c := RunController.new()
		var record: Dictionary = Simulate.play(c, 5, ORDER, [&"soffio", &"banco", &"palombaro"] as Array[StringName],
				Simulate._make_bot(mode, 5))
		if mode == "saving":
			eq(c.state.hero_upgrades.keys().filter(func(id: StringName) -> bool:
				return c.state.hero_upgrades[id] > 0 and Db.hero_upgrade(id).eroe != &"guardiano"), [])
		return record)
	Db.reset()
	eq(records[0].eyes.size(), 3)
	# I due arrivano a uccidere in momenti diversi, ma le creature sono le stesse.
	for block in 3:
		near(records[0].eyes[block], records[1].eyes[block], 10.0, "blocco %d" % (block + 1))


## Conta gli Occhi dei nemici uccisi, blocco per blocco.
class CountingController extends RunController:
	var earned: Array[int] = [0, 0, 0]

	func _record_fight(fight: RunController, _closed := false) -> bool:
		for kind: StringName in fight.combat.tally:
			var data := Db.boss(kind) if kind in Db.ids(&"boss") else Db.enemy(kind)
			earned[floori((fight.state.round - 1) / 5.0)] += fight.combat.tally[kind].kills * data.valore_occhi
		return true


## Sono proprio quelli dei nemici uccisi, blocco per blocco, anche se l'ultimo eroe non ha restituito i suoi.
func test_earned_eyes_are_those_of_the_kills() -> void:
	Db.override("regole.faro.salute", 100000)
	var c := CountingController.new()
	var record: Dictionary = Simulate.play(c, 5, ORDER, [&"soffio", &"banco", &"palombaro"] as Array[StringName],
			Simulate._make_bot("reasoned", 5))
	Db.reset()
	ok(c.state.hero_upgrades_value() > 0, "l'ultimo eroe ha speso")
	eq(record.eyes, c.earned)


func test_most_kills_in_window() -> void:
	eq(Simulate.most_kills({}), 0)
	eq(Simulate.most_kills({1: [0.0, 5.0, 10.0, 10.5, 30.0]}), 3)
	eq(Simulate.most_kills({1: [0.0, 1.0], 2: [2.0, 3.0, 4.0]}), 3, "i round non si sommano")


func test_variants() -> void:
	# Le partite perse da una squadra si rigiocano con gli stessi tre, anche se gli eroi sono quattro.
	var orders := {}
	for number in 5:
		var plain: Dictionary = Simulate.variant(9, ORDER, number)
		orders[plain.order] = true
		eq(plain.bot.ranking, BotReasoned.new().ranking, "prima si cambia solo l'ordine")
	eq(orders.size(), 5)
	ok(ORDER not in orders, "l'ordine che ha perso non si riprova uguale")
	var rankings := {}
	var plans := {}
	# Le terne possibili sono 27: ogni eroe prova tutte e tre le luci.
	var lights := {}
	for number in range(5, 60):
		var v: Dictionary = Simulate.variant(9, ORDER, number)
		eq(Simulate.variant(9, ORDER, number).bot.ranking, v.bot.ranking)
		orders[v.order] = true
		rankings[v.bot.ranking] = true
		plans[v.bot.plan] = true
		for id in ORDER:
			lights[[id, v.bot.light_by_character[id]]] = true
		eq(v.bot.light_by_card, {}, "la luce provata non la cambia una carta")
	eq(orders.size(), 6)
	ok(rankings.size() == 55 and plans.size() > 50)
	eq(lights.size(), ORDER.size() * Db.LIGHT_MODES.size())


func test_teams() -> void:
	var teams := {}
	for team: Array[StringName] in Simulate.teams():
		teams[team] = true
	eq(teams.size(), 120)
	# Una terna dopo l'altra, con gli stessi semi e gli stessi boss casella per casella. Poi semi nuovi.
	for number in 36:
		var first: Dictionary = Simulate._cell(number)
		for trio in range(1, 20):
			var other: Dictionary = Simulate._cell(number + 36 * trio)
			eq(other.bosses, first.bosses)
			ok(other.order.any(func(id: StringName) -> bool: return id not in ORDER), "la prima terna è quella di sempre")
			eq(Simulate._seed(number + 36 * trio, 7), 7 + number)
		eq(Simulate._seed(number, 7), 7 + number)
		eq(Simulate._seed(number + 720, 7), 7 + 36 + number)
		eq(Simulate._cell(number + 720), first)
	for wrong: Array in [["becchino", "veggente"], ["becchino", "veggente", "nessuno"], ["becchino", "veggente", "veggente"]]:
		eq(Simulate.choose_heroes(wrong), false, str(wrong))
	eq(Simulate.teams().size(), 120, "una scelta sbagliata non cambia nulla")
	eq(Simulate.choose_heroes(["cerusico", "veggente", "guardiano"]), true)
	eq(Simulate.teams().size(), 6)
	eq(Simulate.teams()[0], [&"cerusico", &"veggente", &"guardiano"])
	# Le stesse partite, con chi cambia al posto di chi c'era: seme, posto degli altri e boss restano.
	var with_him: Array = range(36).map(func(number: int) -> Dictionary: return Simulate._cell(number))
	Simulate.choose_heroes(ORDER)
	eq(Simulate._seed(100, 7), 107)
	for number in 36:
		var cell: Dictionary = Simulate._cell(number)
		eq(with_him[number].bosses, cell.bosses)
		eq(with_him[number].order.map(func(id: StringName) -> StringName: return &"becchino" if id == &"cerusico" else id), cell.order)
		ok(Simulate._make_bot("cards", number).ranking.all(
				func(id: StringName) -> bool: return &"cerusico" not in Db.card(id).di), "solo carte che possono capitare")
	Simulate.choose_heroes(Db.ids(&"personaggi"))


func _button() -> Dictionary:
	return {kind = &"fossa", x = 0.0, y = 0.0}


func _seen(uid: int, r: float, angle := 0.0, kind := &"naufrago") -> Dictionary:
	return {uid = uid, kind = kind, r = r, angle = angle}


func _view(hero: StringName, enemies: Array, tick := 100, order := {}, ready := true) -> Dictionary:
	return {hero = hero, enemies = enemies, tick = tick, order = order, fossa_ready = ready, half_width = 0.5,
			artifact = &"", touched = [], health = 1.0}


## Cosa fa l'attento quando vede a lungo la stessa scena.
func _answer(hero: StringName, enemies: Array, order := {}, ready := true) -> Dictionary:
	var bot := BotAttentive.new()
	for tick in BotAttentive.REACTION_TICKS:
		bot.order(_view(hero, enemies, tick + 1, order, ready))
	return bot.order(_view(hero, enemies, BotAttentive.REACTION_TICKS + 1, order, ready))


@warning_ignore("shadowed_global_identifier")
func _play(seed: int, bot: RefCounted) -> RunController:
	var c := RunController.new()
	Simulate.play(c, seed, ORDER, [&"banco", &"soffio", &"palombaro"] as Array[StringName], bot)
	return c


## In preparazione nel round dato, senza carte.
@warning_ignore("shadowed_global_identifier")
func _in_prep(number: int, seed := 1) -> RunController:
	var c := RunController.new()
	c.start(seed)
	c.state.char_order = ORDER
	c.state.round = number
	c.state.phase = &"prep"
	return c


## Ciò che il ragionato compra avendo `oil`.
func _bought(c: RunController, oil: int) -> Array:
	c.state.oil = oil
	c.state.stats.upgrades_bought.clear()
	BotReasoned.new().shop(c)
	return c.state.stats.upgrades_bought.duplicate()
