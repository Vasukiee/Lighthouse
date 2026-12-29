extends TestCase
## I modi di giocare che cambiano una cosa sola rispetto al ragionato, e i modi che il simulatore accetta.

const Simulate := preload("res://sim/simulate.gd")
const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const PARTS := ["tower", "hero", "light", "cards"]


## In molte situazioni si confronta ciò che sceglie con il ragionato e con il giocatore a caso dello stesso seme.
func test_one_random_choice_changes_only_that() -> void:
	for part: String in PARTS:
		var different := {}
		for number in range(1, 41):
			var mode := "random:" + part
			var chosen := _choices(Simulate._make_bot(mode, number), number)
			var reasoned := _choices(BotReasoned.new(), number)
			var random := _choices(Simulate._make_bot("random", number), number, part)
			for other: String in PARTS:
				if other != part:
					eq(chosen[other], reasoned[other], "%s, seme %d: %s" % [mode, number, other])
				elif chosen[other] != reasoned[other]:
					different[number] = true
			eq(chosen[part], random[part], "%s, seme %d: come il giocatore a caso" % [mode, number])
		ok(different.size() > 20, "%s: diverso %d volte su 40" % [part, different.size()])


func test_never_buying_an_upgrade() -> void:
	for id in Db.ids(&"potenziamenti_eroe"):
		var bought := _bought_for_hero("never:" + id, id, 600)
		eq(bought.count(id), 0, id)
		eq(bought.size(), 6, "%s: gli altri due fino al massimo" % id)


## Come per il faro: fino al massimo, e se gli Occhi non bastano si aspetta.
func test_always_buying_an_upgrade_first() -> void:
	for id in Db.ids(&"potenziamenti_eroe"):
		eq(_bought_for_hero("hero_first:" + id, id, 19), [], id)
		eq(_bought_for_hero("hero_first:" + id, id, 69), [id], "%s: aspetta il secondo livello" % id)
		var all := _bought_for_hero("hero_first:" + id, id, 600)
		eq(all.slice(0, 3), [id, id, id])
		eq(all.size(), 9, "%s: poi gli altri" % id)


## Gli altri eroi comprano come il ragionato, e gli acquisti del faro non cambiano.
func test_hero_variants_leave_the_rest_alone() -> void:
	for mode: String in ["never:memoria", "hero_first:memoria"]:
		var c := _in_prep(1)
		c.state.eyes = 285
		c.state.oil = 300
		Simulate._make_bot(mode, 1).shop(c)
		var expected := _in_prep(1)
		expected.state.eyes = 285
		expected.state.oil = 300
		BotReasoned.new().shop(expected)
		eq(c.state.stats.upgrades_bought, expected.state.stats.upgrades_bought, mode)


## Con Terzo occhio il terzo livello di Memoria non serve: non si aspetta per sempre di comprarlo.
func test_first_upgrade_that_stops_being_useful() -> void:
	var c := _in_prep(6)
	c.state.char_card = &"terzo_occhio"
	c.state.oil = 0
	c.state.eyes = 90
	Simulate._make_bot("hero_first:memoria", 1).shop(c)
	eq(c.state.stats.upgrades_bought, [&"memoria", &"memoria", &"sguardo_ardente"])


func test_known_modes() -> void:
	for mode: String in ["reasoned", "attentive", "random", "saving", "cards", "defeats", "first:mura",
			"random:tower", "random:cards", "never:memoria", "hero_first:pala_affilata"]:
		eq(Simulate.is_mode(mode), true, mode)
	for mode: String in ["", "ragionato", "first:", "first:memoria", "random:", "random:mura", "never:mura",
			"hero_first:tutti", "reasoned:tower"]:
		eq(Simulate.is_mode(mode), false, mode)


## Tutti i modi giocano la partita numero n con lo stesso seme, lo stesso ordine e gli stessi boss.
func test_modes_share_cells() -> void:
	for number: int in [0, 17, 40]:
		var expected: Dictionary = Simulate.run_record("reasoned", number, 100)
		for mode: String in ["random", "random:tower", "never:memoria"]:
			var record: Dictionary = Simulate.run_record(mode, number, 100)
			eq([record.mode, record.number], [mode, number])
			eq([record.order, record.bosses], [expected.order, expected.bosses], "%s %d" % [mode, number])
			# Le prime proposte dipendono solo dal seme.
			eq(record.offers[0], expected.offers[0], "%s %d" % [mode, number])


## Le quattro scelte in una situazione che dipende da `number`. Con `only` si chiede solo quella, perché il
## giocatore a caso usa lo stesso generatore per quasi tutto.
func _choices(bot: RefCounted, number: int, only := "") -> Dictionary:
	var result := {}
	var s := _in_prep(1 + number % 15, number).state
	if only in ["", "cards"]:
		var offered: Array[StringName] = Deck.offer(s).duplicate()
		result.cards = bot.pick_card(s, offered)
	if only in ["", "tower", "hero"]:
		var c := _in_prep(1 + number % 15, number)
		c.state.oil = 150
		c.state.eyes = 100
		bot.shop(c)
		var bought: Array = c.state.stats.upgrades_bought
		result.tower = bought.filter(func(id: StringName) -> bool: return id in c.state.upgrades)
		result.hero = bought.filter(func(id: StringName) -> bool: return id in c.state.hero_upgrades)
	if only in ["", "light"]:
		result.light = bot.light(s)
	return result


## Ciò che compra per l'eroe di `id` con questi Occhi.
func _bought_for_hero(mode: String, id: StringName, eyes: int) -> Array:
	var hero := Db.hero_upgrade(id).eroe as StringName
	var c := _in_prep(1)
	c.state.char_order = [] as Array[StringName]
	c.state.char_order.assign([hero] + ORDER.filter(func(other: StringName) -> bool: return other != hero).slice(0, 2))
	c.state.oil = 0
	c.state.eyes = eyes
	Simulate._make_bot(mode, 1).shop(c)
	return c.state.stats.upgrades_bought


## In preparazione nel round dato, senza carte.
@warning_ignore("shadowed_global_identifier")
func _in_prep(number: int, seed := 1) -> RunController:
	var c := RunController.new()
	c.start(seed)
	c.state.char_order = ORDER
	c.state.round = number
	c.state.phase = &"prep"
	return c


## Chi non tocca niente non compra e non cambia la luce, ma la partita va avanti fino in fondo.
func test_idle_touches_nothing() -> void:
	var record: Dictionary = Simulate.run_record("idle", 3, 1)
	eq([record.won, record.taken.size() > 0], [false, true])
	var c := RunController.new()
	c.start(1, 1)
	var bot := BotIdle.new()
	c.choose_card(bot.pick_card(c.state, c.state.offered))
	c.state.oil = 500
	bot.shop(c)
	eq([c.state.oil, bot.light(c.state), bot.pick_artifact(c.state)], [500, c.state.light_mode, &""])
