extends TestCase
## Le fasi della partita. I valori attesi sono quelli della spec, sezioni 3-7.
## Quasi tutti i combattimenti si chiudono d'ufficio: qui conta ciò che succede intorno.

const ORDER: Array[StringName] = [&"becchino", &"veggente", &"guardiano"]
const GUARDIANO_FIRST: Array[StringName] = [&"guardiano", &"becchino", &"veggente"]
const GUARDIANO_SECOND: Array[StringName] = [&"becchino", &"guardiano", &"veggente"]


## Si ferma quando si deve cancellare la partita, come se l'app si chiudesse lì.
class NeverCleared extends SaveStore:
	var entries_at_clear := -1

	func clear_run(_campaign: int = 0) -> void:
		entries_at_clear = history().size()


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
		eq(c.state.offered_artifacts.size(), 2 if number in [3, 8, 13] else 0, "round %d" % number)
		if number in [3, 8, 13]:
			_check_saved(store, c)
			eq(c.choose_artifact(c.state.offered_artifacts[0]), true)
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
		outcome = &"won", order = ORDER, cards = c.state.stats.cards_taken, lights = c.state.lights_used,
		stats = c.state.stats, seed = c.state.seed,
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
	eq(c.finish_combat(), false)
	eq(store.history().size(), 1)


## Chiusa l'app tra lo storico e la cancellazione della partita, la voce c'è già. Rifacendo il round non raddoppia.
func test_closed_before_the_run_is_cleared() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(ORDER, store)
	c.state.hp = 1.0
	c.ignite()
	var path := temp_dir().path_join(SaveStore.RUN_FILE)
	var fighting := FileAccess.get_file_as_bytes(path)
	for time in 2:
		c.combat.attackers_enabled = false
		_play(c)
		var closed := NeverCleared.new(temp_dir())
		c._store = closed
		c.finish_combat()
		eq(closed.entries_at_clear, 1, "volta %d" % time)
		eq(store.history().size(), 1, "volta %d" % time)
		FileAccess.open(path, FileAccess.WRITE).store_buffer(fighting)
		c = RunController.new(store)
		eq(c.resume(), true, store.last_error)


func test_wrong_phase_does_nothing() -> void:
	var c := RunController.new()
	eq(_accepted(c, []), [], "prima di iniziare")
	c.start(4)
	eq(_accepted(c, ["choose_order"]), [], "order")
	c.choose_order(ORDER)
	eq(_accepted(c, ["choose_card", "redraw_cards"]), [], "card")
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
	c.state.hp = 75.0
	eq(c.buy(&"mura", 0), true)
	eq(c.state.oil, 0)
	near(c.state.hp, 105.0)
	c.state.oil = 500
	eq(c.buy(&"mura", 2), false, "livello diverso da quello mostrato")
	for level: int in [-1, 0, 5]:
		eq(c.buy(&"torre", level), false, "id sconosciuto, livello %d" % level)
	c.state.upgrades[&"mura"] = 5
	eq(c.buy(&"mura", 5), false, "livello massimo")
	eq(c.state.oil, 500)
	eq(c.buy(&"lente", 0), true)
	near(c.state.light_radius(&"larga"), Db.rules().luce.modi.larga.raggio_m + Db.upgrade(&"lente").raggio_m)


func test_mura_with_vetro_incrinato() -> void:
	var c := _in_prep(ORDER)
	c.state.cards.append(&"vetro_incrinato")
	c.state.hp = 60.0
	c.state.oil = 20
	eq(c.buy(&"mura", 0), true)
	near(c.state.hp, 73.5, 0.001, "mai oltre il massimo")


func test_light_modes() -> void:
	var c := _in_prep(ORDER)
	for mode in Db.LIGHT_MODES:
		eq(c.set_light(mode), true, mode)
		eq(c.state.light_mode, mode)
	c.set_light(&"media")
	for mode: StringName in [&"", &"enorme", &"Stretta"]:
		eq(c.set_light(mode), false, "'%s'" % mode)
		eq(c.state.light_mode, &"media", "resta quella di prima")
	c.ignite()
	near(c.combat.light, 6.0)
	eq(c.set_light(&"larga"), false, "in combattimento non si cambia")
	eq(c.state.light_mode, &"media")


