extends TestCase
## I giocatori automatici e il giro di partita del simulatore.

const Simulate := preload("res://sim/simulate.gd")
const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const GAMES := 20


## Conta le azioni rifiutate.
class CountingController extends RunController:
	var actions := 0
	var refused := 0

	func choose_order(ids: Array[StringName]) -> bool:
		return _count(super(ids))

	func choose_card(id: StringName) -> bool:
		return _count(super(id))

	func buy(id: StringName, from_level: int) -> bool:
		return _count(super(id, from_level))

	func set_light(m: float) -> bool:
		return _count(super(m))

	func ignite() -> bool:
		return _count(super())

	func finish_combat() -> bool:
		return _count(super())

	func _count(accepted: bool) -> bool:
		actions += 1
		if not accepted:
			refused += 1
		return accepted


func test_reasoned_finishes() -> void:
	_check_finishes(func(_number: int) -> RefCounted: return BotReasoned.new())


func test_random_finishes() -> void:
	_check_finishes(func(number: int) -> RefCounted: return BotRandom.new(number))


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
	for file: String in ["bot_random", "bot_reasoned"]:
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


func test_reasoned_light() -> void:
	var s := RunState.new_run(1)
	s.char_order = ORDER
	s.upgrades[&"lente"] = 2
	var bot := BotReasoned.new()
	near(bot.light(s), 7.2)
	s.round = 11
	near(bot.light(s), 5.0)
	bot.light_by_character = {&"guardiano": 20.0}
	near(bot.light(s), 7.2, 0.001, "mai oltre il massimo")


func test_random_light_within_limits() -> void:
	var s := RunState.new_run(1)
	s.char_order = ORDER
	s.char_card = &"stoppino_corto"
	var bot := BotRandom.new(1)
	var lowest := INF
	var highest := 0.0
	for i in 200:
		var m := bot.light(s)
		lowest = minf(lowest, m)
		highest = maxf(highest, m)
	ok(lowest >= 3.0 and lowest < 3.3, "minimo %s" % lowest)
	ok(highest <= 6.0 and highest > 5.7, "massimo %s" % highest)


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
	eq(record.taken, c.state.stats.cards_taken)
	eq(record.offers.size(), record.taken.size())
	for i in record.offers.size():
		eq(record.offers[i].size(), 3)
		ok(record.taken[i] in record.offers[i])
	eq(record.damage, c.state.stats.damage_to_tower_by_enemy)


func test_most_kills_in_window() -> void:
	eq(Simulate.most_kills({}), 0)
	eq(Simulate.most_kills({1: [0.0, 5.0, 10.0, 10.5, 30.0]}), 3)
	eq(Simulate.most_kills({1: [0.0, 1.0], 2: [2.0, 3.0, 4.0]}), 3, "i round non si sommano")


func test_variants() -> void:
	var orders := {}
	for number in 5:
		var plain: Dictionary = Simulate.variant(9, ORDER, number)
		orders[plain.order] = true
		eq(plain.bot.ranking, BotReasoned.new().ranking, "prima si cambia solo l'ordine")
	eq(orders.size(), 5)
	ok(ORDER not in orders, "l'ordine che ha perso non si riprova uguale")
	var rankings := {}
	var plans := {}
	var lights := {}
	for number in range(5, 60):
		var v: Dictionary = Simulate.variant(9, ORDER, number)
		eq(Simulate.variant(9, ORDER, number).bot.ranking, v.bot.ranking)
		orders[v.order] = true
		rankings[v.bot.ranking] = true
		plans[v.bot.plan] = true
		lights[v.bot.light_by_character] = true
	eq(orders.size(), 6)
	ok(rankings.size() == 55 and plans.size() > 50 and lights.size() == 55)


func _check_finishes(make_bot: Callable) -> void:
	var orders := Simulate.permutations(Db.ids(&"personaggi"))
	for number in GAMES:
		var c := CountingController.new()
		c.start(number)
		Simulate.play(c, number, orders[number % 6], c.state.boss_order, make_bot.call(number))
		ok(c.state.phase in [&"won", &"lost"], "partita %d: %s" % [number, c.state.phase])
		eq(c.refused, 0, "partita %d" % number)
		ok(c.actions > 4, "partita %d" % number)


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