func test_end_of_round() -> void:
	var c := _in_prep(ORDER)
	c.state.upgrades[&"riserva"] = 2
	c.state.upgrades[&"riparazione"] = 1
	c.state.hp = 50.0
	c.state.oil = 3
	_win_round(c)
	eq(c.state.oil, 30)
	near(c.state.hp, 59.0)
	eq(c.state.round, 2)
	c.state.hp = 77.0
	_win_round(c)
	near(c.state.hp, 70.0, 0.001, "mai oltre il massimo")


func test_debito_lasts_two_rounds() -> void:
	var c := RunController.new()
	c.start(4)
	c.choose_order(ORDER)
	c.state.offered[2] = &"debito"
	c.choose_card(&"debito")
	eq(c.state.oil, 220)
	# Con un artefatto in mano il mare non dà altro a chi lascia i suoi.
	c.state.artifact = &"campana"
	c.state.upgrades[&"riserva"] = 1
	for number: int in [1, 2]:
		_win_round(c)
		eq(c.state.oil, 220, "round %d" % number)
		eq(c.state.debt_rounds, 2 - number)
	var oil := c.state.oil
	_win_round(c)
	eq(c.state.oil, oil + 21)
	eq(c.state.debt_rounds, 0)


func test_olio_nero_end_of_round() -> void:
	var c := _in_prep(ORDER)
	c.state.cards.append(&"olio_nero")
	c.state.upgrades[&"riparazione"] = 3
	c.state.hp = 50.0
	_win_round(c)
	near(c.state.hp, 50.0)
	eq(c.state.oil, 35, "l'olio arriva lo stesso")
	eq(c.buy(&"mura", 0), true)
	near(c.state.hp, 85.0)


## La luce scelta resta anche quando cambia chi combatte.
func test_light_stays_with_the_next_hero() -> void:
	var c := _in_prep(GUARDIANO_FIRST)
	c.state.char_card = &"stoppino_corto"
	c.state.round = 5
	c.set_light(&"stretta")
	_win_round(c)
	eq(c.state.round, 6)
	eq(c.state.phase, &"card")
	eq(c.state.light_mode, &"stretta")
	eq(c.state.char_card, &"", "la carta di chi esce non vale più")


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
	c.set_light(&"media")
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
	c.set_light(&"stretta")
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


func test_starting_over() -> void:
	var store := SaveStore.new(temp_dir())
	var c := _in_prep(ORDER, store)
	c.ignite()
	c.start(5)
	eq(c.combat, null)
	eq(store.load_run(), c.state.to_dict())
	eq(store.history(), [], "una partita abbandonata non ha un esito")


func test_changed_after_every_accepted_action() -> void:
	var c := RunController.new()
	var phases: Array[StringName] = []
	var note := func() -> void: phases.append(c.state.phase)
	c.changed.connect(note)
	c.start(4)
	c.choose_order(ORDER)
	c.choose_order(ORDER)
	c.choose_card(c.state.offered[0])
	c.set_light(&"media")
	c.buy(&"mura", 0)
	c.buy(&"mura", 0)
	c.ignite()
	c.finish_combat()
	_win(c)
	eq(phases, [&"order", &"card", &"prep", &"prep", &"prep", &"combat", &"prep"])
	# La funzione tiene in vita il controller, che tiene in vita lei.
	c.changed.disconnect(note)


## Un round giocato davvero, senza carte: con la luce Stretta il Becchino uccide sempre nel Cuore.
func test_anime_grow_from_first_round() -> void:
	var growth: Array[float] = []
	for mode: StringName in [&"stretta", &"larga"]:
		var c := _in_prep(ORDER)
		c.set_light(mode)
		c.ignite()
		_play(c)
		eq(c.combat.won, true, "luce %s" % mode)
		c.finish_combat()
		growth.append(c.state.growth[&"becchino"])
	ok(growth[0] > 0.1, "Stretta: %s" % growth[0])
	ok(growth[1] < growth[0], "Larga: %s, Stretta: %s" % [growth[1], growth[0]])


## Una partita in preparazione al round 1, senza carte.
func _in_prep(order: Array[StringName], store: SaveStore = null) -> RunController:
	var c := RunController.new(store)
	c.start(4)
	c.choose_order(order)
	c.choose_card(c.state.offered[0])
	c.state.char_card = &""
	c.state.boss_order = without_wreck(c.state)
	return c


func _win_round(c: RunController) -> void:
	c.choose_artifact(&"")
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
		"redraw_cards": c.redraw_cards,
		"choose_card": c.choose_card.bind(card),
		"buy": c.buy.bind(&"mura", 0),
		"set_light": c.set_light.bind(&"media"),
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
